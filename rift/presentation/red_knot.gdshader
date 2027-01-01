shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
instance uniform vec4 claim;
// The red thread crosses the near side of the flame, disappears behind
// the far side and reappears as the tapered loop of a smaller coil.
float braid(vec2 p,float skew,float width) {
	float x=clamp(p.x,-.99,.99);
	float bow=sqrt(max(.0,1.-x*x));
	float front=p.y-.34*bow+skew*x;
	float behind=p.y+.35*bow+skew*x+.09;
	float tail=1.-smoothstep(.51,1.,abs(p.x));
	float near=1.-smoothstep(.18*width,width,abs(front));
	float curl=(1.-smoothstep(.01,width*.84,abs(behind)))*smoothstep(.40,.91,abs(p.x));
	return (near+curl)*sqrt(tail);
}
void fragment(){
	vec2 p=(UV-.5)*2.22;
	float t=claim.x;
	float a=claim.y;
	float low=claim.w;
	float closing=smoothstep(.013,.173,t);
	float fuel=(1.-smoothstep(.018,.15,t))*claim.z;
	float cross=1.-smoothstep(.127,.281,t);
	float r=length(p);
	float burst=smoothstep(.096,.27,a)*(1.-smoothstep(.28,.54,a));
	float stain=exp2(-r*r*(5.1-1.25*burst));
	float pith=exp2(-r*r*38.);
	float ember=exp2(-r*r*14.);
	// The borrowed cyan heart visibly collapses into a red knot. These
	// diagonal fibers are open brushstrokes, never a targeting circle.
	vec2 cord=p*(1.31+1.13*closing);
	float twist=.26+closing*.52;
	float silk=braid(cord+vec2(.0,.28),twist,.105);
	silk+=.86*braid((cord-vec2(.09,.11))*1.46,twist+.43,.095);
	silk+=.59*braid(cord+vec2(-.04,.41),twist-.09,.048);
	float torn=sin(p.x*14.+p.y*11.+t*38.)*.026+sin(p.x*34.-p.y*16.-t*21.)*.019;
	float heat=(1.-smoothstep(.11,.45,length(p*vec2(1.,.86))+torn+.24*closing))*fuel;
	float take=silk*cross*claim.z;
	vec3 shade=vec3(.062,.001,.016)*(.56+.24*stain);
	vec3 col=shade+vec3(1.16,.009,.038)*(ember*.54+pith*.52+burst*.52*stain);
	col=mix(col,vec3(.06,2.,2.35)+vec3(.49,1.,.68)*pith,heat);
	col=mix(col,vec3(1.3,.009,.017)+vec3(.27,.06,.036)*silk,clamp(take,0.,1.));
	float dots=.0;
	for(int i=0;i<8;i++){
		float j=float(i);
		float seed=j*2.398;
		float u=clamp((a-.108-.016*mod(j,4.))/.51,.0,1.);
		float lift=sin(u*3.14159)*(1.-low);
		vec2 pos=vec2(cos(seed),sin(seed))*(.16+.72*(1.-pow(1.-u,2.)));
		pos.y+=.184*u;
		vec2 v=p-pos;
		dots+=lift*(1.-smoothstep(.006,.029,length(v)));
	}
	col+=vec3(1.23,.42,.09)*dots;
	ALBEDO=col*(1.-.22*low);
	ALPHA=clamp(.74*stain+pith+.33*burst*stain+heat+take+dots,.0,1.);
}
