shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
// Caller aligns local up to the instantaneous tangent. One new symbol per
// school, with the same warm core on notes and foxfire sent by an enemy.
instance uniform vec4 dart=vec4(0.);
instance uniform vec2 intensity=vec2(1.,0.);
float line(float v,float w){float f=.009+.47*min(.32,fwidth(v));return 1.-smoothstep(w-f,w+f,abs(v));}
float shine(float v,float w){return exp2(-w*abs(v));}
void fragment(){
	vec2 p=(UV-vec2(.5,.242))*vec2(6.,9.);
	float r=length(p);
	float t=dart.x;
	float k=dart.y;
	float h=dart.z;
	float red=dart.w;
	float low=intensity.y;
	float power=intensity.x;
	float a=atan(p.y,p.x+.00001);
	float s=clamp(p.y*.151,.0,1.);
	float tail=smoothstep(-.41,.47,p.y)*(1.-smoothstep(.16,.994,s));
	float b=.42*sin(7.1*s-6.19*t+k)+.27*sin(12.*s+2.13*t+k);
	float mist=exp2(-r*1.61);
	float centre=1.-smoothstep(.01,.77,r);
	float solid=.0;
	float light=.0;
	float veil=.0;
	vec3 c=vec3(.026,.418,.441);
	vec3 pale=vec3(.841,1.,.733);
	if(h<.5){
		c=vec3(.23,.32,.741);
		float v=abs(p.x)-(.13+.19*sin(1.626*p.y));
		solid=line(v,.059)*tail;
		light=shine(p.x,5.)*tail;
		veil=shine(v,2.)*tail;
	}else if(h<3.5){
		c=vec3(.035,.765,.287);
		float x=p.x-b*s*1.813;
		float y=max(.0,p.y);
		float taper=1.-smoothstep(.0,4.18,y);
		float core=length(vec2(p.x-b*max(.0,p.y)*.18,p.y*(p.y<.0?1.:.5)));
		float skin=core-.867-.079*sin(3.*a+4.31*t);
		solid=line(skin,.094)+.71*(1.-smoothstep(.59,.81,core));
		light=shine(core,1.86)*.922;
		veil=.37*shine(skin,3.47);
		for(int i=-1;i<=1;i++){
			float j=float(i);
			float d=x-(.52+.183*cos(y*1.39+t*7.+k))*j*(1.-s);
			float w=.23*(1.-s)*(1.+.67*cos(7.*t+k*2.+j*3.));
			float v=tail*(1.-.27*abs(j));
			solid+=line(d,w)*v*.51;
			veil+=shine(d,3.7)*v*.37;
			light+=line(d,.047)*v*.28;
		}
	}else if(h<4.5){
		c=vec3(.172,.559,1.03);
		pale=vec3(1.,.771,.214);
		float x=p.x+.18*sin(k+p.y*1.61+t*6.1)*s;
		float v=abs(x)-(.47*(1.-s)+.142*sin(2.019*p.y-11.*t));
		solid=line(v,.048)*tail*.67;
		light=shine(p.x,3.11)*tail;
		veil=shine(v,1.75)*tail;
	}else{
		c=vec3(.697,.265,.978);
		pale=vec3(1.,.86,.958);
		float x=abs(p.x);
		float y=p.y-.26*x*x;
		for(int i=0;i<3;i++){
			float z=float(i);
			float gap=y-z*.372+.191*z*sin(1.68*x+t*11.4);
			float width=1.-smoothstep(.72,2.66-.23*z,x);
			solid+=line(gap,.092-.018*z)*width;
			light+=line(gap,.037)*width;
			veil+=shine(gap,2.26)*width*.46;
		}
		float v=abs(p.x+.19*sin(s*8.-t*4.)*s);
		veil+=shine(v,6.17)*tail*.47;
		float bud=r-.46-.083*sin(5.*(a+t*.68));
		solid+=line(bud,.057);
	}
	if(red>1.5) {
		// Swallow Moon keeps a hot pin of colour inside the cool plume.
		// The other fox (the companion) uses the regular green trail.
		float y=max(.0,p.y);
		float curl=.41*sin(y*1.57-t*5.81+k)+.37*sin(y*2.02-t*3.17+k);
		float bend=p.x-y*(.127*curl+.387*b);
		float stem=length(vec2(bend,p.y*(p.y>.0?.48:1.)));
		float shape=stem-.897-.07*sin(3.*a+t*4.61+curl);
		float brush=1.-smoothstep(.32,.97,stem);
		float flare=1.-smoothstep(.0,1.11,r);
		float wick=1.-smoothstep(.39,.838,r+.083*sin(3.81*t+3.*a));
		solid=.41*shine(shape,12.)+.56*brush;
		veil=.26*shine(shape,3.78);
		light=.26*brush+.69*centre+.3*flare;
		for(int j=-1;j<=1;j++){
			float f=float(j);
			float offset=bend+f*.639*(1.-s)+.17*(1.+s)*cos(y*2.8+t*1.89+k+f*3.);
			float width=.44-.31*s+.186*cos(t*4.6+2.47*f+k+y*1.72);
			float taper=smoothstep(.3,1.31,y)*(1.-smoothstep(1.18,5.39+f*.95,y));
			float w=offset/max(.088,width);
			solid+=.54*exp2(-w*w*1.44)*taper;
			light+=.28*shine(w,3.21)*taper;
			veil+=.19*shine(offset,3.76)*taper;
		}
		pale=mix(vec3(.378,.81,.97),vec3(1.8,.81,.24),wick);
		c=mix(vec3(.068,.45,.748),vec3(1.29,.186,.053),wick);
		mist*=.83;
	}else if(red>.5) {
		pale=vec3(1.54,.84,.356);
		c=mix(c,vec3(1.,.026,.038),.83);
		light+=.56*centre;
	}
	float body=clamp(solid+mist*.68+veil+.62*light+centre,.0,1.);
	vec3 col=c*(solid+.238*mist+veil)+pale*(light+.372*centre);
	float crop=(1.-smoothstep(2.491,2.99,abs(p.x)))*smoothstep(.0,.064,UV.y);
	col=col/(1.+.24*col);
	ALBEDO=col*power*(1.-.31*low);
	ALPHA=body*crop;
}
