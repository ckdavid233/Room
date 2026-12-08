shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;

uniform vec4 tint : source_color = vec4(.4,.4,.4,1.);
uniform int style = 0;
uniform float daylight = .75;
uniform float wetness = 0.;
uniform bool detailed = true;
uniform float wind_motion : hint_range(0.,1.) = 1.;
uniform float wind_test_phase = -1.;
varying vec3 point;
varying vec3 norm;

float hash(vec2 p) {
	return fract(sin(dot(p,vec2(41.31,289.3)))*43758.54);
}
void vertex() {
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// Anchored weighted vertex sway, inspired by Kiln's foliage_wind (MIT).
	// https://github.com/jamespadgett/kiln-godot-shaders/blob/main/shaders/3d/foliage_wind.gdshader
	// This implementation uses shared spatial gusts and authored blade-tip weights, not its source or assets.
	if (style == 6 && wind_motion > .001) {
		float clock = wind_test_phase >= 0. ? wind_test_phase : TIME;
		float lift = max(point.y - .385, 0.);
		float stem = clamp(lift * .37, 0., 1.);
		float spring = stem * stem;
		float rolling_front = sin(clock * 1.13 - point.x * .78 + point.z * .45);
		float gust = .23 + .59 * rolling_front + .18 * sin(clock * 2.37 - point.z * 1.02);
		float damp_wind = mix(.028, .123, wetness);
		vec2 bend = vec2(.898, -.44) * gust * spring * damp_wind;
		float flick = sin(clock * (4.1 + wetness * 1.9) + UV.y) * UV.x * (.008 + .013 * wetness);
		// The fern and sedge store a squared distance from their own roots, plus a
		// patch-coherent phase. Their soft stems follow weather without sliding at the soil.
		float frond = UV2.x * mix(.042, .108, wetness);
		float follow = .77 * sin(clock * 1.58 + UV2.y - UV2.x * .75)
			+ .23 * sin(clock * 3.19 - UV2.y * .62 - UV2.x);
		bend += vec2(.86, -.51) * (frond * follow);
		VERTEX.xz += wind_motion * (bend + vec2(flick * .33, -flick * .47));
		VERTEX.y += wind_motion * (flick - abs(gust) * spring * damp_wind * .12);
		point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	}
	norm=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec3 p=point;
	vec3 qn=normalize(norm);
	float h=hash(floor(p.xz*104.)+floor(p.y*237.));
	float patches=sin(p.x*5.3+p.z*3.9)*sin(p.z*5.1-p.y*2.7);
	float detail=.91+.19*h+.08*patches;
	float up=max(qn.y,0.);
	float wet_glint=0.;
	float weather_stain=0.;
	vec3 base=tint.rgb;
	if(style==0 && qn.y>.6){
		vec2 tile=p.xz/vec2(.61,.393);
		tile.x+=.5*mod(floor(tile.y),2.);
		vec2 r=fract(tile);
		float edge=min(min(r.x,1.-r.x),min(r.y,1.-r.y));
		float joint=smoothstep(.005,.034,edge);
		if(detailed){
			// True staggered courses, chips along mortar and rolled stone edges.
			vec2 cell=floor(tile);
			float chip=(hash(floor(p.xz*158.))-.5)*.010;
			joint=smoothstep(.004,.020,edge+chip);
			float bevel=(1.-smoothstep(.016,.052,edge+chip))*joint;
			float grit=hash(floor(p.xz*316.));
			float mica=smoothstep(.918,.98,grit)*(.028+.055*h)*joint;
			float scuffs=pow(max(0.,sin(tile.x*18.7+tile.y*8.4+3.4*h)),8.)*.040;
			detail*=mix(.53,.866+.22*hash(cell)-bevel*.18+mica-scuffs,joint);
			float embankment=1.-smoothstep(.12,.44,min(abs(p.z+3.14),abs(p.z-.32)));
			weather_stain=embankment*(1.-joint*.65)*(.49+.51*patches)*(.36+.64*wetness);
		}else{
			detail*=mix(.38,.83+.31*hash(floor(tile)),joint);
		}
		float pool=smoothstep(.35,.79,patches*.48+sin(p.x*3.-p.z*.4)*.41)*joint;
		vec3 v=normalize(CAMERA_POSITION_WORLD-p);
		float fresnel=pow(1.-clamp(dot(v,qn),0.,1.),3.);
		wet_glint=pool*wetness*(.045+fresnel*.12);
		if(detailed){
			float shallow=smoothstep(.08,.48,patches*.52+sin(p.x*2.3-p.z*1.55)*.48);
			float rain_sheen=(.63+.37*sin(p.z*28.1+p.x*12.7))*smoothstep(.35,.87,pool);
			wet_glint=wetness*shallow*(fresnel*.108+rain_sheen*.024)*joint;
			detail*=1.-.185*pool*wetness;
		}
	}
	if(style==1 && qn.y<.4){
		vec2 run=vec2(p.x+p.z,p.y)/vec2(.252,.095);
		run.x+=.5*mod(floor(run.y),2.);
		vec2 r=fract(run);
		float joint=smoothstep(.012,.045,min(min(r.x,1.-r.x),min(r.y,1.-r.y)));
		detail*=mix(.56,.78+.36*hash(floor(run)),joint);
		if(detailed){
			float seep=pow(max(0.,sin((p.x+p.z)*41.1+sin(p.y*3.6))),5.)*.105;
			float lip=1.-smoothstep(.10,1.14,p.y);
			detail*=1.-seep*(.42+.49*wetness);
			weather_stain=lip*(1.-joint*.60)*(.34+.55*patches)*(.40+.60*wetness);
		}
	}
	if(style==2){
		detail*=.84+.25*sin(p.y*49.+p.z*3.+sin(p.z*5.)*.45);
		if(detailed){
			// Boards are along the X axis; the panel handles vertical woods separately.
			float cross_grain=p.x;
			float along=p.y+p.z;
			if(p.x>11.8){
				cross_grain=abs(qn.z)>.6 ? p.y : p.z;
				along=p.x;
			}
			float ripple=sin(along*5.79+sin(cross_grain*23.)*.63)*.86;
			float strands=sin(cross_grain*84.2+ripple+sin(along*12.2)*.51);
			float pore=hash(floor(vec2(cross_grain*219.,along*68.)));
			detail=(.85+.17*strands+.067*pore+.061*patches)*(.85+.24*h);
			wet_glint=wetness*up*(.018+.013*sin(cross_grain*82.))*max(0.,strands);
		}
	}
	vec3 sky=mix(vec3(.065,.105,.173),vec3(.88,.84,.75),daylight);
	float aimed=.52+.43*max(dot(qn,normalize(vec3(-.32,.85,.41))),0.);
	float lamp=(1.-smoothstep(.45,4.1,distance(p,vec3(10.7,2.18,-1.48))))*(1.-daylight);
	if(style==6){
		base=pow(max(COLOR.rgb,vec3(0.)),vec3(2.04));
		detail=COLOR.a>.60 ? .92 : .80+.20*sin(p.y*28.+p.x*42.);
		aimed=COLOR.a>.60 ? .72+.28*abs(dot(qn,normalize(vec3(-.32,.85,.41)))) : aimed;
	}
	base=mix(base,base*vec3(.71,.85,.53),clamp(weather_stain,0.,.53));
	vec3 col=base*detail*aimed*sky*(1.-wetness*(style==0 ? .31 : .10));
	col+=wet_glint*vec3(.57,.65,.72)*(.15+.73*daylight);
	col+=base*vec3(.49,.31,.13)*lamp;
	if(style==5)col+=tint.rgb*(.30+1.02*(1.-daylight));
	ALBEDO=col;
	ALPHA=.999;
}
