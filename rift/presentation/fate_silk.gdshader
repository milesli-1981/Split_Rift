shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
// A translucent ribbon of silk narrows to a pair of fine spun threads.
instance uniform vec3 braid;
void fragment(){
	float u=UV.x;
	float x=UV.y*2.-1.;
	float t=braid.x;
	float straight=braid.y;
	float aa=clamp(fwidth(x)*.62,.014,.22);
	float lift=sin(3.14159*u);
	float fall=1.-smoothstep(.31,1.,u);
	float sweep=sin(10.*u-t*10.)*(.26+.13*straight)*lift;
	float y=x-sweep;
	float bend=sin(u*7.7-t*7.3);
	float width=(.17+.24*straight)*(.85+.22*bend)*(.65+.35*fall);
	float line=1.-smoothstep(width-aa,width+aa,abs(y));
	float selvedge=1.-smoothstep(.0,.076+aa,abs(y+.61*width));
	float strand=1.-smoothstep(.03,.09+aa,abs(x+.52*sin(8.*u-7.3*t+.61)*lift));
	float blur=1.-smoothstep(.0,.95,abs(x));
	vec3 col=vec3(.52,.002,.021)*blur+vec3(.94,.02,.026)*line;
	col+=vec3(.36,.23,.087)*selvedge+vec3(.58,.086,.042)*strand;
	ALBEDO=col*(1.-.17*braid.z);
	ALPHA=smoothstep(.025,.116,t)*fall*min(.97,line+.62*strand+.34*blur+selvedge);
}
