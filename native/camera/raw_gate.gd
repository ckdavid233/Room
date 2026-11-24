extends CompositorEffect
## Sample the linear scene buffer before colour grading and the display transform.
## On GPU, a row is laid out as B..., G..., R... for the EXR scanline writer.
signal delivered(bytes:PackedByteArray, frames:int, dimensions:Vector2i)
const CODE:="""
#version 450
layout(local_size_x=16,local_size_y=16) in;
layout(rgba16f,set=0,binding=0) readonly uniform image2D scene;
layout(std430,set=0,binding=1) buffer Plate { float scan[]; } plate;
layout(push_constant,std430) uniform Info { uint width;uint height;uint frame;uint pad; } e;
void main(){
	uvec2 xy=gl_GlobalInvocationID.xy;
	if(xy.x>=e.width||xy.y>=e.height)return;
	uint base=xy.y*e.width*3u+xy.x;
	vec3 rgb=imageLoad(scene,ivec2(xy)).bgr;
	for(uint ch=0u;ch<3u;ch++){
		uint i=base+ch*e.width;
		float c=rgb[ch];
		if(isnan(c)||isinf(c))c=0.;
		plate.scan[i]=(e.frame==0u)?c:mix(plate.scan[i],c,1./float(e.frame+1u));
	}
}
"""
var rd:RenderingDevice
var shader:RID
var pipeline:RID
var data_buffer:RID
var dim:=Vector2i.ZERO
var frames:=0
var skip:=3
var limit:=1
var done:=false

func _init() -> void:
	effect_callback_type=EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color=true

func prepare(view:RenderSceneBuffersRD) -> bool:
	rd=RenderingServer.get_rendering_device()
	if not rd:return false
	dim=view.get_internal_size()
	if dim.x<=0 or dim.y<=0:return false
	var src:=RDShaderSource.new()
	src.source_compute=CODE
	var compiled:=rd.shader_compile_spirv_from_source(src)
	if compiled.compile_error_compute!="":return false
	shader=rd.shader_create_from_spirv(compiled)
	if not shader.is_valid():return false
	pipeline=rd.compute_pipeline_create(shader)
	data_buffer=rd.storage_buffer_create(dim.x*dim.y*12)
	return pipeline.is_valid() and data_buffer.is_valid()

func _render_callback(stage:int,render:RenderData) -> void:
	if done or stage!=effect_callback_type or frames>=limit:return
	if skip>0:skip-=1;return
	var buffers:=render.get_render_scene_buffers() as RenderSceneBuffersRD
	if not buffers or (not rd and not prepare(buffers)):
		done=true
		return
	var image:=RDUniform.new()
	image.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE
	image.binding=0
	image.add_id(buffers.get_color_layer(0))
	var output:=RDUniform.new()
	output.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	output.binding=1
	output.add_id(data_buffer)
	var set_:=UniformSetCacheRD.get_cache(shader,0,[image,output])
	if not set_.is_valid():done=true;return
	var list:=rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list,pipeline)
	rd.compute_list_bind_uniform_set(list,set_,0)
	rd.compute_list_set_push_constant(list,PackedInt32Array([dim.x,dim.y,frames,0]).to_byte_array(),16)
	rd.compute_list_dispatch(list,ceili(dim.x/16.),ceili(dim.y/16.),1)
	rd.compute_list_end()
	frames+=1

func read_plate() -> void:
	var bytes:=PackedByteArray()
	if not done and frames>0 and data_buffer.is_valid():bytes=rd.buffer_get_data(data_buffer)
	done=true
	if rd:
		for rid in [data_buffer,pipeline,shader]:
			if rid.is_valid():rd.free_rid(rid)
	emit_result.call_deferred(bytes,frames,dim)

func emit_result(bytes:PackedByteArray,n:int,dimensions:Vector2i) -> void:
	delivered.emit(bytes,n,dimensions)
