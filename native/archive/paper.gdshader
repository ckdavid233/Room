shader_type canvas_item;
render_mode unshaded;

// A photographic-paper response curve. More enlarger time darkens the print.
// The identical material is used for the easel, test strips and saved print.
uniform vec3 reference_values = vec3(10., 2.5, 50.);
uniform float seconds : hint_range(3.,28.) = 10.;
uniform float grade : hint_range(1.,5.) = 2.5;
uniform float focus : hint_range(0.,100.) = 50.;
uniform float bath : hint_range(0.,1.5) = 1.;
uniform int display_mode = 0; // 0 print, 1 negative on easel, 2 comparison strip
uniform bool loupe = false;
uniform vec2 subject = vec2(.5);
uniform float source_aspect=1.5;
uniform int stroke_count=0;
uniform vec4 strokes[12];
uniform vec2 brush_center=vec2(-3.);
uniform float brush_radius=.12;

uniform sampler2D negative_image : source_color, filter_linear_mipmap, repeat_disable;

float image_sample(vec2 p) {
	p=.5+(p-.5)*vec2(min(1.,1.5/source_aspect),min(1.,source_aspect/1.5));
	return dot(texture(negative_image,clamp(p,vec2(.001),vec2(.999))).rgb, vec3(.2126,.7152,.0722));
}

void fragment(){
	vec2 p=UV;
	float ratio=seconds/reference_values.x;
	if (display_mode==2) {
		float band=min(4.,floor(p.x*5.));
		ratio*=exp2((band-2.)*.5);
		p=clamp(subject+(vec2(fract(p.x*5.),p.y)-.5)*vec2(.31,.46),vec2(.001),vec2(.999));
	} else if (loupe) {
		p=subject+(p-.5)*.28;
	}
	float err=focus-reference_values.z;
	vec2 blur=TEXTURE_PIXEL_SIZE*min(13.,abs(err)*.17);
	float v=image_sample(p)*.20;
	for (int i=0;i<8;i++){
		float a=float(i)*.7853982;
		v+=image_sample(p+vec2(cos(a),sin(a))*blur)*.10;
	}
	if (display_mode==1) {
		float density=1.-v;
		float split=clamp(err*.00082,-.050,.050);
		if (loupe) {
			float shifted=image_sample(p+vec2(UV.y<.5?split:-split,0.));
			density=.36*density+.64*(1.-shifted);
		}
		COLOR=vec4(vec3(.086,.064,.048)+vec3(.86,.79,.64)*density,1.);
	} else {
		float ev=0.;
		for(int i=0;i<12;i++){
			if(i>=stroke_count) break;
			vec4 dab=strokes[i];
			float distance_to_dab=length((p-dab.xy)*vec2(1.5,1.))/max(.035,dab.z);
			ev+=dab.w*exp(-2.4*distance_to_dab*distance_to_dab);
		}
		ratio*=exp2(clamp(ev,-3.,3.));
		float c=exp2((grade-reference_values.y)*.30);
		float odds=pow((1.-v+.004)/(v+.004),c);
		float developed=clamp(bath,0.,1.5);
		float value=1./(1.+odds*ratio*exp2((developed-1.)*.58));
		value=mix(1.,value,smoothstep(.03,.92,developed));
		vec3 paper=mix(vec3(.057,.053,.049),vec3(.946,.927,.88),value);
		if(display_mode==3){
			float ring=length((p-brush_center)*vec2(1.5,1.));
			float width=max(fwidth(ring)*1.6,.0012);
			float edge=1.-smoothstep(width,width*2.,abs(ring-brush_radius));
			paper=mix(paper,vec3(.55,.27,.11),edge*.87);
		}
		COLOR=vec4(paper,1.);
	}
}
