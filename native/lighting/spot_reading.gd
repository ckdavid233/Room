extends CompositorEffect
## A single workgroup takes four samples of the actual HDR lighting buffer.
## Only four floats return to the CPU. No screenshot or offscreen duplicate.
signal measured(value:Color,request:int)
const KERNEL:="""
#version 450
layout(local_size_x=1) in;
layout(rgba16f,set=0,binding=0) uniform readonly image2D scene;
layout(set=0,binding=1,std430) buffer Reading { vec4 rgb; } result;
layout(push_constant,std430) uniform Spot { vec2 uv; uint count; uint pad; } spot;
void main(){
	ivec2 dim=imageSize(scene),center=ivec2(spot.uv*vec2(dim));
	vec3 total=vec3(0.);float weight=0.;
	for(int y=-3;y<=3;y++)for(int x=-3;x<=3;x++){
		float w=exp(-.14*float(x*x+y*y));
		total+=w*max(imageLoad(scene,clamp(center+ivec2(x,y),ivec2(0),dim-1)).rgb,vec3(0.));
		weight+=w;
	}
	vec3 sample_color=total/weight;
	result.rgb=vec4((spot.count==0u?vec3(0.):result.rgb.rgb)+sample_color*.25,1.);
}
"""
var rd:RenderingDevice
var shader:RID
var pipeline:RID
var storage:RID
var guard:=Mutex.new()
var count:=-1
var serial:=0
var uv:=Vector2(.5,.5)

func _init() -> void:
	effect_callback_type=EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color=true
	enabled=false

func request(at:Vector2,tag:int) -> void:
	guard.lock()
	uv=at
	serial=tag
	count=0
	guard.unlock()
	enabled=true

func make_pipeline() -> bool:
	if shader.is_valid():return pipeline.is_valid() and storage.is_valid()
	rd=RenderingServer.get_rendering_device()
	if not rd:return false
	var source:=RDShaderSource.new()
	source.source_compute=KERNEL
	var spv:=rd.shader_compile_spirv_from_source(source)
	if not spv.compile_error_compute.is_empty():
		push_warning(spv.compile_error_compute)
		return false
	shader=rd.shader_create_from_spirv(spv)
	if not shader.is_valid():return false
	pipeline=rd.compute_pipeline_create(shader)
	storage=rd.storage_buffer_create(16)
	return pipeline.is_valid() and storage.is_valid()

func _render_callback(stage:int,data:RenderData) -> void:
	if stage!=effect_callback_type:return
	guard.lock()
	var frame:=count
	var pos:=uv
	var id:=serial
	if frame>=0:count=frame+1 if frame<3 else -1
	guard.unlock()
	if frame<0:return
	var buffers:=data.get_render_scene_buffers() as RenderSceneBuffersRD
	if not buffers or not make_pipeline():
		done.call_deferred(Color(-1,-1,-1),id)
		return
	var image:=RDUniform.new()
	image.binding=0
	image.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE
	image.add_id(buffers.get_color_layer(0))
	var buffer:=RDUniform.new()
	buffer.binding=1
	buffer.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	buffer.add_id(storage)
	var bindings:=UniformSetCacheRD.get_cache(shader,0,[image,buffer])
	var args:=PackedFloat32Array([pos.x,pos.y,0.,0.]).to_byte_array()
	args.encode_u32(8,frame)
	var list:=rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list,pipeline)
	rd.compute_list_bind_uniform_set(list,bindings,0)
	rd.compute_list_set_push_constant(list,args,16)
	rd.compute_list_dispatch(list,1,1,1)
	rd.compute_list_end()
	if frame==3:
		var accepted:=rd.buffer_get_data_async(storage,received.bind(id))
		if accepted!=OK:received(rd.buffer_get_data(storage),id)

func received(bytes:PackedByteArray,id:int) -> void:
	var v:=bytes.to_float32_array()
	var c:=Color(v[0],v[1],v[2]) if v.size()>=4 else Color(-1,-1,-1)
	done.call_deferred(c,id)

func done(value:Color,id:int) -> void:
	guard.lock()
	var current:=id==serial
	guard.unlock()
	if current:
		enabled=false
		measured.emit(value,id)

func dispose() -> void:
	enabled=false
	RenderingServer.call_on_render_thread(free_gpu)

func free_gpu() -> void:
	if rd:
		for h in [storage,pipeline,shader]:
			if h.is_valid():rd.free_rid(h)
