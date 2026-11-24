shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
uniform float strength=1.;
uniform vec3 tint=vec3(.58,.70,.76);
varying float alpha_factor;
void vertex(){
	float fall=fract(TIME*(.78+INSTANCE_CUSTOM.x*.63)+INSTANCE_CUSTOM.y);
	VERTEX.y+=3.9-5.4*fall;
	VERTEX.x+=.46*fall;
	alpha_factor=(.28+.72*INSTANCE_CUSTOM.z)*smoothstep(.00,.10,fall)*(1.-smoothstep(.89,1.,fall));
}
void fragment(){
	float fine=pow(max(0.,1.-abs(UV.x*2.-1.)),1.7)*sin(UV.y*3.141593);
	ALBEDO=tint;
	ALPHA=fine*alpha_factor*strength*.41;
}
