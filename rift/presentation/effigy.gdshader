shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D script:filter_linear_mipmap,repeat_disable;
instance uniform vec4 breath=vec4(0.);
varying vec3 paint;
varying float ornament;
varying vec3 local;
void vertex(){
	float t=breath.x;
	float k=round(UV2.x);
	float u=UV2.y;
	vec3 p=VERTEX;
	float h=smoothstep(-.136,.136,p.x)*2.-1.;
	if(k==2.){
		float slack=max(.0,-.15-p.y);
		p.x+=slack*slack*.314*sin(4.69*t+h*1.613+p.y*3.);
		p.z+=slack*.144*cos(4.02*t+h+3.*p.y);
	}
	if(k==9.)p.y+=u*.082*sin(15.*t+3.14*h+.6*u);
	if(k==4.){
		float amount=smoothstep(.03,.78,length(p.xy));
		p.x+=.045*amount*sin(t*3.39+u*4.82+h*3.03);
		p.y+=.056*amount*cos(t*2.81+p.x*4.+h);
		p.z+=.077*amount*sin(t*3.78+u*5.94+p.x*3.);
	}
	paint=COLOR.rgb;
	ornament=k;
	local=p;
	VERTEX=p;
}
float line(float v,float w){float a=.001+.51*fwidth(v);return 1.-smoothstep(w-a,w+a,abs(v));}
void fragment(){
	float t=breath.x;
	float kind=ornament;
	float ready=breath.z;
	float pulse=breath.w;
	vec3 pigment=pow(max(paint,vec3(.0)),vec3(2.1));
	vec3 n=normalize(NORMAL);
	if(n.z<0.)n=-n;
	vec3 sky=vec3(.48,.75,.86);
	vec3 brass=vec3(1.,.51,.105);
	vec3 ink=vec3(.017,.002,.007);
	vec3 red=vec3(.635,.013,.009);
	float sun=dot(n,normalize(vec3(-.61,.71,.56)));
	float rim=pow(max(.0,1.-n.z),2.27);
	float fill=.54+.41*smoothstep(-.31,.6,sun)+.16*sun;
	vec3 c=pigment*fill;
	if(kind==1.){
		float spec=pow(max(.0,dot(n,normalize(vec3(-.4,.59,.68)))),21.);
		float light=.73+.41*sin(n.y*7.+n.x*1.41);
		float crack=sin(118.*local.y+5.*cos(12.*local.x));
		c*=light+.14*crack;
		c+=brass*(.15*rim+1.52*spec);
		c+=vec3(.039,.12,.09)*max(.0,-sun);
	}else if(kind==3.){
		float chime=.93+.076*sin(6.*t)+.061*cos(13.63*t);
		vec2 q=UV*vec2(1.96,1.55);
		float heat=exp2(-dot(q,q)*4.6)*chime;
		float gauze=.87+.086*cos(local.y*214.);
		c=(vec3(.424,.004,.013)+vec3(1.45,.262,.047)*heat)*gauze;
		float flower=0.;
		for(int i=0;i<5;i++){
			float a=float(i)*1.25664;
			vec2 h=q*vec2(.78,1.)-.169*vec2(sin(a),cos(a));
			flower+=line(length(h)-.132,.019);
		}
		c+=flower*vec3(.91,.32,.047);
		c+=vec3(.617,.328,.12)*heat*line(length(q),.092);
		c+=.18*heat*pulse;
	}else if(kind==5.){
		float writing=texture(script,UV).a;
		vec3 glyph=local.z>.4?vec3(1.,.57,.091):red*.73;
		c=mix(pigment*.84,glyph,smoothstep(.073,.841,writing));
		c+=.261*pulse*vec3(.333,.52,.91);
	}else if(kind==6.){
		c+=vec3(.12,.51,.49)*(.73+ready*.54+.23*sin(t*7.+local.y*18.));
	}else if(kind==8.){
		vec2 q=vec2(abs(UV.x),UV.y);
		c=mix(vec3(.995,.893,.659),vec3(.848,.256,.037),smoothstep(.23,.57,q.y+.35*q.x))*fill;
		float knot=line(abs(q.x)+.56*abs(q.y-.472),.116);
		float brow=line(q.y-.23-.811*(q.x-.403),.04)*smoothstep(.29,.52,q.x);
		float kohl=line(q.y+.32-.367*q.x,.04)*smoothstep(.42,.61,q.x);
		c=mix(c,red,clamp(knot+brow+kohl,.0,1.));
		vec2 e=q-vec2(.431,-.047);
		e.y-=.45*e.x+.72*e.x*e.x;
		float eye=length(e*vec2(4.58,9.08));
		c=mix(c,ink,1.-smoothstep(.92,1.36,eye));
		c+=vec3(.094,1.11,.741)*line(length(e*vec2(1.,.68)),.054);
	}
	c+=rim*sky*.117;
	c+=brass*(.067+rim*.34)*ready;
	ALBEDO=mix(c,vec3(1.72,1.36,.907),clamp(breath.y,.0,.79));
}
