shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D paper_tex : source_color, filter_linear, repeat_disable;
uniform sampler2D painting : source_color, filter_linear, repeat_disable;
uniform sampler2D defeat : source_color, filter_linear, repeat_disable;
uniform bool landed=false;
uniform bool plain=false;
uniform bool misfire=false;
uniform float inset=0.;
uniform float card_scale=1.;
uniform float panel=0.0;
uniform float clock=0.;
uniform float quiet=0.;
uniform vec2 foot=vec2(4.05,7.26);
uniform float span=1.0;
uniform vec3 tincture:source_color;
uniform vec2 wake_offset=vec2(0.);
uniform vec2 strike_at=vec2(4.,2.4);
float speck(vec2 p) {
	vec3 p3=fract(p.xyx*vec3(.1031,.11369,.13787));
	p3+=dot(p3,p3.yzx+19.19);
	return fract((p3.x+p3.y)*p3.z);
}
float blot(vec2 p) {
	vec2 i=floor(p),s=fract(p);
	s=s*s*(3.-2.*s);
	return mix(mix(speck(i),speck(i+vec2(1,0)),s.x),
		mix(speck(i+vec2(0,1)),speck(i+vec2(1,1)),s.x),s.y);
}
void fragment(){
	vec2 p=16.*SCREEN_UV;
	p.y*=9./16.;
	vec2 st=vec2(clamp(p.x/8.55,.001,.999),clamp(p.y/9.,.001,.999));
	vec3 paper=texture(paper_tex,vec2(.578+.414*clamp((p.x-7.08)/8.92,0.,1.),SCREEN_UV.y)).rgb;
	// A dry brush edge between the last scene and the score paper.
	float seam=7.52+.183*cos(p.y*1.866)+.112*sin(p.y*4.58);
	float wash=0.;
	if(p.x>6.52 && p.x<8.55) {
		float fibres=blot(vec2(p.x*3.4,p.y*74.));
		seam+=.468*(fibres-.5)+.68*(blot(vec2(7.*p.x,10.*p.y))-.5);
		wash=(1.-smoothstep(.018,.192,abs(p.x-seam)))*fibres;
	}
	float join=smoothstep(seam-.72,seam+.70,p.x);
	paper*=vec3(1.,.993,.975)-.11*wash;
	if (p.x>=8.55){ ALBEDO=paper; }
	else if(plain) {
		// Leave the scores on the right. The left edge of that paper
		// dissolves past the silhouette instead of cutting off hands.
		vec2 uv=vec2(clamp(p.x/8.,.0,1.),st.y);
		vec3 studio=texture(defeat,vec2(.973,.026)).rgb;
		vec2 ground=(p-vec2(4.,7.94))*vec2(.39,3.);
		float contact=exp(-dot(ground,ground));
		vec3 shot=studio*(1.-.128*contact-.026*uv.y);
		if(landed){
			// Leave space for the single caption under the seated figures.
			vec2 art=(uv-vec2(.5,.035))/card_scale+vec2(.5,.035);
			vec2 margin=min(art,1.-art);
			float fade=smoothstep(0.,.009,min(margin.x,margin.y));
			shot=mix(studio,texture(defeat,art).rgb,card_scale<1.?fade:1.);
		}
		else if(misfire && clock>.42 && clock<.85 && p.y<strike_at.y+.14){
			// Violet ink edge keeps the fork legible on pale paper. In reduced
			// motion mode use one still stroke with no flicker or bright core.
			float spark=smoothstep(.42,.485,clock)*(1.-smoothstep(.53,.84,clock));
			float flick=quiet>.5?10.:floor(clock*21.);
			float dy=strike_at.y-p.y;
			float jitter=.54*(blot(vec2(p.y*3.4,flick))-.5)+.19*(blot(vec2(p.y*11.3,flick))-.5);
			float path=strike_at.x+jitter*smoothstep(.0,.6,dy);
			float bolt=abs(path-p.x);
			float branch=abs(path-p.x+max(.0,p.y-.92)*.58);
			float hit=max(exp(-10.*bolt),.7*exp(-17.*branch)*smoothstep(.25,.9,dy));
			float k=spark*smoothstep(-.14,.04,dy);
			shot=mix(shot,vec3(.155,.065,.42),smoothstep(.04,.66,hit)*k*.88);
			shot+=vec3(.86,.83,1.)*k*smoothstep(.66,.94,hit)*(1.-quiet);
		}
		ALBEDO=mix(shot,paper,smoothstep(7.87,8.48,p.x));
	}
	else {
		// Frame past the ceremonial props painted at the edge of the landscape.
		vec2 field=vec2(inset, .5*inset)+(1.-inset)*st;
		vec3 scene=texture(painting,vec2((panel+field.x)*.5,field.y)).rgb;
		float light=(1.-smoothstep(.04,1.,clock))*(1.-quiet);
		scene*=1.+.19*light;
		vec2 a=p-foot-wake_offset;
		float radius=length(a*vec2(.59/span,3.58));
		float shadow=exp2(-1.31*radius*radius);
		scene*=1.-.48*shadow;
		float phase=radius*25.-clock*1.36;
		float ripple=pow(.5+.5*cos(phase+.61*sin(a.x*5.5)),10.);
		float soft=(1.-smoothstep(.25,1.64,radius))*smoothstep(.31,.64,radius);
		scene+=ripple*soft*tincture*mix(.149,.063,panel);
		float shade=smoothstep(.766,.996,st.y);
		scene=mix(scene,vec3(.012,.024,.039),shade*.72);
		float air=(1.-smoothstep(.18,1.67,abs(a.y+.16)))*(1.-smoothstep(2.,3.95,abs(a.x)));
		scene+=air*vec3(.057,.073,.083)*(.48+.41*sin(p.x*2.4+clock*.73+.62*st.y));
		ALBEDO=mix(scene,paper,join);
	}
}
