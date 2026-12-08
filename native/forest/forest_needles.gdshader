shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D sprouts : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 shade_normal;

void vertex() {
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float hold=1.-UV.y;
	float storm=sin(TIME*.93+p.x*.72-p.z*.37)+.23*sin(TIME*2.81+p.z*.74);
	float branch=clamp(p.y*.24,0.,1.);
	VERTEX.x+=(.023*branch*branch+.027*hold*hold)*storm;
	VERTEX.z-=.017*branch*hold*storm;
	VERTEX.y+=.008*hold*hold*sin(TIME*4.1+p.z*1.77);
	shade_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec4 twig=texture(sprouts,UV);
	vec3 bary=pow(max(COLOR.rgb,vec3(0.)),vec3(1.2));
	vec3 mint=twig.rgb*(1.17+clamp(shade_normal.y,0.,1.)*.16);
	ALBEDO=mix(mint,mint*bary,.37);
	EMISSION=mint*.029*(.65+.35*abs(shade_normal.y));
	ROUGHNESS=.86;
	SPECULAR=.27;
	ALPHA=twig.a;
	ALPHA_SCISSOR_THRESHOLD=.34;
}
