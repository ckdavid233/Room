shader_type canvas_item;
render_mode unshaded;
uniform float ev=0.;
uniform int transform_mode=0;
uniform bool clipped=false;
vec3 display_rgb(vec3 c){
	return mix(c*12.92,1.055*pow(max(c,vec3(0.)),vec3(1./2.4))-.055,greaterThan(c,vec3(.0031308)));
}
void fragment(){
	float x=clamp(UV.x,.00015,.99985);
	vec3 radiance=vec3(texture(TEXTURE,vec2((2.+x)/3.,UV.y)).r,texture(TEXTURE,vec2((1.+x)/3.,UV.y)).r,texture(TEXTURE,vec2(x/3.,UV.y)).r);
	vec3 c=max(vec3(0.),radiance*exp2(ev));
	vec3 shown=c;
	if(transform_mode==0)shown=(c*(2.51*c+.03))/(c*(2.43*c+.59)+.14);
	if(transform_mode==1)shown=c/(1.+c);
	vec3 col=display_rgb(clamp(shown,vec3(0.),vec3(1.)));
	if(clipped&&max(c.r,max(c.g,c.b))>1.&&mod(FRAGCOORD.x+FRAGCOORD.y,13.)<3.)col=mix(col,vec3(1.,.25,.07),.82);
	COLOR=vec4(col,1.);
}
