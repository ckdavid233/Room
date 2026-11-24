shader_type spatial;
render_mode unshaded,cull_disabled,shadows_disabled,depth_draw_never;
uniform float intensity=.55;
uniform float breeze=.15;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){
	vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);
}
void vertex(){
	vec3 anchor=MODEL_MATRIX[3].xyz;
	mat4 billboard=mat4(vec4(INV_VIEW_MATRIX[0].xyz,0.),vec4(0.,1.,0.,0.),vec4(INV_VIEW_MATRIX[2].xyz,0.),vec4(anchor,1.));
	MODELVIEW_MATRIX=VIEW_MATRIX*billboard;
}
void fragment(){
	float h=1.-UV.y;
	float n=noise2(vec2(UV.x*4.+TIME*.29,h*5.-TIME*.8));
	float curl=.31*sin(h*8.2-TIME*2.)+.17*sin(h*17.-TIME*1.46)+breeze*.34;
	float lateral=(UV.x-.5)*2.-h*curl;
	float wisps=exp(-pow(lateral/(.043+.24*h),2.))*(.38+.62*n);
	float b=noise2(vec2(lateral*11.+TIME*.15,h*8.-TIME*1.3));
	float fade=smoothstep(0.,.06,h)*(1.-smoothstep(.19,1.,h));
	ALBEDO=vec3(.84,.85,.79);
	ALPHA=clamp(wisps*fade*(.44+.56*b)*intensity*.54,0.,.44);
}
