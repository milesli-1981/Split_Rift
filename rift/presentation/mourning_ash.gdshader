shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
instance uniform vec4 draft=vec4(.0);
varying vec4 scrap;

void vertex(){
	// Thin, singed scraps rise against gravity. Each starts behind a
	// different paper streamer. A full cycle lands outside its own fade.
	float i=float(INSTANCE_ID);
	float side=mod(i,2.)*2.-1.;
	float k=fract((i+1.)*.618034);
	float t=draft.x*(.481+k*.322)+.42*i;
	float u=fract(t);
	float phase=i*7.85+u*5.49;
	float x=side*(.66+k*.38+.169*sin(phase))+.45*u*draft.y;
	float y=-.871+u*(1.74+.66*k)+.088*sin(phase);
	float twist=sin(phase*1.67);
	float tilt=u*9.63+i*4.61;
	float a=cos(tilt);float b=sin(tilt);
	vec3 p=VERTEX*(.034+.036*k+.012*draft.z);
	p.z+=p.x*twist;
	p.x*=.67*cos(phase*1.67);
	p.xy=mat2(vec2(a,-b),vec2(b,a))*p.xy;
	VERTEX=p+vec3(x,y,-.15);
	float opacity=smoothstep(.0,.204,u)*(1.-smoothstep(.64,.958,u))*draft.w;
	scrap=vec4(u,k,opacity,twist);
}

void fragment(){
	vec2 p=abs(UV-.5);
	float punched=smoothstep(.047,.182,max(p.x,p.y));
	float charred=smoothstep(.21,.51,p.y+.076*scrap.w);
	vec3 paper=mix(vec3(.685,.583,.387),vec3(.677,.055,.016),step(.71,scrap.y));
	ALBEDO=mix(paper,vec3(.018,.009,.01),charred)+vec3(.57,.073,.0)*step(.36,p.y)*(1.-scrap.x);
	ALPHA=punched*scrap.z;
}
