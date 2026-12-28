shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// Local -Y is the tip. The wake begins at the same place during a
// telegraph and in flight. The head stays centred over the 12 px hit disc.
instance uniform vec4 flight=vec4(0.);
float hair(float d,float w){
	float aa=clamp(.5*fwidth(d),.00065,.013);
	return (1.-smoothstep(max(.0,w-aa),w+aa,abs(d)))*min(1.,1.5*w/aa);
}
void fragment(){
	vec2 p=(UV-.5)*vec2(1.03,-1.79)+vec2(.0,.564);
	float t=flight.x;
	float power=flight.z;
	float seed=flight.w;
	float y=max(.0,p.y);
	float x=p.x;
	float speed=smoothstep(.0,.132,t);
	float head=exp2(-dot(p*vec2(9.1,5.4),p*vec2(9.1,5.4)));
	float aura=exp2(-dot(p*vec2(5.9,3.6),p*vec2(5.9,3.6)));
	float front=smoothstep(-.184,-.018,p.y);
	float wake=(.045+.955*speed)*front;
	// A sharp lead, then two streams of fine strands. Keep the trailing
	// ends open so the lit edge never closes into a second arrowhead.
	float tip=p.y+.164;
	float phase=seed+9.72*t;
	float flare=sin(phase+7.*y);
	float width=.094*smoothstep(-.147,.196,p.y)+.015;
	float edge=abs(x-.021*y*flare)-width;
	float bright=hair(edge,.007)*front*(1.-smoothstep(.12,.47,y));
	float stem=hair(x,.009)*(1.-smoothstep(.0,.068,abs(tip)));
	float lengthwise=1.-smoothstep(.091,1.41,y);
	float strands=.0;
	float glints=.0;
	for(int i=0;i<3;i++){
		float z=float(i);
		float dir=i==1?1.:-1.;
		float a=dir*(.048+.031*z);
		float swirl=sin(y*5.7-phase+z*1.71);
		float path=a*(.533+.49*front)+y*(.061*swirl+.023*sin(y*11.+z+seed-12.*t));
		float r=x-path;
		float run=1.-smoothstep(.33+.116*z,1.05+.164*z+.12*swirl,y);
		float pressure=clamp(.64+.24*swirl+.21*flare,.2,1.);
		float stroke=hair(r,.0064*pressure+.0024)*pressure*run;
		strands+=(.26*exp2(-803.*r*r)+.47*stroke)*run;
		float clip=abs(fract(.88*y-1.73*t+.32*z+seed)-.5);
		glints+=stroke*(.41+.61*(1.-smoothstep(.04,.2,clip)));
	}
	float swoop=exp2(-35.*x*x)*lengthwise;
	float blink=1.-smoothstep(.0,.147,abs(t-.026));
	float point=exp2(-1060.*(x*x+tip*tip));
	// Pale cutting point and a dark jade edge hold up against both fog and roofs.
	vec3 deep=vec3(.002,.32,.323);
	vec3 jade=vec3(.012,1.03,.809);
	vec3 pearl=vec3(.884,1.39,1.32);
	vec3 c=deep*(.095+.52*aura+.16*swoop*wake)+jade*(.257*head+.46*wake*strands);
	c+=pearl*(.363*bright+.76*glints*wake+.41*stem+.86*point*(.71+.76*blink));
	float alpha=.74*head+.56*aura+.39*bright+.88*point+(.24*swoop+strands+.7*glints)*wake;
	// Leave a quiet channel over the forged face, even in a five-blade fan.
	alpha*=1.-.47*exp2(-x*x*611.)*smoothstep(.0,.29,p.y)*(1.-smoothstep(.65,1.04,p.y));
	ALBEDO=c*(.42+.55*power);
	ALPHA=clamp(alpha,.0,.97)*flight.y*smoothstep(-.315,-.186,p.y);
}
