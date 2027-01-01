shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://rift/presentation/moon_motion.gdshaderinc"

instance uniform vec4 wake_pose=vec4(0.);
uniform sampler2D pelt : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
void vertex(){
	float k=round(UV.x)-9.;
	float u=clamp(UV.y,0.,1.);
	float t=moon.x;
	float power=clamp(fract(UV.x)*3.2,.0,1.);
	strand=vec3(k,u,power);
	rest=VERTEX;
	dye=COLOR.rgb;
	vec3 v=VERTEX;
	vec3 n=NORMAL;
	float flow=t*1.81-5.1*u+1.38*k;
	float swing=sin(flow)*.066+.026*sin(flow*.627+1.13*k);
	float lift=.077*cos(flow*.886)+.037*sin(flow*1.276+.77*k);
	float spread=smoothstep(.0,.51,u);
	float low=k==7. || k==8. || k==1. ? 1.:-1.;
	// The plumes follow the shoulder with a travelling phase offset. At
	// maximum extension keep both tips clear of the other player's lane.
	float rise=1.-smoothstep(.117,.568+.019*k,t);
	vec3 pull=mix(pose.xyz,wake_pose.xyz,smoothstep(.05,.88,u)*(.82+.17*sin(1.44*k)));
	float draw=pull.x;
	float jump=pull.y;
	float return_=pull.z;
	float lag=.5+.5*cos(4.57*u+.78*k);
	float edge=1.-smoothstep(1.26,1.714,abs(v.x));
	v.x+=edge*spread*(swing+.16*draw*sin(k*.848)-.055*return_);
	v.x-=edge*v.x*spread*(.106*draw-.064*jump+.031*return_);
	v.z+=spread*(.118*sin(flow-.782)-.124*draw+.085*jump+.08*return_);
	v.y+=spread*(lift+low*(.147*draw-.11*jump+.057*return_)*(.68+.52*lag));
	v.y+=.064*cos(t*2.67-6.*u)*sin(3.14*u);
	if(k==3.){
		// One lock actually passes between the foreground and the moon.
		v.y+=spread*(.144*draw+.083*sin(2.68*t-2.*u)+.27*jump);
	}
	if(k==5.)v.x-=.123*draw*sin(2.92*u);
	if(k==7.)v.y-=spread*(.017+.04*draw);
	if(k==4.)v.y+=spread*(.094+.041*draw);
	if(k==0.)v.y+=spread*.039;
	if(UV2.y>1.5){
		float key=round(COLOR.b*16.);
		float waver=smoothstep(.01,.91,COLOR.g);
		float swell=2.84*t+3.16*key-u*7.32;
		float free_tip=smoothstep(1.,8.,key)*waver;
		v.xy+=free_tip*vec2(.047*sin(swell),.062*cos(swell*.717));
		v.z+=.055*free_tip*sign(sin(key+1.3));
	}
	float appear=smoothstep(.061,.82,u)*rise;
	v.xy=mix(v.xy,vec2(.492,-.111),appear*.44);
	v.y+=rise*(.172*sin(3.3*u+.92*k)-.108*spread);
	float cross_wave=beat.y*(draw-.87*jump+.49*return_);
	float coil=beat.z*(draw-.93*jump+.51*return_);
	float fold=smoothstep(.19,.94,u);
	float wake=beat.w*fold;
	v.x+=edge*fold*(.236*cross_wave+.096*beat.w)*sin(1.68*k+u*3.);
	v.y+=spread*.163*cross_wave*cos(4.1*u+.89*k);
	v.z+=spread*.29*cross_wave*cos(3.17*u+.85*k);
	if(k==3. || k==8. || k==2.){
		vec2 pivot=vec2(.623,.523);
		float reach=fold*coil*(k==3.?.928:(k==8.?.739:.263));
		v.xy=turn2(v.xy-pivot,reach)+pivot;
		v.x+=fold*(-.124*coil+.071*wake);
		v.y-=fold*(.23*beat.z*jump+.085*beat.w);
	}else{
		v.y+=fold*coil*(k==7.?.095:-.117);
		v.x-=edge*fold*(.117*coil+.098*wake);
	}
	v.y+=wake*(.12*sin(k*1.39+3.67*u));
	v.y+=.079*spread*jump*sin(k+4.*u);
	if(k==7. || k==5.)v.y+=smoothstep(.53,1.05,-v.y)*.066;
	v.y-=smoothstep(.86,1.35,v.y)*.143;
	v.y=mix(v.y,1.01+(v.y-1.01)*.45,smoothstep(.99,1.45,v.y));
	float tilt=spread*(lift+.086*draw-.062*jump);
	n.xy=turn2(n.xy,tilt);
	n.xz=turn2(n.xz,swing);
	VERTEX=v;
	NORMAL=n;
}
void fragment(){
	float k=strand.x;
	float u=clamp(strand.y,0.,1.);
	float gain=strand.z;
	float phase=1.63*moon.x-u*5.84+1.36*k;
	bool solid=UV2.y<1.5;
	if(solid && !FRONT_FACING)discard;
	// UV2 follows the arc length of each lock. Painting the brush in
	// this space avoids projecting the second tail across a moving one.
	float tex=dye.r;
	float seed=round(dye.b*16.);
	float len=dye.g;
	vec2 addr=vec2(UV2.x,UV2.y-(solid?.0:2.));
	vec3 paint=texture(pelt,addr).rgb;
	float strength=smoothstep(.011,.16,paint.r);
	float swish=tex+.025*sin(11.46*u+seed+tex*3.)+.013*cos(u*21.33+6.43*tex+k);
	float hair=bristle(vec2(swish,len),k*1.43+seed);
	float fold=noise21(vec2(swish*8.85+1.42*seed,len*3.8+k));
	float grain=noise21(vec2(swish*26.35+seed,len*6.3));
	float cloud=noise21(rest.xy*vec2(6.71,9.34)+vec2(1.43*k,.067*moon.x));
	float ink=clamp(.51+1.27*hair+.68*(fold-.5)+.41*(grain-.5),.0,1.);
	float edge=2.*abs(tex-.5);
	float gather=pose.x*.26+moon.y*.49+wake_pose.y*.22;
	float pulse=moon.w*gather*(.4+.6*smoothstep(-.74,.95,sin(phase)));
	float smoke=smoothstep(.39,.95,u+.22*(.5-cloud));
	float glint=smoothstep(.61,.97,ink);
	float hue=smoothstep(.56,.91,u);
	float alpha;
	vec3 col;
	vec3 pearl=vec3(.923,.962,1.03);
	vec3 blue=vec3(.096,.389,.464);
	if(solid){
		vec3 n=normalize(NORMAL);
		float key=dot(n,normalize(vec3(-.52,.74,.51)));
		float sun=smoothstep(-.55,.89,key+.29*(fold-.5));
		float rim=pow(clamp(1.-abs(n.z),.0,1.),1.81);
		col=mix(vec3(.09,.127,.193),pearl*.81,sun);
		col=mix(col,paint*(.63+.63*sun),.87*strength);
		col*=.664+.57*ink;
		col+=vec3(.099,.144,.187)*rim*(.46+1.06*ink);
		col+=blue*(.28+.44*ink+pulse)*smoke;
		alpha=smoothstep(.016,.54,abs(n.z)+.7*hair+.28*(ink-.5));
		alpha*=.88+.24*ink;
	}else{
		// A translucent core, split out into darker subsections with
		// silver edges. The near two plumes keep a midtone at phone size.
		bool close=k==7. || k==1. || k==8.;
		float first=1.-smoothstep(.0,1.,seed);
		float crest=clamp(.5+(tex-.5)*(k==7.?-1.:1.),.0,1.);
		float top=smoothstep(.013,.84,crest+.19*(fold-.5));
		float side=smoothstep(.11,.93,edge+.13*hair);
		float wash=1.-smoothstep(.29,1.,edge+.36*(.51-fold)+.39*hair+.16*(.5-cloud));
		float taper=smoothstep(.0,.18,len)*(1.-smoothstep(.55+.21*first,.999,len+.11*(.52-ink)));
		float forest=smoothstep(.079,.87,.38*cloud+.32*fold+.3*ink);
		float band=1.-smoothstep(.021,.13+.46*fwidth(tex),abs(swish-.48));
		float shaft=band*glint;
		if(close){
			col=mix(vec3(.094,.157,.236),pearl*.74,top);
			col=mix(col,paint*(.77+.45*top),.972*strength);
			col*=.695+.54*ink;
			col+=pearl*(.19*glint+.085*shaft)*(.46+.34*top+.2*cloud);
			col+=vec3(.077,.114,.158)*side*(.35+.46*ink);
			col*=k==1.?.858:1.;
			alpha=wash*taper*(.53+.64*ink+.18*forest)*mix(.21,1.,strength);
			alpha*=mix(.385,1.,first);
			if(k==8.)alpha*=.54;
		}else{
			col=mix(vec3(.07,.152,.191),paint,.35)*(.23+.56*top+.73*ink+glint*.28);
			col+=vec3(.033,.076,.121)*forest;
			alpha=wash*taper*(.29+.87*ink)*(.41+.79*forest);
			alpha*=mix(.41,.78,first);
			if(k==5. || k==0.){
				float paws=1.-smoothstep(.18,.63,length((rest.xy-vec2(-.42,-.24))*vec2(.86,1.07)));
				alpha*=(.99-.65*paws)*(.66+.59*cloud);
				col*=.89;
			}
		}
		col=mix(col,blue*(.5+.75*ink)+vec3(.25,.519,.527)*glint,.61*hue);
		col+=vec3(.14,.218,.237)*shaft;
		if(seed>=8.5){
			float thin=1.-smoothstep(.027,.22+.64*fwidth(tex),abs(swish-.5));
			alpha=taper*(.17*wash+.58*thin)*(.23+.55*ink)*(.22+.83*cloud);
			alpha*=close?.91:.76;
			col=mix(vec3(.61,.749,.932),vec3(.169,.6,.662),smoke)*(.46+.74*ink);
		}
		alpha*=gain*(.79+.26*gain);
	}
	col+=vec3(.228,.365,.44)*pulse*(.08+.41*smoke+.52*ink);
	col*=.85+.26*cloud;
	// Reserve the cleanest white for the face and the shoulder. Darken
	// behind the marked lanes when the fox fires or is struck.
	col*=mix(vec3(.79,.844,.91),vec3(.94,.953,.997),cloud);
	if(k==0. || k==5.)alpha*=1.-.31*pose.x;
	if(k==7. || k==1.)alpha*=1.-.16*pose.x;
	alpha*=1.-.34*smoke;
	alpha*=1.-smoothstep(.832,1.011,u-.091*hair);
	alpha*=smoothstep(.06,.389+.034*k,moon.x+(.95-u)*.18);
	alpha*=.63+.37*smoothstep(.0,.21,u);
	ALBEDO=mix(col,vec3(1.08,1.18,1.31),moon.z*.27*moon.w);
	ALPHA=clamp(alpha,0.,.985);
}
