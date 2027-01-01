shader_type spatial;
render_mode unshaded, cull_disabled;
// x is a phase locked to the individual apparition, y is the costume,
// z is the hit impulse, w is nearby lightning.
instance uniform float essence=0.;
instance uniform vec4 apparition=vec4(0.);
instance uniform vec4 weather=vec4(0.,0.,0.,-1.);
uniform sampler2D charm:filter_linear_mipmap;
varying vec3 tint;
varying float piece;
varying float edge;

void vertex(){
	float t=apparition.x;
	float k=round(UV2.x);
	float u=UV2.y;
	float hand=sign(VERTEX.x);
	vec3 p=VERTEX;
	if(k==2.){
		p.x+=.036*sin(t*3.2+u*-2.+hand)*u;
		p.y+=.031*cos(t*4.-u*1.29+hand)*u;
		p.z+=.054*cos(t*2.13+u*2.)*u;
	}
	if(k==3.||k==5.){
		p.x+=.053*sin(t*3.56-3.21*u)*u*u;
		p.y+=.024*u*u*cos(t*4.+hand*.357-u*3.6);
		p.z-=.045*u*sin(t*2.64+u*4.);
	}
	if(k==4.){
		p.x+=.079*u*sin(3.64*t+hand*2.2-u*5.);
		p.y+=.039*u*u*cos(4.37*t+hand-u*6.);
		p.z+=.096*u*sin(4.26*t+u*5.);
	}
	VERTEX=p;
	piece=k;
	edge=u;
	tint=COLOR.rgb;
}
float aa(float x,float w){return 1.-smoothstep(w-.039,w+.018,abs(x));}
void fragment(){
	float kind=apparition.y;
	float t=apparition.x;
	vec3 n=normalize(NORMAL);
	if(n.z<.0)n=-n;
	vec3 ink=vec3(.013,.004,.013);
	vec3 rouge=vec3(.65,.009,.01);
	vec3 paint=pow(max(tint,vec3(0.)),vec3(2.1));
	float lit=dot(n,normalize(vec3(-.49,.71,.48)));
	float rim=pow(max(.0,1.-n.z),2.7);
	vec3 accent=kind==.0?vec3(.39,1.,.89):(kind==4.?vec3(.34,.87,1.):vec3(1.,.512,.29));
	vec3 c=paint*(.49+.46*smoothstep(-.4,.29,lit)+.29*lit);
	c+=accent*(.11+.28*max(.0,n.y))*rim;
	float mask=1.-smoothstep(.07,.79,abs(piece-1.));
	if(mask>.001){
		vec2 q=vec2(abs(UV.x),UV.y);
		float fox=float(kind==2.);
		float angry=float(kind==3.);
		float dead=float(kind==4.);
		float bride=float(kind==1.);
		vec2 p=q-vec2(.435,-.084);
		p.y-=(.46+.263*fox-.36*bride)*p.x;
		float socket=length(p/vec2(.334,.193+.081*bride+.03*dead))+.17*max(.0,p.x)*20.*abs(p.y);
		float eye=1.-smoothstep(.83,1.13,socket);
		float wide=max(.0,1.-pow(q.x,.82));
		vec3 ceramic=vec3(1.,.878,.676)*(.89+.31*lit);
		ceramic=mix(ceramic,vec3(.98,.955,1.)*(.82+.23*lit),bride);
		ceramic=mix(ceramic,vec3(.635,.043,.009)*(.87+.46*lit),angry);
		ceramic=mix(ceramic,vec3(.49,.84,.79)*(.98+.32*lit),dead);
		ceramic*=.62+.38*smoothstep(.0,.55,wide);
		vec3 cinnabar=mix(rouge,ink,angry);
		float mark=aa(q.x*.79+abs(q.y-.467)*.512,.133);
		mark+=aa(q.y-.142-.54*q.x+.26*sin(q.x*4.31),.059)*smoothstep(.1,.382,q.x);
		mark+=aa(q.y+.654-.41*q.x,.063)*smoothstep(.32,.58,q.x);
		mark+=aa(q.y+.809-.46*q.x,.041)*smoothstep(.36,.69,q.x);
		if(kind==1.||kind==4.)mark+=aa(q.x-.423-.036*sin(q.y*11.7),.048)*smoothstep(-.92,-.52,q.y)*(1.-smoothstep(-.29,-.2,q.y));
		ceramic=mix(ceramic,cinnabar,clamp(mark,.0,1.));
		float lip=aa(q.y+.543+.15*sin(q.x*8.),.057)*(1.-smoothstep(.15,.31,q.x));
		if(kind==2.)lip=aa(length((q-vec2(0.,-.42))*vec2(.76,1.)),.103);
		ceramic=mix(ceramic,ink,lip);
		ceramic=mix(ceramic,mix(vec3(.17,.006,.009),ink,smoothstep(-.31,.07,p.y)),eye);
		float pupil=length(p/vec2(.118,.167+.04*dead));
		vec3 soul=mix(vec3(.934,.037,.017),vec3(.017,.92,1.4),dead);
		ceramic+=eye*(soul*exp(-.96*pupil*pupil)+vec3(1.46,.92,.31)*(1.-smoothstep(.28,.77,pupil)));
		c=mix(c,ceramic,mask);
	}
	if(piece>5.8&&piece<6.1)c+=paint*1.12;
	if(piece>6.5)c=mix(paint,rouge,smoothstep(.08,.61,texture(charm,vec2(UV.x*.5+.5,UV.y)).a));
	// Keep the porcelain markings legible. Cool in the canal, under
	// filtered leaves in the ravine, and lit from below by basalt.
	if(weather.w==1.){
		c*=mix(vec3(.627,.754,.916),vec3(.818,.921,1.),mask);
		c+=(vec3(.081,.026,.009)+.81*c)*vec3(1.,.546,.229)*max(.0,dot(weather.xyz,n));
	}else if(weather.w==2.){
		c*=vec3(.816,.946,.841);
	}else if(weather.w==3.){
		c*=vec3(.953,.811,.842);
		c+=vec3(.217,.052,.013)*max(.0,-n.y);
	}
	c+=rim*accent*.115;
	// Preserve the painted mask. Stronger souls colour the coat and its silhouette.
	if(essence>.5){
		vec3 aura=essence<1.5?vec3(1.,.13,.06):vec3(1.,.57,.09);
		if(essence>2.5)aura=vec3(.08,.95,.56);
		if(essence>3.5)aura=vec3(.10,.46,1.);
		if(essence>4.5)aura=vec3(.76,.25,1.);
		float strength=.24+.15*essence;
		float hem=1.-mask;
		c=mix(c,c*(.42+aura*1.18),hem*.47);
		c+=aura*strength*(rim*.92+hem*.105);
	}
	c+=vec3(.54,.69,1.)*max(.0,n.y+.29)*apparition.w;
	c=mix(c,vec3(1.75,1.33,.79),clamp(apparition.z,.0,.79));
	ALBEDO=c;
}
