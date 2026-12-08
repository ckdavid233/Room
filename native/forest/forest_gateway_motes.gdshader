shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float focus = 0.;
uniform float pulse = 0.;
varying float energy;
varying float hue;

void vertex(){
	vec4 grain=INSTANCE_CUSTOM;
	float life=fract(TIME*(.33+.24*grain.x)+grain.y);
	float sway=sin(TIME*(.83+grain.z)+grain.x*6.283);
	VERTEX.x+=sway*(.027+.025*pulse);
	VERTEX.y+=life*(.46+.30*pulse);
	VERTEX.x*=1.+pulse*.16;
	energy=focus*smoothstep(.02,.22,life)*(1.-smoothstep(.58,.97,life))*(.52+.48*grain.w);
	hue=grain.z;
}
void fragment(){
	float r=length(UV*2.-1.);
	float center=1.-smoothstep(.08,.51,r);
	float falloff=pow(max(0.,1.-r),2.1);
	ALBEDO=mix(vec3(.68,.79,.61),vec3(.91,.78,.57),hue);
	ALPHA=(center*.46+falloff*.27)*energy*(.69+pulse*.29);
}
