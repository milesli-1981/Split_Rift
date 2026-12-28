shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

// The blade and the wind are independent. X is in units of the cutting
// half-width. The contact segment runs from y=0 (point) to y=1 (pommel).
instance uniform vec4 current; // age, phase offset, force, tilted bank
instance uniform vec4 range_;  // length, half-width, wake length, kind
instance uniform float quiet;

float ink(float d,float width,float aa) {
	return (1.-smoothstep(max(.0,width-aa),width+aa,abs(d)))*min(1.,width/aa);
}
float soft(float d,float k) {
	return exp2(-k*d*d);
}

void fragment() {
	float t=current.x;
	float seed=current.y;
	float energy=current.z;
	float roll=current.w;
	float blade=range_.x;
	float radius=range_.y;
	float tail=range_.z;
	bool pursuit=range_.w>1.5;
	bool shot=range_.w<.5;
	float x=(UV.x-.5)*3.32;
	float y=UV.y*(blade+tail+radius)-radius;
	float f=y/blade;
	float u=clamp(y/(blade+tail),.0,1.);
	float aa=clamp(.62*fwidth(x),.002,.127);
	float wing=sign(x);
	float l=abs(x);
	float phase=seed+wing*1.76;
	float z=seed+t*16.;
	float k=clamp((f-.5)*1.43,.0,1.);
	float gain=.44+.56*energy;
	vec3 jade=pursuit?vec3(.012,1.29,1.12):vec3(.019,1.13,.862);
	vec3 white=pursuit?vec3(1.04,1.83,1.72):vec3(.764,1.56,1.51);
	vec3 amber=vec3(1.68,.938,.351);
	vec3 col=vec3(.0);

	// Small white-hot reflections on the tip. The falloff is radial, not
	// a repeating stamp, and stays locked to the changing blade length.
	float h=y/radius;
	float flare=soft(x,13.7)*soft(h,12.2);
	float star=ink(h+(.17+.43*roll)*x,.011,aa)*soft(x,11.)+ink(x-(.116+.28*roll)*h,.009,aa)*soft(h,7.86);
	float flash=.10+.92*pow(.5+.5*sin(16.4*t+seed*10.7),4.)+.16*(1.-k);
	// A pearl flash on the actual release, distinct from a friendly shot.
	if(pursuit)flash+=1.24*soft(t-.405,278.);
	col+=jade*flare*(shot?.411:.201)+white*(star*flash+flare*(pursuit?.31:.105));
	float air=soft(x,5.41)*smoothstep(-.13,.27,f)*(1.-smoothstep(.32,1.18,f));
	col+=jade*air*(shot?.424:.096);
	float point=clamp(y/max(.23,blade),.0,1.);
	float leading=sin(PI*pow(point,.64));
	// On each side a separate pressure wave rolls off the steel. The outer
	// scratch fractures into short, warm accents as it passes the guard.
	float wind=sin(5.73*u-12.3*t+phase)*.093+sin(10.*u-17.4*t+phase)*.042;
	float swept=pow(u,.716)*(1.084+.22*sin(phase*1.92-z*.2));
	float fork=swept+wind*smoothstep(.0,.41,u)+roll*.19*wing*u;
	float crest=sin(PI*sqrt(u))*(.76+.22*sin(9.7*u+phase-9.12*t));
	float ray=l-fork-.06*leading;
	float follower=l-fork*.64-.171*leading-.11*sin(9.75*u+phase-.59*z)*u;
	float soon=smoothstep(.003,.11,u)*(1.-smoothstep(.31+.083*wing,.89,u));
	float silk=1.-smoothstep(.036,.79,u);
	float thread=ink(ray,.003+.018*crest,aa)*crest;
	float rush=soft(ray,151.)*.19+soft(ray,29.)*.049;
	float pulse=pow(max(.0,sin(15.74*u-17.46*t+phase)),2.);
	float echo=ink(follower,.004+.019*crest,aa)*soon;
	float second=ink(l-fork*1.24-.065*leading,.008+.009*pulse,aa)*soon*pulse;
	// Wind peels off in unequal strands, with small gaps opening on the lee side.
	float gust=.57+.43*smoothstep(-.74,.72,sin(15.3*u+phase-.58*z));
	col+=(jade*(rush*crest+echo*.39)*gust+white*(.86*thread+.19*echo)*silk*gust+amber*second*.68)
		*gain*(shot?.31:1.)*(1.-.43*quiet);

	// A single twisting wake flows out from the knot and thins to a hairline.
	float s=clamp((y-blade*.665)/(.335*blade+tail),.0,1.);
	float plume=sin(PI*pow(s,.66))*(1.-s);
	float seam=.189*wing*sin(s*4.-z*.5)*s;
	float line=x-s*(.223*sin(6.1*s-z*.72)+.152*sin(5.2*s+seed)+.64*roll+.084*cos(11.*s-z));
	float core=ink(line,.01+.052*plume,aa);
	float haze=soft(line,6.49)+.83*soft(line,27.);
	float edge=ink(abs(line)-.24*sin(PI*s)-seam,.016,aa);
	col+=(jade*(haze*(shot?.538:.315)+edge*.48)+white*core*(shot?1.23:.733))*plume;
	if (quiet<.5 && !shot) {
		for (int j=0;j<9;j++) {
			float i=float(j);
			float r=fract(.8137*i);
			float p=fract(t*(1.75+.76*r)+seed*.653+i*.38194);
			float az=(.164+.79*sqrt(p))*(.36+.723*r)*(mod(i,2.)*2.-1.);
			float dx=x-az-.116*p*sin(12.*p+5.*i);
			float dy=(u-p*.91-.015)*(blade+tail)/radius;
			float glint=ink(dx-.076*dy,.009+.033*r,aa)*soft(dy,48.+121.*r);
			col+=mix(white,amber,step(.67,r))*glint*sin(PI*p);
		}
	}
	float edge_fade=(1.-smoothstep(1.32,1.65,l))*(1.-smoothstep(.83,1.,u))*smoothstep(-.994,-.33,h);
	ALBEDO=col;
	ALPHA=edge_fade*gain*(1.-quiet*.34);
}
