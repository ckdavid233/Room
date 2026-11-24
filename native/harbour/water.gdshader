shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform vec4 deep:source_color=vec4(.092,.30,.31,1.);
uniform vec4 shoal:source_color=vec4(.20,.43,.39,1.);
uniform vec2 ship;
uniform vec2 bow=vec2(0.,-1.);
uniform float speed=0.;
uniform float sea_time=0.;
varying vec2 coord;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.54531);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);}
void vertex(){
	coord=VERTEX.xz;
	VERTEX.y+=.014*sin(coord.x*1.81+coord.y*.72+sea_time*1.62)+.008*sin(coord.y*2.57-sea_time*1.31);
}
void fragment(){
	vec2 p=coord;
	float f=sin(p.x*2.7+p.y*3.4+sea_time*1.72)+.51*sin(p.x*1.4-p.y*5.8-sea_time*2.43);
	float ripple=sin(p.x*11.+p.y*8.3+f*1.8+sea_time*2.61);
	float mask=noise2(p*.56+vec2(.02,.08)*sea_time);
	float glint=smoothstep(.62,.93,ripple)*smoothstep(.61,.83,mask);
	vec2 delta=p-ship;
	float aft=-dot(delta,bow),across=abs(dot(delta,vec2(-bow.y,bow.x)));
	float spread=.26+max(aft,0.)*.27;
	float wake=exp(-pow((across-spread)/(.071+.025*max(aft,0.)),2.0));
	wake*=smoothstep(-.08,.72,aft)*(1.-smoothstep(1.,6.,aft))*clamp(speed*.62,0.,1.);
	float keel=exp(-across*across/.08)*smoothstep(.48,1.,aft)*(1.-smoothstep(1.,3.7,aft))*speed*.28;
	vec3 sea=mix(deep.rgb,shoal.rgb,clamp(mask*.66+.09*f,0.,1.));
	ALBEDO=mix(sea,vec3(.56,.67,.58),clamp((wake*.65+keel)*(.61+.39*ripple)+glint*.14,0.,.74));
	ROUGHNESS=.27+.12*(1.-mask);
	METALLIC=.29;
	SPECULAR=.82;
	NORMAL_MAP=normalize(vec3(.45+.16*cos(p.x*2.7+p.y*3.4+sea_time*1.72),.52+.16*ripple,.98));
}
