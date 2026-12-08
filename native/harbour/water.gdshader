shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform vec4 deep:source_color=vec4(.092,.30,.31,1.);
uniform vec4 shoal:source_color=vec4(.20,.43,.39,1.);
uniform vec2 ship;
uniform vec2 bow=vec2(0.,-1.);
uniform float speed=0.;
uniform float sea_time=0.;
uniform vec2 range_a;
uniform vec2 range_b;
uniform bool ranges_visible=false;
uniform float route_tint=.40;
varying vec2 coord;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.54531);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);}
void vertex(){
	coord=VERTEX.xz;
	VERTEX.y+=.014*sin(coord.x*1.81+coord.y*.72+sea_time*1.62)+.008*sin(coord.y*2.57-sea_time*1.31);
}
float harbour_glimmer(vec2 p,vec2 at,float chop){
	vec2 v=p-at;
	float col=exp(-abs(v.x)*13.0-abs(v.y)*1.72);
	float wave=.48+.52*smoothstep(-.63,.65,sin(v.y*49.0+chop*2.7-sea_time*2.1));
	return col*wave*smoothstep(.01,.08,length(v));
}
void fragment(){
	vec2 p=coord;
	float f=sin(p.x*2.7+p.y*3.4+sea_time*1.72)+.51*sin(p.x*1.4-p.y*5.8-sea_time*2.43);
	float ripple=sin(p.x*11.+p.y*8.3+f*1.45+sea_time*2.61);
	// A second finer ripple gives direction to the harbour sheen without UV noise.
	float capillary=sin(p.x*21.0-p.y*11.9+f*.66-sea_time*2.48);
	float mask=noise2(p*.56+vec2(.02,.08)*sea_time);
	float glint=smoothstep(.62,.93,ripple)*smoothstep(.61,.83,mask);
	vec2 delta=p-ship;
	float aft=-dot(delta,bow),across=abs(dot(delta,vec2(-bow.y,bow.x)));
	float spread=.26+max(aft,0.)*.27;
	float wake=exp(-pow((across-spread)/(.071+.025*max(aft,0.)),2.0));
	wake*=smoothstep(-.08,.72,aft)*(1.-smoothstep(1.,6.,aft))*clamp(speed*.62,0.,1.);
	float keel=exp(-across*across/.065)*smoothstep(.40,1.,aft)*(1.-smoothstep(.95,3.8,aft))*speed*.25;
	float broken_foam=clamp(.49+.33*ripple+.15*capillary,.0,.94);
	vec3 sea=mix(deep.rgb,shoal.rgb,clamp(mask*.66+.09*f,0.,1.));
	float facing=clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0);
	float grazing=pow(1.0-facing,3.5)*(.12+route_tint*.07);
	sea=mix(sea,vec3(.39,.52,.59),grazing);
	ALBEDO=mix(sea,vec3(.58,.68,.61),clamp((wake*.79+keel)*broken_foam+glint*.092,0.,.70));
	float light_band=0.0;
	if(ranges_visible){
		light_band=harbour_glimmer(p,range_a,ripple)+harbour_glimmer(p,range_b,ripple);
	}
	EMISSION=vec3(.65,.36,.10)*light_band*route_tint*.72;
	ROUGHNESS=.27+.12*(1.-mask);
	METALLIC=.29;
	SPECULAR=.82;
	NORMAL_MAP=vec3(.50+.095*cos(p.x*2.7+p.y*3.4+sea_time*1.72)+.035*capillary,.50+.095*ripple,.99);
	NORMAL_MAP_DEPTH=.64;
}
