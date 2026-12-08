shader_type spatial;
render_mode cull_back;
uniform float amplitude=0.0;
varying vec2 pan_pos;
void vertex(){
	pan_pos=VERTEX.xz/.234;
}
void fragment(){
	float r=length(pan_pos);
	float q=r*39.-TIME*5.8;
	float quiet=.004*cos(pan_pos.x*15.+TIME*1.5)*sin(pan_pos.y*13.-TIME*1.2);
	float w=amplitude*.084*sin(q)*(1.-smoothstep(.56,1.,r))*smoothstep(.04,.15,r);
	NORMAL_MAP=vec3(.5+quiet+w*pan_pos.x,.5-quiet+w*pan_pos.y,1.);
	NORMAL_MAP_DEPTH=.66;
	ALBEDO=mix(vec3(.058,.073,.077),vec3(.13,.124,.098),smoothstep(.68,1.,r));
	ROUGHNESS=clamp(.18+abs(w)*.72+smoothstep(.87,1.,r)*.18,.15,.43);
	SPECULAR=.64;
}
