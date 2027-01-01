shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
// Time is from the simulation, including the two banks and slow replays.
uniform sampler2D gongche : filter_linear, repeat_disable;
float ink_mask(vec2 point,float tone){
	vec2 uv=clamp(point+.5,vec2(.005),vec2(.995));
	return texture(gongche,vec2((tone+uv.x)*.2,uv.y)).a;
}
instance uniform vec4 pluck=vec4(0.);
instance uniform vec4 state=vec4(0.);
instance uniform vec4 shape=vec4(0.);
float hair(float dist,float width){
	float aa=max(.001,.65*fwidth(dist));
	return 1.-smoothstep(width-aa,width+aa,abs(dist));
}
float haze(float dist,float rate){return exp2(-abs(dist)*rate);}
void fragment(){
	vec2 p=UV*2.-1.;
	float t=pluck.x;
	float age=pluck.z;
	float mode=pluck.w;
	float low=state.x;
	float k=1.-.52*low;
	float a=0.;
	vec3 pearl=vec3(1.74,1.40,.86);
	vec3 col=vec3(0.);
	if(mode>4.5 && mode<5.5){
		float degree=pluck.y;
		float pitch=degree*.25;
		float open=smoothstep(.0,.145,age);
		float alive=1.-smoothstep(.016,.154,age);
		float size=.79+.21*smoothstep(.0,.047,t);
		vec2 at=p*vec2(age<0.?58.:164.,58.);
		vec2 point=at;
		point.y-=open*(.0011*at.x*at.x+10.);
		point.x+=open*(5.*sin(point.y*.64+degree)+point.y*.84);
		point/=size*vec2(49.+217.*open,62.-40.*open);
		point.x+=.009*sin(23.*point.y+degree)+.035*point.y;
		float brush=ink_mask(point,degree);
		vec2 d=vec2(.032,.024);
		float coat=ink_mask(point+d,degree)+ink_mask(point-d,degree)+ink_mask(point+vec2(d.x,-d.y),degree)+ink_mask(point+vec2(-d.x,d.y),degree);
		float grain=fract(sin(dot(floor(point*56.),vec2(13.71,47.53)))*413.3);
		float pool=length(point*vec2(1.16,.89))+.04*sin(point.y*27.+degree)+.068*grain;
		float wash=1.-smoothstep(.26,.6,pool);
		float u=clamp((at.y-10.)/46.,0.,1.);
		float wind=sin(degree*4.+u*4.-t*8.);
		float v=at.x-13.*wind*u;
		float tail=hair(v,8.*(1.-u))*sin(3.14*u)*(1.-open);
		float glint=exp2(-12.*abs(point.y+.34*point.x+.55-fract(t*1.76)));
		vec3 gold=mix(vec3(1.23,.84,.35),vec3(.33,.86,.60),smoothstep(-.14,.37,point.y+.18*point.x+.1*pitch));
		vec3 lacquer=vec3(.004,.032,.029);
		col=mix(lacquer,gold*(.78+.27*grain)+vec3(.61,.56,.38)*glint,brush);
		a=alive*min(1.,wash*.82+coat*.58+brush+tail*(.4+.45*grain));
	}else if(mode>5.5){
		// A silk string snaps into a travelling crescent. The subordinate
		// harmonic bends behind it and disappears well before the next note.
		float degree=pluck.y*.25;
		float released=step(5.5,mode);
		float u=mix(1.,1.-smoothstep(.003,.132,t),released);
		float span=mix(.837-.207*degree,.544+2.59*t,released);
		float x=p.x/span;
		float edge=abs(x);
		float taper=1.-smoothstep(.65,1.,edge);
		float ring=sin(t*(41.+19.*degree)+2.1*x);
		float lift=(.079+.071*released)*ring*(.85-.21*low)*(1.-min(1.,x*x));
		float y=p.y-.083*x-lift-mix(.27*x*x,-.17*x*x+.26*t,released);
		float filament=hair(y,.021+.023*taper)*taper;
		float echo=hair(y-.31-.127*x-.041*ring,.022)*taper*(.69+.27*x);
		float answer=hair(y-.467-.069*x+.051*ring,.018)*taper*(.48-.34*x);
		float tail=haze(y-.336,4.6)*taper;
		float body=haze(y,13.)*taper;
		float grain=exp2(-7.2*length(vec2(x*.77,y*1.25)));
		float pearl_tip=exp2(-11.7*length(vec2(x*.99,y*.74)));
		float after=1.-smoothstep(.021,.34,t);
		vec3 dye=mix(vec3(.643,.226,.926),vec3(.056,.733,.92),degree);
		col=dye*(.31*body+.72*filament+.82*echo+answer+.31*tail+.51*grain)+pearl*(.52*filament+.59*pearl_tip+.19*echo);
		a=u*(filament+.35*body+.61*grain+echo*(.91+.09*after)+answer+.39*tail+pearl_tip);
	}else if(mode<1.5){
		float span=max(.01,pluck.y)/1.05;
		float x=p.x/span;
		float edge=abs(x);
		float f=max(.0,age);
		float play=step(0.,age);
		float hit=play*exp2(-f*9.);
		float last=state.y;
		float lit=max(state.z,last);
		vec3 dye=mix(vec3(1.026,.475,.138),vec3(.106,.759,.84),mode);
		dye=mix(dye,vec3(1.121,.81,.398),last*.84);
		float flex=max(0.,1.-x*x);
		float dist=abs(x-shape.y);
		float swing=.345*sin(54.*f+.93-dist*2.23)+.081*sin(98.*f+8.*x);
		float bend=(.009*sin(7.*x+4.*t)+.078*state.w+hit*swing*k)*flex;
		float v=p.y-bend;
		float body=1.-smoothstep(.983,1.004,edge);
		float wire=(hair(v,.013+.006*lit)+.24*hit*hair(v+.17*hit*flex,.016))*body;
		float glint=haze(dist-6.8*f,8.)*haze(v,10.)*play*body;
		// The pearl appears at the exact crossing, including at a tip.
		float pearl_light=hit*exp2(-11.*length(vec2((x-shape.y)*2.3,v)));
		glint+=pearl_light*2.2;
		float fret=haze(x,43.)*haze(v,12.)*body;
		// Three small silk knots, one for each remaining vibration.
		float knots=0.;
		for(int i=0; i<3; i++){
			float d=length(vec2((x+.865-.066*float(i))*2.48,v));
			knots+=step(float(i)+.5,shape.z)*(1.-smoothstep(.025,.064,d));
		}
		fret+=knots*(.56+.41*shape.w);
		vec2 knot=vec2((abs(p.x)-span)*2.60,p.y);
		float jewel=abs(knot.x)*1.49+abs(knot.y)*.88;
		float end=haze(jewel,13.)+hair(jewel-.088,.011)*(.55+.38*lit);
		// Only a committed pluck ripples through the actual hit band.
		float reach=shape.x;
		float field=body*(1.-smoothstep(reach-.062,reach,abs(p.y)));
		float ripple=abs(p.y)-reach*min(1.,4.9*f)+.033*sin(17.*x+17.*t);
		float wash=hit*field*(.195+.32*haze(ripple,11.)+.088*last);
		float foam=field*hair(ripple,.019)*hit;
		float wave=haze(v,19.)*body*(.41+.48*lit+.45*hit);
		col=dye*(.73*wire+wash+.58*wave+end+.65*glint)+pearl*(.38*wire+.58*end+.37*fret+.69*glint+.75*foam+.23*lit*wire);
		a=(wire+end+.94*fret+wave+wash+glint+foam)*(.88-.42*state.w+.12*lit)*smoothstep(.0,.23,pluck.y);
		a*=mix(.44,1.,max(max(shape.w,step(age,-.001)),min(1.,hit*3.)));
	}else if(mode<2.5){
		float x=p.x*pluck.y;
		float f=smoothstep(.0,.39,t);
		float h=max(.0,age);
		float mask=smoothstep(-.94,-.84,x)*(1.-smoothstep(.81,.95,x));
		float v=p.y-.32353*sin((x+.904523)*5.4308)-sin(35.*h)*(.47-.42*abs(x));
		float snap=1.-smoothstep(.0,.31,h);
		float segment=1.-smoothstep(-.92+2.1*min(1.,t*4.),-.89+2.1*min(1.,t*4.),x);
		float dash=.58+.42*smoothstep(.38,.54,fract((x+.9)*12.));
		float s=hair(v,.013+.010*f)*dash;
		float spark=haze(x+.9-1.8*f,19.)*haze(v,5.);
		float glow=haze(v,11.)*(.20+.35*f)+spark;
		a=(s+glow)*segment*mask*snap;
		col=mix(vec3(.78,.075,.14),pearl,f*.33)*(.62*s+glow)+pearl*(spark+.42*s);
	}else if(mode<3.5){
		// Local coordinates in playfield pixels. Only the pearl/red lip
		// can hurt. The blue wash and drifting bamboo leaves have no mass.
		vec2 v=p*state.w;
		vec2 arena=state.yz+v;
		if(arena.x<2. || arena.x>798. || arena.y<78. || arena.y>898.)discard;
		vec2 dir=vec2(cos(age),sin(age));
		vec2 side=vec2(-dir.y,dir.x);
		float d=dot(v,dir);
		float x=dot(v,side);
		float edge=0.;
		float white=0.;
		float mist=0.;
		float ink=0.;
		float sparks=0.;
		vec3 color=vec3(.14,.83,1.26);
		if(abs(pluck.y)<.5){
			float radius=state.w-42.;
			float gap=shape.x;
			float rad=length(v);
			float angle=atan(x,d+.0001);
			float z=abs(angle);
			float weight=smoothstep(gap-.005,gap+.066,z);
			float ends=length(vec2(d,abs(x))-radius*vec2(cos(gap),sin(gap)));
			float mouth=haze(ends, .125);
			float wave=sin(9.*angle-6.*t)+.48*sin(29.*angle+8.6*t);
			float lip=rad-radius+1.25*wave;
			float pool=smoothstep(.12,.93,rad/radius);
			float arclight=.5+.5*sin(4.*angle+5.6*t+.63*wave);
			color=mix(vec3(.09,.75,1.26),vec3(1.31,.52,.105),smoothstep(-.6,.6,sin(angle+1.39*t)));
			white=weight*(hair(lip,1.66)+.53*hair(lip-3.75,.7))+.85*mouth;
			edge=weight*(haze(lip,.17)+.21*hair(lip-5.,.88))+.81*mouth;
			mist=weight*pool*(haze(lip+11.,.046)*(.42+.26*arclight)+haze(lip+23.+wave*5.,.14)*.31);
			float run=lip+12.+wave*4.*arclight;
			ink=weight*pool*(.61*hair(run,.96)+.33*hair(run+9.,.68)+.27*hair(lip+37.+6.*wave,.78))*arclight;
			sparks=.84*mouth+.78*weight*hair(lip-6.-4.*wave,1.)*smoothstep(.8,1.,sin(34.*angle+7.*t));
		}else if(pluck.y>.5){
			float u=x/shape.x;
			float cap=1.-smoothstep(.88,1.095,abs(u));
			float f=d+13.*u*u-3.6;
			float veil=1.-smoothstep(.22,1.03,abs(u));
			float wake=max(.0,-d);
			white=cap*(.87*hair(f,2.2)+.64*hair(f+4.,.86))+.39*haze(length(vec2(f,x*.21)),.15);
			edge=cap*(haze(f,.138)+.38*hair(f-3.8,.89));
			float bend=f+(1.-u*u)*(13.+9.*sin(u*1.48+t*8.));
			mist=cap*(.64*haze(f+7.,.069)+.46*haze(bend+9.,.06));
			ink=cap*(.57*hair(bend+7.,1.13)+.36*hair(bend+14.,.64))+.21*veil*haze(f+27.,.074);
			for(int j=-2;j<=2;j++){
				float i=float(j);
				float strand=x-(23.+.18*wake)*i+5.*sin(.06*wake+i-13.*t);
				float z=1.-smoothstep(.0,115.-abs(i)*19.,wake);
				float dust=fract(t*3.1+i*.43);
				ink+=.25*haze(strand,.13)*z*smoothstep(.0,12.,-d);
				sparks+=haze(length(vec2(strand,(wake-dust*84.)*.61)),.59)*z*step(.01,-d);
			}
			sparks+=.79*haze(length(vec2(abs(x)-shape.x,f)),.175)*cap;
		}else{
			// Horizontal breath and its actual S-shaped wake.
			color=vec3(1.31,.68,.17);
			float u=v.y/shape.x;
			float cap=1.-smoothstep(.84,1.12,abs(u));
			float f=d+9.*u*u-1.7;
			float q=v.y-39.*shape.z*(sin((arena.x-17.)*.00820259)-sin((state.y-17.)*.00820259));
			float wake=max(.0,-d);
			float tail=smoothstep(.0,12.,-d)*(1.-smoothstep(74.,169.,wake))*step(wake,664.*t+2.);
			white=cap*hair(f,2.)+.81*haze(length(vec2(d,v.y*.77)),.143);
			edge=cap*(haze(f,.128)+.3*hair(f-4.,.71));
			mist=.66*tail*haze(q,.046)+.41*cap*haze(f+7.,.077);
			for(int j=-1;j<=1;j++){
				float i=float(j);
				float w=q+(.091*wake+8.)*sin(1.6*i+.059*wake-13.*t)-i*7.;
				ink+=tail*(.78*hair(w,1.15)+.32*haze(w,.148));
			}
			for(int j=0;j<5;j++){
				float i=float(j);
				float u0=fract(1.86*t+i*.22);
				vec2 leaf=vec2(wake-148.*u0,q+sin(4.*u0+i*7.)*(17.+23.*u0));
				float len=leaf.x*.085;
				float width=leaf.y+leaf.x*.54*cos(i*7.+u0*6.)+2.*len*len;
				float blade=1.-smoothstep(.84,1.,abs(len));
				sparks+=blade*tail*hair(width,2.3*max(.0,1.-len*len));
			}
		}
		float ring=1.-abs(pluck.y);
		float power=.41+.31*ring;
		col=vec3(1.32,.074,.033)*power*edge+pearl*(.69*white+.35*sparks)+color*(.63*ink+power*.69*mist+.34*sparks);
		col=min(col,vec3(1.52,1.13,.88)+ring*.18);
		a=(.73*edge+.83*white+.81*ink+.64*mist+sparks)*(1.-.59*smoothstep(shape.y-.084,shape.y,t));
	}else{
		// Seven strings rise behind the crane. They break together on the
		// exact purge step, then each dissipates in its own wake.
		float stroke=0.;
		float foam=0.;
		float h=max(.0,t);
		for(int i=0;i<7;i++){
			float u=float(i)/6.;
			float draw=smoothstep(-.58+u*.27,-.21+.19*u,t);
			float x=p.x;
			float y=(u-.50)*1.12;
			float gap=p.y-y-.113*sin(2.43*x+u*2.+9.*t)*(1.-draw)-.034*sin(h*53.+x*8.+u*6.)*exp2(-h*7.);
			gap+=h*h*(2.4+u*3.);
			float tip=1.-smoothstep(draw-.08,draw,abs(x));
			stroke+=tip*hair(gap,.002);
			foam+=tip*haze(gap,92.)*(.34+exp2(-abs(t)*14.));
		}
		col=vec3(.22,.71,1.09)*foam+pearl*(.58*stroke+foam*.33);
		a=(stroke+foam)*(.53+.45*exp2(-abs(t)*11.))*(1.-smoothstep(.04,.62,t));
	}
	ALBEDO=col*(.75+.25*k);
	ALPHA=clamp(a,0.,1.)*(1.-.24*low)*(1.-smoothstep(.94,1.,abs(p.y)));
}
