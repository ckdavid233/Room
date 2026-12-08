extends CompositorEffect
## Post-lighting temporal cleanup for the moving full-path preset. Histories
## belong to the main camera's render buffers and expire with its resolution.
const CONTEXT:=&"afterlight_temporal"
const READ_NAMES:=[&"radiance0",&"radiance1"]
const FILTER:="""
#version 450
layout(local_size_x=8,local_size_y=8) in;
layout(rgba16f,set=0,binding=0) uniform readonly image2D current_light;
layout(set=0,binding=1) uniform sampler2D scene_depth;
layout(rg16f,set=0,binding=2) uniform readonly image2D motion;
layout(set=0,binding=3) uniform sampler2D previous_light;
layout(rgba16f,set=0,binding=4) uniform writeonly image2D result;
layout(push_constant,std430) uniform Parameters { uint previous_valid; float blend; uint pad0; uint pad1; vec4 reactive_mirror; } params;
float lum(vec3 c){return dot(c,vec3(.2126,.7152,.0722));}
void main(){
	ivec2 pos=ivec2(gl_GlobalInvocationID.xy),extent=imageSize(current_light);
	if(any(greaterThanEqual(pos,extent)))return;
	vec2 inv_size=1./vec2(extent);
	vec2 uv=(vec2(pos)+.5)*inv_size;
	vec3 center=max(imageLoad(current_light,pos).rgb,vec3(0.));
	float depth=texelFetch(scene_depth,pos,0).x;
	vec2 velocity=imageLoad(motion,pos).xy;
	vec2 prior_uv=uv+velocity;
	// The mirror texture has its own camera. Its contents can move while
	// this world sees a stationary glass plane with zero velocity.
	bool mirror=all(greaterThanEqual(uv,params.reactive_mirror.xy)) &&
		all(lessThan(uv,params.reactive_mirror.zw));
	bool inside=!mirror && params.previous_valid!=0u && depth>0. &&
		all(greaterThan(prior_uv,inv_size)) && all(lessThan(prior_uv,vec2(1.)-inv_size));
	if(!inside){imageStore(result,pos,vec4(center,depth));return;}
	vec4 prev=textureLod(previous_light,prior_uv,0.);
	float depth_error=abs(prev.a-depth)/max(depth,.0005);
	float speed=length(velocity*vec2(extent));
	if(depth_error>.045+min(.055,speed*.002)){imageStore(result,pos,vec4(center,depth));return;}
	vec3 mean=center,m2=center*center;
	float n=1.;
	for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
		if(i==0 && j==0)continue;
		ivec2 p=clamp(pos+ivec2(i,j),ivec2(0),extent-1);
		float neighbor_depth=texelFetch(scene_depth,p,0).x;
		float w=1.-smoothstep(.008,.045,abs(neighbor_depth-depth)/max(depth,.0005));
		vec3 v=max(imageLoad(current_light,p).rgb,vec3(0.));
		mean+=v*w;m2+=v*v*w;n+=w;
	}
	mean/=n;
	vec3 sigma=sqrt(max(m2/n-mean*mean,vec3(0.)));
	vec3 envelope=1.45*sigma+(.012*mean+.001);
	vec3 history=clamp(prev.rgb,min(center,mean-envelope),max(center,mean+envelope));
	float delta=abs(lum(prev.rgb)-lum(center));
	float sigma_lum=lum(sigma);
	float edge=clamp(sigma_lum/max(lum(center)+.045,.06),0.,1.);
	float reaction=1.-smoothstep(.08+2.*sigma_lum,.24+4.*sigma_lum,delta);
	// Keep more history only on stationary, depth-matched pixels. As soon as
	// a silhouette or camera moves, revert to the original responsive blend.
	float steady=1.-smoothstep(.35,2.5,speed);
	float keep=mix(params.blend,.89,steady*(1.-.38*edge));
	float weight=keep*reaction*(1.-.45*smoothstep(2.,24.,speed))*(1.-.37*edge);
	imageStore(result,pos,vec4(mix(center,history,weight),depth));
}
"""
const PRESENT:="""
#version 450
layout(local_size_x=8,local_size_y=8) in;
layout(rgba16f,set=0,binding=0) uniform readonly image2D source;
layout(rgba16f,set=0,binding=1) uniform image2D dest;
void main(){
	ivec2 p=ivec2(gl_GlobalInvocationID.xy);
	if(any(greaterThanEqual(p,imageSize(dest))))return;
	imageStore(dest,p,vec4(imageLoad(source,p).rgb,imageLoad(dest,p).a));
}
"""
var rd:RenderingDevice
var shaders:Array[RID]=[]
var pipelines:Array[RID]=[]
var sampler:RID
var gate:=Mutex.new()
var revision:=0
var reactive_mirror:=Rect2()
var used_revision:=-1
var index:=0
var warned:=false
func _init() -> void:
	effect_callback_type=EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color=true
	access_resolved_depth=true
	needs_motion_vectors=true
	enabled=false
func invalidate() -> void:
	gate.lock()
	revision+=1
	gate.unlock()
func set_reactive_mirror(rect:Rect2) -> void:
	gate.lock()
	reactive_mirror=rect
	gate.unlock()
func prepare() -> bool:
	if warned:return false
	if pipelines.size()==2:return true
	rd=RenderingServer.get_rendering_device()
	if not rd:return false
	for code:String in [FILTER,PRESENT]:
		var source:=RDShaderSource.new()
		source.source_compute=code
		var spv:=rd.shader_compile_spirv_from_source(source)
		if not spv.compile_error_compute.is_empty():
			warned=true;push_error(spv.compile_error_compute);return false
		var shader:=rd.shader_create_from_spirv(spv)
		var pipeline:=rd.compute_pipeline_create(shader)
		shaders.append(shader);pipelines.append(pipeline)
	var state:=RDSamplerState.new()
	state.min_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	state.mag_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	sampler=rd.sampler_create(state)
	return sampler.is_valid()
func uniform(binding:int,id:RID,sampled:=false) -> RDUniform:
	var u:=RDUniform.new()
	u.binding=binding
	u.uniform_type=RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE if sampled else RenderingDevice.UNIFORM_TYPE_IMAGE
	if sampled:u.add_id(sampler)
	u.add_id(id)
	return u
func _render_callback(stage:int,data:RenderData) -> void:
	if stage!=effect_callback_type or not prepare():return
	var buffers:=data.get_render_scene_buffers() as RenderSceneBuffersRD
	if not buffers or buffers.get_view_count()!=1:return
	var extent:=buffers.get_internal_size()
	var color:=buffers.get_color_layer(0)
	var depth:=buffers.get_depth_layer(0)
	var motion:=buffers.get_velocity_layer(0)
	if not color.is_valid() or not depth.is_valid() or not motion.is_valid() or extent.x<1:return
	var fresh:=not buffers.has_texture(CONTEXT,READ_NAMES[0])
	if fresh:
		for label:StringName in READ_NAMES:
			buffers.create_texture(CONTEXT,label,RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT,RenderingDevice.TEXTURE_SAMPLES_1,extent,1,1,true,false)
	var prev:=buffers.get_texture(CONTEXT,READ_NAMES[index])
	var dest:=buffers.get_texture(CONTEXT,READ_NAMES[1-index])
	var first:=UniformSetCacheRD.get_cache(shaders[0],0,[uniform(0,color),uniform(1,depth,true),uniform(2,motion),uniform(3,prev,true),uniform(4,dest)])
	var second:=UniformSetCacheRD.get_cache(shaders[1],0,[uniform(0,dest),uniform(1,color)])
	if not first.is_valid() or not second.is_valid():return
	gate.lock()
	var current:=revision
	var reactive:=reactive_mirror
	gate.unlock()
	var push:=PackedByteArray()
	push.resize(32)
	push.encode_u32(0,int(not fresh and used_revision==current))
	push.encode_float(4,.73)
	push.encode_float(16,reactive.position.x)
	push.encode_float(20,reactive.position.y)
	push.encode_float(24,reactive.end.x)
	push.encode_float(28,reactive.end.y)
	used_revision=current
	var list:=rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list,pipelines[0])
	rd.compute_list_bind_uniform_set(list,first,0)
	rd.compute_list_set_push_constant(list,push,push.size())
	rd.compute_list_dispatch(list,ceili(extent.x/8.),ceili(extent.y/8.),1)
	rd.compute_list_add_barrier(list)
	rd.compute_list_bind_compute_pipeline(list,pipelines[1])
	rd.compute_list_bind_uniform_set(list,second,0)
	rd.compute_list_dispatch(list,ceili(extent.x/8.),ceili(extent.y/8.),1)
	rd.compute_list_end()
	index=1-index
func dispose() -> void:
	enabled=false
	RenderingServer.call_on_render_thread(release_gpu)
func release_gpu() -> void:
	if not rd:return
	for pipe:RID in pipelines:
		if pipe.is_valid():rd.free_rid(pipe)
	for shader:RID in shaders:
		if shader.is_valid():rd.free_rid(shader)
	if sampler.is_valid():rd.free_rid(sampler)
