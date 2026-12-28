shader_type spatial;
render_mode unshaded,cull_disabled,blend_add,depth_draw_never,fog_disabled;
// y=0 at the paper, 1 at the clouds. Rebuild from the same seed on seek.
instance uniform vec4 strike=vec4(-1.,0.,1.,0.);
instance uniform vec2 reach=vec2(1.,0.);

float rand(float x){
	vec3 v=fract(vec3(x)*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return 2.*fract((v.x+v.y)*v.z)-1.;
}
float split(float y,float seed){
	return mix(rand(floor(y)+seed),rand(floor(y)+1.+seed),fract(y));
}
float zig(float y,float seed){
	return .50*split(y*6.,seed)+.238*split(y*14.,seed+82.)+.125*split(y*31.,seed-42.)
		+.074*split(y*63.,seed+7.)+.042*split(y*136.,seed+17.)+.024*split(y*274.,seed);
}
float trunk(float y,float seed){
	return (.232*rand(seed-8.)+.156*rand(2.*seed-5.))*y+zig(y,seed)*.417*smoothstep(.0,.143,y);
}
vec3 current(float gap,float width,float intensity){
	float d=abs(gap);
	float slope=min(.016,fwidth(gap));
	float finely=.5*slope+.0008;
	float inside=1.-smoothstep(width-finely,width+finely,d);
	float core=inside*min(1.,width/(.36*slope+.00019));
	float edge=exp2(-d/(width*2.+.0014));
	float air=exp2(-d/(width*7.+.006));
	return (vec3(1.63,1.82,2.31)*core+vec3(.22,.334,1.41)*edge+vec3(.064,.019,.249)*air)*intensity;
}
void fragment(){
	float age=strike.x;
	float seed=strike.y;
	float amp=strike.z;
	float low=strike.w;

	float skim=reach.y;
	vec2 p=vec2((UV.x-.5)*1.28,(1.-UV.y)*1.024-.024);
	float y=clamp(p.y,.0,1.);
	// One faint descending leader, return stroke, smaller afterstroke, then decay.
	float lead=smoothstep(-.06,-.002,age);
	float return_=smoothstep(-.006,.002,age)*(1.-smoothstep(.0,.079,age));
	float echo=smoothstep(.061,.088,age)*(1.-smoothstep(.087,.166,age));
	float draw=smoothstep(1.-lead-.078,1.-lead+.001,y+.003);
	float hot=(.16+.84*return_+.54*echo)*draw;
	float channel=trunk(y,seed);
	channel+=(echo*.022)*split(y*21.,seed+12.)*smoothstep(.0,.08,y);
	float base=(.0016+.0031*return_+.0022*echo)*(1.12+.42*split(29.*y,seed+7.));
	base*=mix(1.28,.85,y);
	vec3 col=current(p.x-channel,base,hot);
	float fork_power=hot*(1.-.46*skim);
	for(int j=0;j<6;j++){
		float i=float(j);
		float r=seed+71.37*i+9.23;
		float root=.187+.128*i+.036*rand(r+8.);
		float len=.141+.216*(.5+.5*rand(r));
		float s=(root-y)/len;
		float u=clamp(s,0.,1.);
		float dir=(mod(i,2.)<.5?-1.:1.);
		float a=trunk(root,seed);
		float limb=a+dir*(.092+.172*abs(rand(r+13.)))*(u*.78+.22*sqrt(u))+.128*zig(u,r)*smoothstep(.0,.145,u);
		float w=base*.41*(1.1-.81*u);
		float visibility=smoothstep(-.01,.013,s)*(1.-smoothstep(.59,1.,s));
		col+=current(p.x-limb,w,fork_power*visibility*.78);
	}
	float gate=(1.-smoothstep(.436,.628,abs(p.x)))*(1.-smoothstep(.785,.996,p.y))*smoothstep(-.021,.0,p.y);
	col+=vec3(.36,.448,1.)*hot*exp(-length(vec2(p.x,p.y)*vec2(14.,9.)));
	ALBEDO=col*amp*(1.-low*.54);
	ALPHA=gate*(1.-smoothstep(.137,.206,age));
}
