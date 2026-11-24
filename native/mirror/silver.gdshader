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
	vec2 delta=vec2(.017,.008)*fog;
	vec3 direct=texture(reflected,optical).rgb;
	vec3 blur=direct*.21;
	blur+=(texture(reflected,optical+delta).rgb+texture(reflected,optical-delta).rgb)*.11;
	blur+=(texture(reflected,optical+vec2(-delta.x,delta.y)).rgb+texture(reflected,optical+vec2(delta.x,-delta.y)).rgb)*.11;
	blur+=(texture(reflected,optical+vec2(delta.x*1.7,0.)).rgb+texture(reflected,optical-vec2(delta.x*1.7,0.)).rgb)*.105;
	blur+=(texture(reflected,optical+vec2(0.,delta.y*1.7)).rgb+texture(reflected,optical-vec2(0.,delta.y*1.7)).rgb)*.07;
	vec3 resolved=mix(direct,blur,clamp(fog*1.6+marks.g*.08,0.,1.));
	vec3 glass=pow(max(vec3(0.),resolved),vec3(1.30)) * vec3(.84,.88,.85);
	glass=mix(glass,vec3(.34,.39,.36),fog*.56+marks.g*.035);
	glass=mix(glass,vec3(.114,.108,.066),marks.r*.85);
	COLOR=vec4(glass,1.);
}
