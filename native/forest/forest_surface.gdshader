shader_type spatial;
render_mode cull_disabled;

uniform int style = 0;
uniform vec4 tint : source_color = vec4(.42,.43,.24,1.);
uniform bool has_scan=false;
uniform bool has_normal=false;
uniform sampler2D scan : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scan_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_trail_scan=false;
uniform bool has_litter=false;
uniform sampler2D litter_scan : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D trail_scan : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D trail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 ground_pos;
varying vec3 ground_n;

float hash(vec3 a){
	return fract(sin(dot(a,vec3(31.62,127.1,231.7)))*43758.54);
}
void vertex(){
	ground_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if(style==4){
		float sway=sin(TIME*.87+ground_pos.x*.77+ground_pos.z*.48);
		float flutter=sin(TIME*3.3+ground_pos.x*3.79-ground_pos.z);
		float anchor=clamp(ground_pos.y*.41,0.,1.);
		VERTEX.x+=anchor*anchor*(sway*.041+flutter*UV.x*.016);
		VERTEX.z-=anchor*anchor*sway*.018;
	}
	ground_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 p=ground_pos;
	vec3 n=normalize(ground_n);
	vec3 raw=pow(max(COLOR.rgb,vec3(0.)),vec3(1.95));
	// Fade subpixel procedural noise instead of letting it crawl when walking.
	float footprint=max(length(dFdx(p)),length(dFdy(p)))*157.;
	float speck=mix(.5,hash(floor(p*157.)),1.-smoothstep(.33,1.35,footprint));
	float clumps=sin(p.x*3.87+p.z*4.21)*sin(p.z*3.38-p.x*2.31);
	vec3 color=tint.rgb*(.69+.32*speck+.13*clumps);
	float dry=.88;
	if(style==0){
		vec3 soil_normal=vec3(.5,.5,1.);
		float normal_depth=0.;
		vec3 mud=vec3(.34,.29,.23);
		vec3 moss=vec3(.22,.32,.095);
		float patches=clamp((COLOR.g-.43)*2.0+clumps*.13,0.,.83);
		color=mix(mud,moss,patches)*(.61+.40*COLOR.r)*(.69+.17*speck+.19*abs(clumps));
		if(has_scan){
			vec3 photo=texture(scan,UV).rgb;
			color*=mix(vec3(.27),photo*1.92,.61)*1.82;
			if(has_normal){
				soil_normal=texture(scan_normal,UV).rgb;
				normal_depth=.62;
			}
		}
		dry=clamp(COLOR.a,.56,.98);
		if(has_trail_scan){
			vec2 scan_uv=UV*1.34+vec2(.17,-.19);
			float edge_noise=.49+.22*sin(p.x*7.5+p.z*4.9)*sin(p.z*7.3-p.x*5.1);
			float trail=smoothstep(.16,.76,COLOR.b+(edge_noise-.5)*.23)*.86;
			vec4 scanned=texture(trail_scan,scan_uv);
			// Brown needles and granular compacted soil, not a uniformly bright stripe.
			vec3 compacted=scanned.rgb*vec3(.71,.75,.72);
			color=mix(color,compacted,trail);
			vec3 alternate=texture(trail_normal,scan_uv).rgb;
			soil_normal=mix(soil_normal,alternate,trail);
			normal_depth=mix(normal_depth,.37,trail);
			dry=mix(dry,clamp(scanned.a,.70,.99),trail);
		}
		if(has_litter){
			vec2 foliage_uv=p.xz*.47+vec2(.12,-.21);
			float mottled=sin(p.x*.94+p.z*1.4)*sin(p.z*.76-p.x*.58);
			float bank_cover=smoothstep(.16,.70,(COLOR.g-.42)*2.12+.23+.18*mottled)*.87;
			bank_cover*=1.-smoothstep(.12,.70,COLOR.b);
			vec3 litter_color=texture(litter_scan,foliage_uv).rgb*vec3(.97,1.04,.88);
			color=mix(color,litter_color,bank_cover);
			soil_normal=mix(soil_normal,texture(litter_normal,foliage_uv).rgb,bank_cover);
			normal_depth=mix(normal_depth,.59,bank_cover);
		}
		NORMAL_MAP=soil_normal;
		NORMAL_MAP_DEPTH=normal_depth;
	}else if(style==1){
		float cleavage=sin(p.y*25.8+p.x*3.1+sin(p.z*2.1)*.69);
		float seams=smoothstep(.79,.968,cleavage);
		float moss=smoothstep(.32,.74,n.y*.68+COLOR.g*.46+clumps*.20);
		color=mix(vec3(.185,.209,.193),vec3(.147,.231,.069),moss);
		color*=.73+.24*speck+.16*COLOR.r-.15*seams;
		if(has_scan){
			vec2 planar=n.y>.55?p.xz*.51:vec2(p.x+p.z,p.y)*.58;
			color*=mix(vec3(.88),texture(scan,planar).rgb*1.6,.46);
		}
		if(has_litter){
			vec2 stone_face=n.y>.50?p.xz*.76:vec2(p.x+p.z,p.y)*.68;
			vec3 leaf_bits=texture(litter_scan,stone_face).rgb;
			color=mix(color,leaf_bits*vec3(.72,.86,.68),moss*.54);
		}
		dry=mix(.52,.92,moss);
	}else if(style==2 || style==3){
		vec2 timber=style==2?vec2(p.x-p.z,p.y):vec2(abs(n.z)>.45?p.y:p.x+p.z,abs(n.z)>.45?p.x:p.z);
		float warp=sin(timber.y*4.6+sin(timber.x*7.9)*.57)*.78;
		float grain=sin(timber.x*(style==2?43.:68.)+warp+sin(timber.y*8.7)*.80);
		float worn=smoothstep(.59,.97,abs(clumps));
		color=tint.rgb*(.60+raw*.58)*(.90+.10*grain+.08*speck-.075*worn);
		if(has_scan) {
			vec2 uv=style==2?vec2((p.x+p.z)*.82,p.y*.43):vec2(timber.y*.63,timber.x*.55);
			vec3 fiber=texture(scan,uv).rgb;
			color*=mix(vec3(.97),fiber*2.6+.28,.72);
			if(has_normal) {
				NORMAL_MAP=texture(scan_normal,uv).rgb;
				NORMAL_MAP_DEPTH=.46;
			}
		}
		if(style==2) {
			float root_moss=(1.-smoothstep(.29,1.81,p.y))*(.4+.37*clumps);
			color=mix(color,color*vec3(.64,.87,.45),root_moss);
		}
		dry=.79;
	}else if(style==4){
		float vein=1.-smoothstep(.038,.12,abs(UV.x-.51));
		color=mix(raw*.53,raw*.93,max(0.,n.y))*(.91+.10*speck);
		color=mix(color,color*1.16,vein*.42);
		EMISSION=raw*.046*(.62+.38*abs(n.y));
		dry=.77;
	}else if(style==5){
		vec3 sight=normalize(CAMERA_POSITION_WORLD-p);
		float glass_edge=pow(1.-abs(dot(n,sight)),2.2);
		float silhouette=smoothstep(-.13,.72,sin(p.x*19.2+p.z*8.7+sight.x*3.4)*sin(p.y*3.1+sight.y*4.4));
		float sky=clamp((p.y-1.43)*1.27,0.,1.);
		color=tint.rgb*mix(.19,1.04,sky)*mix(.46,.87,silhouette);
		color+=vec3(.11,.17,.16)*glass_edge*.29;
		dry=.18;
	}else if(style==6){
		vec2 center=UV-vec2(.49,.52);
		float r=length(center*vec2(1.,1.13));
		float ring=sin(r*114.+sin(center.x*17.+center.y*11.)*.72);
		float split=pow(abs(sin(atan(center.y,center.x)*5.2+.55)),23.)*smoothstep(.18,.57,r);
		color=tint.rgb*(.80+.15*ring+.16*speck-.33*split);
		dry=.83;
	}else if(style==7){
		color=tint.rgb*(.61+.30*speck+.10*clumps);
		dry=.56;
		METALLIC=.69;
	}
	if(style==0)AO=clamp(.88+.10*clumps+.04*speck,.72,1.);
	if(style==1)AO=clamp(.85+.16*n.y+.10*clumps,.68,1.);
	ALBEDO=color;
	ROUGHNESS=dry;
	SPECULAR=.38;
}
