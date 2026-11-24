extends RefCounted

# Average independent traced frames in linear light. Raster previews use a
# single exposure. This runs only when the player presses the shutter.
const KERNEL := """
#version 450
layout(local_size_x=256) in;
layout(set=0,binding=0,std430) buffer Pixels { uint rgba[]; } frame;
layout(set=0,binding=1,std430) buffer Film { vec4 sum[]; } film;
layout(push_constant,std430) uniform Exposure { uint pixels; uint sample_index; uint total; uint width; } e;
void main() {
	uint i=gl_GlobalInvocationID.x;
	if (i>=e.pixels) return;
	if (e.sample_index==e.total) {
		vec3 center=film.sum[i].rgb/float(e.total);
		vec3 sum=vec3(0.);
		float weights=0.;
		int width=int(e.width), height=int(e.pixels/e.width);
		ivec2 p=ivec2(int(i)%width,int(i)/width);
		for(int y=-2;y<=2;y++) for(int x=-2;x<=2;x++){
			ivec2 q=clamp(p+ivec2(x,y),ivec2(0),ivec2(width-1,height-1));
			vec3 c=film.sum[q.y*width+q.x].rgb/float(e.total);
			vec3 diff=c-center;
			float w=exp(-.5*float(x*x+y*y)-dot(diff,diff)/(.00045+.0018*dot(center,center)));
			sum+=c*w;
			weights+=w;
		}
		vec3 linear=mix(center,sum/weights,.58);
		vec3 srgb=mix(linear*12.92,1.055*pow(linear,vec3(1./2.4))-.055,greaterThan(linear,vec3(.0031308)));
		frame.rgba[i]=packUnorm4x8(vec4(clamp(srgb,0.,1.),1.));
		return;
	}
	vec3 rgb=unpackUnorm4x8(frame.rgba[i]).rgb;
	vec3 linear=mix(rgb/12.92,pow((rgb+0.055)/1.055,vec3(2.4)),greaterThan(rgb,vec3(.04045)));
	vec3 accum=linear;
	if (e.sample_index!=0u) accum+=film.sum[i].rgb;
	film.sum[i]=vec4(accum,1.);
}
"""
var rd:RenderingDevice
var shader:RID
var pipeline:RID
var attempted:=false
var readbacks:=0
var method:=""
var duration_ms:=0

func init() -> bool:
	if attempted:return rd!=null and pipeline.is_valid()
	attempted=true
	rd=RenderingServer.create_local_rendering_device()
	if not rd:return false
	var source:=RDShaderSource.new()
	source.source_compute=KERNEL
	var spv:=rd.shader_compile_spirv_from_source(source)
	if spv.compile_error_compute!="":return false
	shader=rd.shader_create_from_spirv(spv)
	if not shader.is_valid():return false
	pipeline=rd.compute_pipeline_create(shader)
	return pipeline.is_valid()

func uniform_for(binding:int,buffer:RID) -> RDUniform:
	var uniform:=RDUniform.new()
	uniform.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	uniform.binding=binding
	uniform.add_id(buffer)
	return uniform

func dispatch(bindings:RID,pixels:int,sample_index:int,count:int,width:int) -> void:
	var list:=rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list,pipeline)
	rd.compute_list_bind_uniform_set(list,bindings,0)
	rd.compute_list_set_push_constant(list,PackedInt32Array([pixels,sample_index,count,width]).to_byte_array(),16)
	rd.compute_list_dispatch(list,ceili(pixels/256.0),1,1)
	rd.compute_list_end()
	rd.submit()
	rd.sync()

func expose(view:Viewport, count:int,progress:Callable=Callable()) -> Image:
	var start_ms:=Time.get_ticks_msec()
	readbacks=0
	if count<=1:
		await RenderingServer.frame_post_draw
		method="single"
		readbacks=1
		duration_ms=Time.get_ticks_msec()-start_ms
		return view.get_texture().get_image()
	if not (OS.get_cmdline_user_args().has("--qa") and OS.get_cmdline_user_args().has("--legacy-film")):
		var job=preload("res://film_gate.gd").new()
		var dim:=Vector2i(view.get_texture().get_size())
		RenderingServer.call_on_render_thread(job.start.bind(view.get_texture().get_rid(),dim))
		for i in count:
			await RenderingServer.frame_post_draw
			RenderingServer.call_on_render_thread(job.sample_frame.bind(i,count))
			if progress.is_valid():progress.call(i+1,count)
		RenderingServer.call_on_render_thread(job.finish.bind(count))
		var bytes:PackedByteArray=await job.finished
		if bytes.size()==dim.x*dim.y*4:
			readbacks=1
			method="renderer"
			duration_ms=Time.get_ticks_msec()-start_ms
			return Image.create_from_data(dim.x,dim.y,false,Image.FORMAT_RGBA8,bytes)
	method="local fallback"
	var out:=await expose_local(view,count,progress)
	duration_ms=Time.get_ticks_msec()-start_ms
	return out

func expose_local(view:Viewport, count:int,progress:Callable=Callable()) -> Image:
	await RenderingServer.frame_post_draw
	readbacks+=1
	var first:=view.get_texture().get_image()
	if count<=1 or not init():return first
	first.convert(Image.FORMAT_RGBA8)
	var w:=first.get_width()
	var h:=first.get_height()
	var pixels:=w*h
	var buffer:=rd.storage_buffer_create(pixels*4)
	var sum:=rd.storage_buffer_create(pixels*16)
	if not buffer.is_valid() or not sum.is_valid():
		for handle in [buffer,sum]:
			if handle.is_valid():rd.free_rid(handle)
		return first
	var bindings:=rd.uniform_set_create([uniform_for(0,buffer),uniform_for(1,sum)],shader,0)
	if not bindings.is_valid():
		rd.free_rid(buffer)
		rd.free_rid(sum)
		return first
	var out:=first
	for i in count:
		var frame:=first
		if i>0:
			await RenderingServer.frame_post_draw
			frame=view.get_texture().get_image()
			readbacks+=1
			if frame.get_width()!=w or frame.get_height()!=h:break
			frame.convert(Image.FORMAT_RGBA8)
		var bytes:=frame.get_data()
		rd.buffer_update(buffer,0,bytes.size(),bytes)
		dispatch(bindings,pixels,i,count,w)
		if progress.is_valid():progress.call(i+1,count)
		if i==count-1:
			dispatch(bindings,pixels,count,count,w)
			out=Image.create_from_data(w,h,false,Image.FORMAT_RGBA8,rd.buffer_get_data(buffer))
	for handle in [bindings,sum,buffer]:rd.free_rid(handle)
	return out

func dispose() -> void:
	if rd:
		if pipeline.is_valid():rd.free_rid(pipeline)
		if shader.is_valid():rd.free_rid(shader)
		rd.free()
		rd=null

