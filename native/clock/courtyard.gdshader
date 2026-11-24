shader_type sky;
uniform sampler2D day_view : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D night_view : source_color,filter_linear_mipmap,repeat_enable;
uniform float twilight : hint_range(0.,1.)=0.;
void sky(){
	vec3 day=texture(day_view,SKY_COORDS).rgb;
	vec3 night=texture(night_view,SKY_COORDS).rgb;
	COLOR=mix(day,night,twilight);
}
