shader_type canvas_item;
render_mode unshaded,blend_disabled;
uniform sampler2D reflected : hint_screen_texture,filter_linear,repeat_disable;
uniform sampler2D wear : filter_linear,repeat_disable;
uniform sampler2D wiping : filter_linear,repeat_disable;
uniform float mist=0.;
void fragment(){
	vec2 optical=SCREEN_UV;
	vec2 paper=vec2(1.-optical.x,optical.y);
	vec3 marks=texture(wear,paper).rgb;
	float clear=texture(wiping,paper).r;
	float fog=mist*clear*(.74+.26*marks.b);
	vec3 direct=texture(reflected,optical).rgb;
	vec3 glass=direct*vec3(.97,.985,.98);
	if(fog>.003){
	vec2 delta=vec2(.017,.008)*fog;
	vec3 blur=direct*.21;
	blur+=(texture(reflected,optical+delta).rgb+texture(reflected,optical-delta).rgb)*.11;
	blur+=(texture(reflected,optical+vec2(-delta.x,delta.y)).rgb+texture(reflected,optical+vec2(delta.x,-delta.y)).rgb)*.11;
	blur+=(texture(reflected,optical+vec2(delta.x*1.7,0.)).rgb+texture(reflected,optical-vec2(delta.x*1.7,0.)).rgb)*.105;
	blur+=(texture(reflected,optical+vec2(0.,delta.y*1.7)).rgb+texture(reflected,optical-vec2(0.,delta.y*1.7)).rgb)*.07;
	glass=mix(glass,blur,clamp(fog*1.55,0.,1.));
	glass=mix(glass,vec3(.148,.171,.164),fog*.49);
	}
	glass=mix(glass,vec3(.114,.108,.079),marks.r*.60+marks.g*.017);
	COLOR=vec4(glass,1.);
}
