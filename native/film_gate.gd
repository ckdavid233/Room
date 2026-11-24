extends RefCounted
## One exposure on the renderer's own device. All RIDs below are created,
## accessed and released on the render thread. Only the final image crosses
## the GPU/CPU boundary, after the full linear-light integration and filter.
signal finished(data:PackedByteArray)
const KERNEL:="""
#version 450
layout(local_size_x=16,local_size_y=16) in;
layout(set=0,binding=0) uniform sampler2D source_frame;
layout(set=0,binding=1,std430) buffer Film { vec4 accumulated[]; } film;
layout(set=0,binding=2,std430) buffer Pixels { uint rgba[]; } output_image;
layout(set=0,binding=3,std430) buffer FirstScale { vec4 filtered[]; } scratch;
layout(push_constant,std430) uniform Settings {
	uint width; uint height; uint frame_index; uint frames;
	uint finalize; uint srgb_sampler; uint reserved0; uint reserved1;
} e;
vec3 to_linear(vec3 c) {
	return mix(c/12.92,pow((c+.055)/1.055,vec3(2.4)),greaterThan(c,vec3(.04045)));
}
vec3 to_srgb(vec3 c) {
	return mix(12.92*c,1.055*pow(max(c,vec3(0.)),vec3(1./2.4))-.055,greaterThan(c,vec3(.0031308)));
}
void main(){
	ivec2 p=ivec2(gl_GlobalInvocationID.xy);
	if (p.x>=int(e.width)||p.y>=int(e.height)) return;
	uint i=uint(p.y)*e.width+uint(p.x);
	if(e.finalize==0u){
		vec3 c=texelFetch(source_frame,p,0).rgb;
		if(e.srgb_sampler==0u)c=to_linear(c);
		float y=dot(c,vec3(.2126,.7152,.0722));
		vec4 sample_value=vec4(c,y*y);
		if(e.frame_index>0u)sample_value+=film.accumulated[i];
		film.accumulated[i]=sample_value;
		return;
	}
	float inv=1./float(e.frames);
	bool fine=e.finalize==1u;
	vec4 centre_stat=film.accumulated[i]*inv;
	const vec3 yweights=vec3(.2126,.7152,.0722);
	float y0=dot(centre_stat.rgb,yweights);
	float variance=max(0.,centre_stat.w-y0*y0)*inv;
	vec3 center=fine?centre_stat.rgb:scratch.filtered[i].rgb;
	const float spline[5]=float[5](1.,4.,6.,4.,1.);
	int stride=fine?1:2;
	vec3 sum=vec3(0.);
	float weights=0.;
	for(int y=-2;y<=2;y++)for(int x=-2;x<=2;x++){
		ivec2 q=clamp(p+ivec2(x,y)*stride,ivec2(0),ivec2(int(e.width)-1,int(e.height)-1));
		uint j=uint(q.y)*e.width+uint(q.x);
		vec4 neighbour=film.accumulated[j]*inv;
		float lum=dot(neighbour.rgb,yweights);
		float other=max(0.,neighbour.w-lum*lum)*inv;
		vec3 c=fine?neighbour.rgb:scratch.filtered[j].rgb;
		vec3 diff=c-center;
		float sigma2=.000024+.00048*y0*y0+(fine?7.:3.6)*(other+variance);
		float weight=spline[x+2]*spline[y+2]*exp(-dot(diff,diff)/sigma2);
		sum+=c*weight;
		weights+=weight;
	}
	float strength=clamp(variance/(variance+.00002+.00008*y0*y0),0.,1.);
	vec3 filtered=mix(center,sum/max(weights,.00001),fine?(.39+.49*strength):(.17+.57*strength));
	if(fine){scratch.filtered[i]=vec4(filtered,0.);return;}
	vec3 result=to_srgb(filtered);
	output_image.rgba[i]=packUnorm4x8(vec4(clamp(result,0.,1.),1.));
}
"""
var size:Vector2i
var viewport_tex:RID
var rd:RenderingDevice
var shader:RID
var pipeline:RID
var sampler:RID
var sum:RID
var pixels:RID
var scratch:RID
var sets:Dictionary={}
var failure:=false
var frames_written:=0
var srgb:=0

func uniform(binding:int,type:int,ids:Array) -> RDUniform:
	var item:=RDUniform.new()
	item.binding=binding
	item.uniform_type=type
	for rid in ids:item.add_id(rid)
	return item

func start(tex:RID,dim:Vector2i) -> void:
	size=dim
	viewport_tex=tex
	rd=RenderingServer.get_rendering_device()
	if not rd:
		failure=true
		return
	var code:=RDShaderSource.new()
	code.source_compute=KERNEL
	var spv:=rd.shader_compile_spirv_from_source(code)
	if not spv.compile_error_compute.is_empty():
		push_warning(spv.compile_error_compute)
		failure=true
		return
	shader=rd.shader_create_from_spirv(spv)
	if shader.is_valid():pipeline=rd.compute_pipeline_create(shader)
	sampler=rd.sampler_create(RDSamplerState.new())
	var cells:=size.x*size.y
	sum=rd.storage_buffer_create(cells*16)
	pixels=rd.storage_buffer_create(cells*4)
	scratch=rd.storage_buffer_create(cells*16)
	failure=not (pipeline.is_valid() and sampler.is_valid() and sum.is_valid() and pixels.is_valid() and scratch.is_valid())

func bindings_for_frame() -> RID:
	var image:=RenderingServer.texture_get_rd_texture(viewport_tex,false)
	if not image.is_valid() or not rd.texture_is_valid(image):return RID()
	if sets.has(image) and rd.uniform_set_is_valid(sets[image]):return sets[image]
	var format:=rd.texture_get_format(image)
	if format.width!=size.x or format.height!=size.y:return RID()
	srgb=int(format.format in [RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB,RenderingDevice.DATA_FORMAT_B8G8R8A8_SRGB])
	var binding:=rd.uniform_set_create([
		uniform(0,RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,[sampler,image]),
		uniform(1,RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,[sum]),
		uniform(2,RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,[pixels]),
		uniform(3,RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,[scratch])],shader,0)
	if binding.is_valid():sets[image]=binding
	return binding

func dispatch(binding:RID,index:int,frames:int,finalize:int) -> void:
	var list:=rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list,pipeline)
	rd.compute_list_bind_uniform_set(list,binding,0)
	var args:=PackedInt32Array([size.x,size.y,index,frames,finalize,srgb,0,0]).to_byte_array()
	rd.compute_list_set_push_constant(list,args,args.size())
	rd.compute_list_dispatch(list,ceili(size.x/16.),ceili(size.y/16.),1)
	rd.compute_list_end()

func sample_frame(index:int,count:int) -> void:
	if failure:return
	var binding:=bindings_for_frame()
	if not binding.is_valid():
		failure=true
		return
	dispatch(binding,index,count,0)
	frames_written+=1

func finish(count:int) -> void:
	var bytes:=PackedByteArray()
	if not failure and frames_written==count:
		var binding:=bindings_for_frame()
		if binding.is_valid():
			dispatch(binding,count,count,1)
			dispatch(binding,count,count,2)
			bytes=rd.buffer_get_data(pixels)
	if rd:
		for val in sets.values():
			if rd.uniform_set_is_valid(val):rd.free_rid(val)
		for rid in [pixels,scratch,sum,sampler,pipeline,shader]:
			if rid.is_valid():rd.free_rid(rid)
	sets.clear()
	complete.call_deferred(bytes)

func complete(bytes:PackedByteArray) -> void:
	finished.emit(bytes)
