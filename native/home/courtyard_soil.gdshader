shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

uniform sampler2D leaf_litter : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float daylight = .75;
uniform float wetness = 0.;
varying vec3 soil_world;

void vertex(){
	soil_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 p=soil_world.xz;
	// Match the real 2 m source scale, break long repeat along the coping.
	vec3 a=texture(leaf_litter,p*.51).rgb;
	vec3 b=texture(leaf_litter,vec2(-p.y,p.x)*.482+vec2(.24,.39)).rgb;
	float field=.5+.5*sin(p.x*2.22+p.y*.91)*sin(p.y*3.1-p.x*.82);
	vec3 earth=mix(a,b,smoothstep(.27,.73,field));
	float local_width=min(abs(p.y+4.03),abs(p.y-1.19));
	float edge=min(2.39-abs(p.x-14.8),.53-local_width);
	float rim_shadow=mix(.58,1.,smoothstep(0.,.16,edge));
	float damp=wetness*(.60+.31*field);
	vec3 sky=mix(vec3(.075,.115,.177),vec3(.88,.83,.72),daylight);
	ALBEDO=earth*vec3(.84,.72,.58)*sky*rim_shadow*(1.-.32*damp);
}
