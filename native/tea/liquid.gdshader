shader_type spatial;
render_mode cull_disabled,depth_draw_never;
uniform vec4 pigment:source_color=vec4(.57,.34,.11,1.);
uniform float fill=.7;
uniform float ripples=.0;
uniform float radius=.038;
varying vec2 surface;
void vertex(){surface=VERTEX.xz/radius;}
void fragment(){
	float r=clamp(length(surface),0.,1.);
	vec2 delta=surface-vec2(-.13,.11);
	float dist=length(delta);
	float ripple=ripples*exp(-dist*2.3)*sin(dist*38.-TIME*19.);
	float edge=smoothstep(.86,1.,r);
	vec3 thin=mix(vec3(.55,.47,.30),pigment.rgb,.57);
	vec3 deep=pigment.rgb*mix(.80,.48,fill);
	ALBEDO=mix(deep,thin,edge*.63)+vec3(.025,.020,.006)*ripple;
	ROUGHNESS=.13+abs(ripple)*.030;
	SPECULAR=.91;
	METALLIC=.10;
	NORMAL_MAP=vec3(.5+delta.x*ripple*.12+.10*surface.x*edge,.5+delta.y*ripple*.12+.10*surface.y*edge,1.);
	ALPHA=clamp(.72+fill*.17-edge*.19,0.,.94);
}
