shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// Flow is always batchable. Local y points into the wake.
instance uniform vec4 flow; // seconds, motif, weight, emit hot gold instead of blue
instance uniform float salt=0.;

float hash(float n){return fract(sin(n*95.991)*2346.358);}
float fall(float d,float width){return exp2(-abs(d)*width);}
float chip(vec2 d,vec2 unit){return max(.0,1.-length(d/unit));}

void fragment(){
	vec2 p=(UV-.5)*2.;
	float t=flow.x;
	float mode=flow.y;
	float warm=flow.w;
	vec3 core=mix(vec3(.36,.91,1.),vec3(1.,.65,.13),warm);
	vec3 smoke=mix(vec3(.027,.37,.97),vec3(1.,.125,.012),warm);
	vec3 light=vec3(.0);
	if(mode<.5){
		// Jets from the mouth, broken by the moving rim.
		float h=clamp(.81-.5*(p.y+1.),0.,1.);
		float v=p.x+.18*h*sin(15.*h-9.*t+salt);
		float k=1.-smoothstep(.1,.8,h);
		float r=max(.031,k*(.33+.12*sin(22.*h-t*8.)));
		float g=fall(v/r,2.52)+fall((v-.19*sin(13.*h-5.*t))/r,5.);
		light=smoke*(k*fall(v,3.45)+g)+core*pow(g,2.)*.89;
		light*=smoothstep(.0,.122,h)*k;
		for(int i=0;i<13;i++){
			float a=float(i)*.439+salt;
			float u=fract(a+t*(.8+.87*hash(a)));
			float x=(hash(a+71.)-.5)*(.39+1.29*u)+.087*sin(a*143.+9.*u);
			light+=core*chip(p-vec2(x,.52-1.45*u),vec2(.022,.08))*(1.-u)*1.96;
		}
	} else if(mode<1.5){
		// Longitudinal threads, only behind the projectile.
		float h=clamp((p.y+.62)/1.62,0.,1.);
		float k=1.-h;
		float edge=p.x+.086*h*sin(h*14.-t*23.+salt);
		light=smoke*fall(edge,6.1)*1.34+core*fall(edge,15.);
		light+=core*(fall(edge+.28*(1.-h),41.)+fall(edge-.28*(1.-h),41.))*.7;
		light*=k*k*smoothstep(-.81,-.59,p.y);
		for(int i=0;i<9;i++){
			float a=float(i)*3.78+salt;
			float u=fract(t*(2.6+hash(a))+a);
			float x=(hash(a+.034)-.5)*(.68+.95*u);
			light+=chip(p-vec2(x,-.67+u*1.59),vec2(.031,.163))*core*(1.-u)*1.45;
		}
	} else if(mode<2.5){
		// One incomplete revolution around a bank or hammer swing.
		float r=length(p);
		float a=atan(p.y,p.x)+t*7.2+salt;
		float l=max(.0,sin(a*2.));
		light=smoke*fall(r-.52,6.)*.86;
		light+=core*fall(r-.69-.04*cos(a*3.),43.)*l;
		light+=smoke*fall(r-.807,78.)*max(.0,cos(3.*a));
	} else if(mode>3.5){
		// Gold tears and branching filaments, with no hard projectile body.
		float u=clamp((p.y+.49)/1.39,.0,1.);
		float j=1.-u;
		vec2 h=vec2(p.x,(p.y+.46)*2.35);
		float r=length(h);
		light+=smoke*fall(r,5.2)*1.18+core*fall(r,13.)*4.1;
		light+=vec3(1.,.77,.35)*fall(h.y,32.)*fall(h.x,4.);
		float drift=.04*u*sin(t*19.+salt);
		light+=j*j*core*fall(p.x+drift,26.)*smoothstep(-.49,-.41,p.y)*1.64;
		for(int i=0;i<17;i++){
			float a=float(i)*2.194+salt;
			float m=hash(a+.113);
			float w=1.11*fract(t*(1.33+1.3*m)+hash(a));
			float spread=1.43*(hash(a+53.)-.5);
			float x=spread*w*(1.-.22*w)+.033*sin(a*14.+t*5.);
			float len=.057+.187*m;
			vec2 d=vec2(p.x-x,p.y+.45-w*1.27);
			d.x-=d.y*spread*.635;
			float flicker=chip(d,vec2(.014+.027*m,len));
			light+=flicker*(.67*smoke+1.57*core)*max(.0,1.-.88*w)*1.68;
		}
	} else {
		// Falling iron filings. Each individual streak follows a parabola.
		for(int i=0;i<35;i++){
			float seed=1.+float(i)*.367+salt;
			float u=(t-.063*hash(seed))*1.57;
			float v=.37+.62*hash(seed+.15);
			float dir=(hash(seed+.3)-.5)*2.92;
			vec2 speed=vec2(sin(dir),-cos(dir))*v;
			vec2 head=1.35*speed*u+vec2(.0,1.57*u*u);
			vec2 axis=normalize(speed+vec2(.0,2.33*u));
			vec2 delta=p-head;
			float k=chip(vec2(dot(delta,axis),dot(delta,vec2(axis.y,-axis.x))),vec2(.092,.009));
			light+=k*smoothstep(.0,.065,u)*(1.-smoothstep(.16,.87,u))*(smoke+core)*2.7;
		}
		light+=smoke*fall(length(p),5.)*max(.0,1.-t*3.35);
	}
	ALBEDO=light*flow.z;
	ALPHA=(1.-smoothstep(.81,.998,max(abs(p.x),abs(p.y))));
}
