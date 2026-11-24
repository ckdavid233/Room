shader_type spatial;
render_mode cull_disabled,shadows_disabled;
uniform vec3 nozzle;
uniform vec3 velocity;
uniform float flight=.14;
uniform float width=.0026;
uniform bool amber=false;
void vertex(){
	float t=UV.y*flight;
	vec3 center=nozzle+velocity*t+vec3(0.,-4.905*t*t,0.);
	vec3 tangent=normalize(velocity+vec3(0.,-9.81*t,0.));
	vec3 side=normalize(cross(tangent,vec3(0.,0.,1.)));
	vec3 front=normalize(cross(side,tangent));
	float angle=UV.x*6.2831853;
	vec3 n=side*cos(angle)+front*sin(angle);
	float flow=width*mix(1.,.62,UV.y)*(1.+.115*sin(UV.y*39.-TIME*33.+cos(angle*3.)));
	VERTEX=center+n*flow;
	NORMAL=n;
}
void fragment(){
	ALBEDO=amber?vec3(.27,.12,.037):vec3(.56,.70,.71);
	METALLIC=.22;
	ROUGHNESS=.12;
	SPECULAR=.85;
	ALPHA=.67;
}
