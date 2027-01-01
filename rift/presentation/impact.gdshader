shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
instance uniform vec4 beat; // life, radius, event, angle
instance uniform float restrained;
instance uniform float resonance;
instance uniform vec3 rebound;

float brush(float d,float w,float aa){
	return (1.-smoothstep(w-aa,w+aa,abs(d)))*min(1.,w/aa);
}
float blur(float d,float k){return exp2(-k*d*d);}
vec2 turn(vec2 p,float a){
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p;
}

void fragment(){
	vec2 p=(UV-.5)*2.65;
	float t=beat.x;
	float radius=beat.y;
	float mode=beat.z;
	float phase=beat.w;
	float r=length(p);
	float a=atan(p.y,p.x+.00001);
	float aa=clamp(.68*fwidth(r),.004,.048);
	float fade=1.-smoothstep(.285,.978,t);
	float flash=1.-smoothstep(.0,.294,t);
	vec3 peach=vec3(1.38,.34,.032);
	vec3 amber=vec3(1.42,.877,.268);
	vec3 jade=vec3(.048,1.26,.881);
	vec3 frost=vec3(.83,1.49,1.27);
	vec3 pale=vec3(1.66,1.29,.783);
	vec3 col=vec3(.0);
	float peak=blur(r,184.)+.18*blur(r,21.);
	if(mode<1.5){
		// Narrow sections of the expanding front burn out first. Leave
		// enough of the perimeter to communicate the chain radius.
		float s=a*5.+phase-2.43*t;
		float teeth=sin(s)+.5*sin(9.*a-3.*phase+1.82*t)+.28*sin(19.*a+phase);
		float pulse=.21+.79*smoothstep(-.73,1.05,teeth);
		float d=r-radius*(1.+.022*teeth);
		float glint=.022*pow(.5+.5*sin(6.*a+phase+2.*t),4.);
		float line=brush(d,.006+.012*pulse+glint,aa);
		float heat=blur(d+.022,122.)*.060+blur(d,451.)*.111;
		float ash=brush(d+.105-.071*sin(4.*a+phase-4.*t),.01,aa)*pulse*pulse;
		float on=smoothstep(.03,.27,radius)*fade;
		col+=(peach*heat+amber*(line*pulse*.61+ash*.47))*on;
		col+=peach*blur(r,12.)*.27*(1.-smoothstep(.02,.49,t));
		col+=pale*peak*(.79*flash);
		if(resonance>0.){
			// A second broken edge rolls inside the real blast front.
			float fold=d+.18+.048*sin(3.*a-4.*t+phase);
			float spiral=brush(fold,.013+.009*pulse,aa);
			float leaves=pow(.5+.5*sin(5.*a+phase-6.*t),2.);
			vec3 hot=mix(peach,pale,resonance);
			col+=hot*on*resonance*(.48*spiral*leaves+.42*line+.28*ash);
		}
		if(mode>.5){
			// The contact is a stroke across the victim, independent of
			// the much longer, parallel pressure waves on the blade itself.
			vec2 hit=turn(p,(sin(phase)>.0?1.:-1.)*(.69+.293*cos(phase)));
			float v=hit.y+.092*hit.x*hit.x-.02*t;
			float g=abs(hit.x);
			float head=1.-smoothstep(.19,.87,g-.29*t);
			float gate=smoothstep(.0,.16,.085+t-g*.095)*(1.-smoothstep(.13,.64,t));
			float taper=1.-smoothstep(.02,.93,g);
			float slash=brush(v,.005+.022*head*taper,aa)*head;
			float wisp=brush(v-.043-.072*hit.x,.006,aa)*taper*(1.-t);
			col+=gate*(frost*(1.13*slash+.39*wisp)+jade*blur(v,435.)*head*.33);
		}
	} else if(mode<3.5) {
		// The returning flame punches through a fan of torn-off hot flakes.
		// A pursuit splits into the wielder's crossed strokes instead.
		bool pursuit=mode>2.5;
		vec3 hue=1.18*rebound;
		float heat=blur(p.x,5.)*blur(p.y,13.);
		float peel=.0, flecks=.0;
		for(int i=0;i<9;i++) {
			float j=float(i);
			float n=fract(sin(67.23*j+phase)*291.37);
			float rot=j*(TAU/9.)+phase+.738*n-.217*t;
			vec2 jet=turn(p,rot);
			float head=radius*(.46+.66*n);
			float d=jet.x/max(head,.016);
			float trail=smoothstep(.11+.71*t,.83+.48*t,d);
			float span=trail*(1.-smoothstep(.82,1.12,d));
			float lift=jet.y+.212*jet.x*jet.x*sin(phase+j*5.)+.061*sin(d*5.+j)*radius;
			float width=.014+.073*(1.-t)*(.28+n);
			peel+=span*brush(lift,width*(1.-.74*trail),aa);
			flecks+=span*brush(lift+.63*width,.011+.009*n,aa);
		}
		float rise=smoothstep(.0,.096,t);
		col+=hue*heat*(.27+.293*flash)*fade;
		col+=rise*fade*(hue*peel+pale*(.56*flecks+.19*peel));
		col+=peak*flash*pale*.591;
		if(pursuit){
			float crack=min(abs(p.x+p.y*.54),abs(p.x-p.y*.54));
			col+=mix(hue,frost,.3)*brush(crack,.014,aa)*blur(r,3.61)*fade*smoothstep(.04,.21,r);
		}
	} else if(mode<4.5){
		// Fly apart under the caster, fading at the heels.
		float stretch=abs(p.x);
		float k=p.y+.48*stretch*stretch-.274*radius;
		float arc=blur(k,312.)+brush(k,.012,aa);
		col+=jade*.56*arc*(1.-smoothstep(.41,1.05,stretch))*fade*smoothstep(.0,.34,stretch);
		col+=frost*peak*.48*flash;
	} else if(mode<5.5) {
		float s=sin(7.*a+phase)+.46*cos(9.*a-phase);
		float d=r-radius*(.813+.067*s);
		col+=peach*blur(d,56.)*fade*.51+amber*brush(d,.03,aa)*fade;
		col+=pale*peak*flash*1.8;
	} else if(mode>6.5) {
		// The hammer's circular shock follows the gameplay reach.
		float ridge=blur(r-radius,185.);
		float thin=blur(abs(r-.78*radius),94.)*.28;
		float gap=.42+.58*smoothstep(-.41,.11,sin(7.*a+phase+1.15*t));
		float chips=brush(fract(3.02*a+phase)-.48,.02,aa)*blur(r-.93*radius,14.);
		col=(rebound*(1.26*ridge+thin+chips)+pale*.34*ridge)*fade*gap;
		col+=rebound*flash*(blur(r,8.)+peak);
	} else {
		// Small chips fan out sideways on an ordinary shot, leaving the
		// return count and the approach to the player's core unobstructed.
		float chip=.0;
		for(int j=0;j<6;j++){
			float i=float(j);
			float n=fract(phase*.317+.392*i);
			float tilt=.63-.396*mod(i,3.)+.194*n;
			vec2 blade=turn(vec2(p.x*(j<3?1.:-1.),p.y),tilt);
			float along=blade.x-(.27+radius*(.43+.35*n));
			float offset=blade.y+.13*blade.x*blade.x;
			vec2 size=vec2(.134*(1.-t)+.021,.025*(1.-t)+.008);
			chip+=1.-smoothstep(.06,1.,length(vec2(along,offset)/size));
		}
		col+=(1.48*rebound+pale*.25)*chip*fade;
		col+=.107*rebound*blur(p.y,83.)*blur(p.x,3.1)*flash;
	}
	float flight=smoothstep(.01,.44,t)*(1.-smoothstep(.39,.884,t));
	float rays=fract(a*2.22817+phase+.043*sin(7.*a));
	float span=.34+.64*radius+.137*sin(5.*a+phase);
	float grit=brush(rays-.45,.018,aa)*blur(r-span,138.)*flight;
	col+=amber*grit*(1.-restrained)*.442;
	ALBEDO=col;
	ALPHA=(1.-smoothstep(1.12,1.315,r))*(1.-.51*restrained);
}
