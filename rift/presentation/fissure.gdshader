shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
instance uniform vec4 incision=vec4(0.);
float hash(vec2 p){
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float n(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
float fb(vec2 p){return n(p)*.51+n(p*2.11+1.7)*.263+n(p*4.28+3.)*.151+n(p*8.57)*.076;}
float serration(float u,float h){
	return mix(hash(vec2(floor(u),h)),hash(vec2(floor(u)+1.,h)),fract(u))-.5;
}
float tear(float u,float h){
	return .113*serration(7.*u,h)+.064*serration(19.*u,h-4.)+.036*serration(44.*u,h+3.2)+.015*serration(94.*u,h);
}
float stripe(float d,float w){float aa=.002+.55*min(.041,fwidth(d));return 1.-smoothstep(w-aa,w+aa,abs(d));}

void fragment(){
	float t=incision.x;
	float seed=incision.y;
	float low=incision.w;
	vec2 p=(UV-.5)*vec2(2.,1.34);
	p.x*=incision.z;
	float sweep=smoothstep(-.809,-.28,t);
	float draw=smoothstep(-.631,-.127,t);
	float ignite=smoothstep(-.176,.056,t);
	float release=smoothstep(.313,.414,t);
	float close=smoothstep(.473,.891,t);
	float aperture=(.072*draw+.794*ignite+.23*release)*(1.-close);
	float glow=(.83-.46*low);
	float flash=smoothstep(.306,.407,t)*(1.-smoothstep(.407,.588,t));
	float blink=exp2(-abs(t+.41)*25.)+.88*exp2(-abs(t-.041)*18.);
	float wisp=abs(p.x);
	float len=(.07+.754*sweep)*(1.-.771*close);
	float x=clamp(wisp/len,.0,1.);
	float band=max(.0,1.-x*x);
	float thickness=.009+.239*aperture*(1.-x)*(.84+.29*sin(p.x*8.+.5));
	float center=.65*tear(p.x,seed)+.018*sin(p.x*7.26);
	float sign_=sign(p.y-center);
	float rough=tear(p.x,seed+sign_*4.2)*(aperture+.37);
	float veil=fb(vec2(p.x*4.54+seed,p.y*7.39-t*1.79));
	float vapor=fb(vec2(p.x*6.3+seed+veil-t*1.22,p.y*9.64+.36*sign_+veil));
	float inside=abs(p.y-center)-(thickness+rough*band)*sqrt(band);
	float gate=(1.-smoothstep(len-.04,len+.069,wisp))*smoothstep(-.83,-.67,t)*(1.-smoothstep(.693,.93,t));
	float halo=abs(inside)+.14*(.43-vapor)*aperture;
	float edge=exp2(-max(.0,halo)*21.);
	float wash=exp2(-6.*max(.0,halo))*(.37+.97*vapor);
	float open=1.-smoothstep(-.023,.021,inside);
	float crack=stripe(inside,.0033+.0057*vapor);
	float fracture=stripe(inside-.037-.17*rough,.0026)*(.18+vapor);
	float branches=.0;
	// Hairline splinters grow outwards from the tear and fray at the tips.
	for(int j=0;j<10;j++){
		float f=float(j);
		float d=mod(f,2.)<.5?-1.:1.;
		float h=hash(vec2(seed,f));
		float root=-.53+.235*floor(.5*f)+.101*h;
		float s=(d*p.y-.085*aperture)/(.127+.366*h);
		float y=clamp(s,.0,1.);
		float dx=p.x-root-(.32*sign(root)+h*.12)*y-.852*tear(y*.63,seed+f*7.);
		float a=smoothstep(-.16,.19,s)*(1.-smoothstep(.42,1.,s))*(1.-open);
		branches+=a*(stripe(dx,.005-.003*y)+.31*exp2(-abs(dx)*43.));
	}
	float plume=smoothstep(.36,.81,vapor)*exp2(-5.*max(.0,halo))*aperture;
	float az=atan(p.y,p.x+.0001);
	float r=length(p*vec2(.67,1.21));
	float wake=pow(max(.0,n(vec2(az*18.,r*.97-t+seed))-.24),3.);
	float dust=pow(hash(floor(vec2(p.x*88.,p.y*101.-t*5.))),96.);
	vec3 dark=vec3(.001,.007,.017)+vec3(.006,.052,.079)*veil;
	vec3 depth=vec3(.0,.0002,.003)+vec3(.009,.125,.158)*(vapor*vapor*edge+.086*wake);
	depth+=vec3(.35,1.01,.926)*dust*aperture;
	vec3 col=mix(dark,depth,open);
	vec3 jade=vec3(.027,1.14,.894);
	vec3 ink=vec3(.009,.239,.377);
	vec3 moon=vec3(1.17,1.93,1.76);
	vec3 cold=mix(ink,jade,smoothstep(.27,.73,veil));
	float streak=crack*1.06+fracture*.33;
	col+=glow*(moon*streak*(.39+.59*blink+.73*flash+.24*vapor)+cold*(.47*edge+branches*.894+plume*.49));
	col+=glow*ink*(.056*wash+.39*edge*vapor)*(1.-.81*open);
	col+=glow*vec3(.615,1.25,1.091)*flash*(exp2(-r*14.)*(1.3+wake*7.)+.46*exp2(-abs(p.y)*92.));
	float alpha=max(max(open,branches),max(streak,.56*wash+edge*.8));
	ALBEDO=col;
	ALPHA=gate*clamp(alpha,.0,1.)*(1.-smoothstep(.423,.665,abs(p.y)));
}
