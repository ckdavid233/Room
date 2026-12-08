shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

varying float hind;
void vertex() { hind=COLOR.a; }

float mark(vec2 p, vec2 c, vec2 r) {
	return 1.0-smoothstep(.72,1.12,length((p-c)/r));
}
void fragment() {
	vec2 p=UV;
	float edge=clamp(length((p-vec2(.33,.44))*vec2(1.15,.90)),0.,1.);
	float fine=fract(sin(dot(floor(p*vec2(191.,144.)),vec2(12.9898,78.233)))*43758.5453);
	float stripe=sin(205.*p.x+39.*p.y)*.027;
	float fore=1.-smoothstep(.39,.65,edge);
	float band=smoothstep(.27,.38,edge)*(1.-smoothstep(.45,.54,edge));
	float dots=mark(p,vec2(.31,.37),vec2(.051,.041))+mark(p,vec2(.43,.61),vec2(.052,.051))
		+mark(p,vec2(.59,.54),vec2(.040,.050))+mark(p,vec2(.63,.40),vec2(.037,.046))
		+mark(p,vec2(.68,.30),vec2(.033,.038))+mark(p,vec2(.38,.19),vec2(.038,.029));
	vec3 margin=vec3(.095,.047,.028);
	vec3 copper=mix(vec3(.40,.085,.018),vec3(.80,.27,.045),smoothstep(.10,.76,p.x)+stripe);
	vec3 top=mix(margin,copper,mix(fore,band*.9,hind));
	top=mix(top,vec3(.039,.019,.013),clamp(dots*(1.-hind*.72),0.,.92));
	vec3 under=mix(vec3(.23,.16,.10),vec3(.54,.28,.13),fore*.72);
	under*=1.-min(.56,dots*.4);
	ALBEDO=(FRONT_FACING ? top : under)*(.94+fine*.11);
	ROUGHNESS=.78;
	SPECULAR=.22;
}
