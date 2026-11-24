shader_type canvas_item;
render_mode unshaded,blend_disabled;
uniform sampler2D overprint : hint_default_black,filter_linear,repeat_disable;
uniform bool twice=false;
uniform bool negative=false;
uniform float contrast=1.;
uniform float fog=.065;
uniform float grain=.024;
uniform float speed=0.;
uniform float seed=0.;
uniform vec3 sensitivity=vec3(.24,.64,.12);
float random_at(vec2 p){
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973)+seed);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
vec3 linear_rgb(vec3 c){return mix(c/12.92,pow((c+.055)/1.055,vec3(2.4)),greaterThan(c,vec3(.04045)));}
float encoded(float y){return y<.0031308?12.92*y:1.055*pow(y,1./2.4)-.055;}
void fragment(){
	vec3 exposure=linear_rgb(texture(TEXTURE,UV).rgb);
	if(twice)exposure+=linear_rgb(texture(overprint,UV).rgb);
	float stops=log2(max(dot(exposure,sensitivity),.00018)/.18)+speed;
	float silver=1./(1.+exp(-(.83*contrast)*(stops-.82)));
	vec2 p=UV/TEXTURE_PIXEL_SIZE;
	float clump=(random_at(floor(p))-.5)*.73+(random_at(floor(p*.51))-.5)*.27;
	float density=clamp(fog+1.94*silver+grain*clump*(.45+1.6*sqrt(max(.001,silver*(1.-silver)))),.016,2.36);
	float transmittance=pow(10.,-density);
	float paper=clamp((density-.07)/1.94,0.,1.);
	paper=pow(paper,1.63);
	float value=encoded(negative?transmittance:paper);
	COLOR=vec4(clamp(vec3(value)*(negative?vec3(1.028,1.010,.969):vec3(1.009,1.0,.977)),0.,1.),1.);
}
