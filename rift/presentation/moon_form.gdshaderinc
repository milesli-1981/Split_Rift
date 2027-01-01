void vertex(){
	float t=moon.x;
	float k=round(UV.x);
	float u=UV.y;
	float draw=pose.x;
	float strike=pose.y;
	float settle=pose.z;
	float sweep=beat.y;
	float dive=beat.z;
	float breath_out=beat.w;
	float turn=sweep*(draw-.93*strike+.18*settle);
	float extend=draw*(1.+.38*dive)-strike*(.67+.34*dive);
	strand=vec3(k,u,1.);
	rest=VERTEX;
	dye=COLOR.rgb;
	float rise=1.-smoothstep(.16,.69,t);
	vec3 v=VERTEX;
	vec3 n=NORMAL;
	if(k==1. || k==2.){
		// Chain the rotations from wrist to shoulder to keep the fingers
		// attached to the paw even at the full downstroke.
		if(k==1.)v.y+=.137*smoothstep(.37,1.,u);
		float breath=sin(t*3.15+(k-1.)*1.28);
		if(k==1.){
			curl(v,n,joint(509.,583.,284.),smoothstep(.548,.652,u)*(.15*breath+.45*rise+1.03*draw-.32*strike+.15*settle-.77*turn+.57*dive*draw-.36*breath_out));
			curl(v,n,joint(622.,414.,224.),smoothstep(.224,.336,u)*(-.09*breath-.72*rise-1.13*draw+.48*strike-.21*settle+.82*turn-.24*dive*draw));
			curl(v,n,joint(638.,322.,202.),smoothstep(.0,.15,u)*(-.094+.12*breath+.33*rise+.52*draw-.36*strike+.102*settle-1.22*turn+.106*dive*strike+.22*breath_out));
			nod(v,n,joint(638.,322.,202.),smoothstep(.0,.15,u)*(.14*draw-.22*strike+.103*settle+.38*turn));
			look(v,n,joint(638.,322.,202.),smoothstep(.0,.32,u)*.27*turn);
		}else{
			curl(v,n,joint(476.,440.,84.),smoothstep(.45,.63,u)*(.11*breath+.22*draw-.32*strike+.25*settle-.89*turn+.43*dive*draw-.49*dive*strike));
			curl(v,n,joint(557.,437.,35.),smoothstep(.19,.35,u)*(-.06*breath-.13*draw+.381*strike-.17*settle+1.02*turn+.22*dive*strike-.38*dive*draw));
			curl(v,n,joint(588.,329.,42.),smoothstep(.0,.18,u)*(.13*breath+.11*draw-.22*strike+.19*settle-.94*turn-.09*dive*strike-.22*breath_out));
			nod(v,n,joint(588.,329.,42.),smoothstep(.0,.21,u)*(-.32*dive*strike+.26*turn));
			v.x-=.179*smoothstep(.11,.54,u)*dive*strike;
		}
	}
	if((k>=5. && k<=8.) || (k>=18. && k<=20.) || (k>=24. && k<=26.)){
		vec3 pivot=joint(540.,219.,170.);
		v=pivot+(v-pivot)*vec3(1.24,1.12,1.09);
		if(k==7. || k==8.){
			bool near_ear=k==7.;
			float side=near_ear?1.:-1.;
			float flick=pow(max(.0,cos(t*3.96+1.78*side)),21.);
			vec3 ear=near_ear?joint(490.,154.,202.):joint(578.,149.,182.);
			curl(v,n,ear,side*u*(.064+.045*sin(4.1*t+side)+.21*flick+.17*draw+.29*strike-.123*settle+.115*abs(turn)+.18*dive*draw-.12*breath_out));
			nod(v,n,ear,u*(-.16*flick-.31*draw+.12*settle+.26*side*turn-.16*dive*draw));
		}
		if(k==6. || k==19.){
			float shut=max(pose.w,.12*draw);
			v.y-=(.5-u)*(k==19.?.018:.025)*shut;
			v.z-=(k==19.?.016:.003)*shut;
		}
		// Lift the nose, watch the open lane and drop the neck on impact.
		look(v,n,pivot,.211-.108*cos(t*1.72+.52)+.045*sin(t*2.83)+.182*rise+.093*draw-.107*strike+.09*settle+.186*turn-.403*breath_out);
		nod(v,n,pivot,-.078+.081*sin(3.27*t-.55)-.137*rise-.106*draw+.153*strike-.108*settle+.154*turn+.305*dive*draw-.226*breath_out);
		curl(v,n,pivot,.057*sin(t*2.13)+.076*draw-.109*strike+.07*settle-.192*turn+.126*breath_out);
		v+=vec3(.045,-.068,.054)*strike+vec3(-.013,.0,-.023)*draw;
		v.xy+=vec2(-.05,.025)*turn+vec2(.025,-.072)*dive*draw;
	}else if(k==3.){
		v.xy+=vec2(.093,-.055)*u*u*sin(3.76*t+2.6*u+2.1*v.x);
		v.y+=u*u*(.097*strike-.051*draw+.125*turn+.052*breath_out);
	}
	float front=1.-smoothstep(-.27,.555,rest.x);
	if(k==1. || k==2. || k==3.)front=max(front,.76);
	vec3 base=joint(913.,429.,3.);
	float arc=front*(.032*sin(t*3.29)-.07*rise-.103*draw+.171*strike-.046*settle);
	arc+=front*(.113*turn+.218*dive*draw+.18*dive*strike-.081*breath_out);
	look(v,n,joint(774.,356.,58.),front*(.178*turn-.151*breath_out+.064*sin(t*2.094)));
	nod(v,n,joint(644.,351.,109.),front*(.07*turn+.034*sin(2.37*t)));
	curl(v,n,base,arc);
	v.z+=front*(.044*sin(t*2.318)+.155*strike-.075*draw);
	v.y+=front*(.023*cos(t*3.19)+.057*dive*draw+.078*dive*settle+.028*breath_out);
	v.z+=front*(.203*dive*strike+.114*sin(2.74*t));
	v.x+=front*(.034*extend-.05*breath_out);
	// Lift the small of the back under a two-footed spring.
	v.y+=dive*(.136*draw-.034*strike)*sin(3.141593*front);
	#ifdef SILVER_GUARD
	float end=smoothstep(2.03,2.96,UV2.y);
	float drift=sin(3.5*t+UV2.y*4.7+v.x*2.4);
	float spring=sin(t*4.57-UV2.y*4.02+v.z*3.75);
	float flutter=(k==20.)?.22:1.;
	v.xy+=flutter*end*end*vec2(.024*drift+.028*strike+.011*spring,.032*cos(3.1*t+UV2.y*4.1+v.x*3.2)+.021*turn);
#endif
	VERTEX=v;
	NORMAL=n;
}
