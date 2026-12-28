shader_type spatial;
render_mode unshaded, depth_draw_never, fog_disabled, cull_disabled;
#include "res://rift/presentation/immortal.gdshaderinc"
uniform vec4 flight; // age, reduced effects, projected fist
varying float sweep;
void vertex(){
	float t=flight.x;
	float age=t-UV.x;
	// Separate from the moving blade only after it has passed here.
	// Tip fibres fly outward; the wake at the guard dies in place.
	float energy=smoothstep(.676,.823,UV.x)*(1.-smoothstep(.995,1.161,UV.x));
	float release=pow(clamp((age-.008)*2.31,.0,1.),1.25)*energy;
	float w=smoothstep(.18,1.,UV.y);
	VERTEX.z+=release*169.*w;
	VERTEX.xy+=release*vec2(157.,-174.)*(.481+.49*w);
	sweep=energy;
}
void fragment(){
	float age=flight.x-UV.x;
	if(age<0. || age>.49)discard;
	float k=UV.y;
	float u=UV.x;
	float light=1.-flight.y*.66;
	float motion=smoothstep(.642,.793,u)*(1.-smoothstep(.949,1.135,u));
	float decay=1.-smoothstep(.081,.297+.16*k,age);
	float lift=smoothstep(.163,.68,k);
	float pull=smoothstep(.0,.164,age);
	float wind=cloud_ink(vec2(u*43.,k*115.-6.*age));
	float rake=cloud_ink(vec2(56.*u+5.1*age,k*25.));
	float fold=.53+.47*sin(499.*k+154.*u+6.82*wind);
	float brush=clamp(.1+.6*rake+.69*wind,.0,1.);
	float contour=(k-1.+.169*pull*pull+.025*sin(17.*u)*pull+.008*(rake-.5));
	float thick=.0036+(.012+.016*pull)*motion;
	float blade=wisp(contour,thick);
	float sharp=wisp(contour+.002,.0031+.0022*motion);
	float rim=wisp(contour-.048-.022*pull,.0034);
	float haze=wisp(contour,.104);
	float body=smoothstep(.148,.869,k)*(1.-smoothstep(-.081,.01,contour));
	float arc=contour+.164+.089*sin(21.*u)-.01*rake;
	float slash=wisp(arc,.0063)+.43*wisp(arc+.032,.0027);
	float brush_end=decay*smoothstep(.0,.25,decay+wind*.18-.085);
	float tip=blade+.73*sharp+.43*rim+.47*slash;
	float fresh=wisp(age,.044);
	float fray=fold*fold*wind*body;
	float paint=mix(.21,.87,brush)*(.716+.284*fold);
	vec3 ivory=vec3(1.69,1.28,.673);
	vec3 amber=vec3(1.5,.462,.036);
	vec3 bronze=vec3(.74,.224,.017);
	vec3 out_=ivory*(1.51*tip+.22*fresh)+amber*(paint*haze+.39*fray)+bronze*body*brush;
	float a=1.17*tip+.321*haze+body*(.487*paint+.41*fresh)+.341*fray;
	// Let the fist pass in front of the older, additive part of the arc.
	vec2 pixel=SCREEN_UV*vec2(800.,900.);
	a*=mix(.10,1.,smoothstep(38.,84.,length(pixel-flight.zw)));
	a*=lift*(.21+.79*motion)*brush_end*light;
	a*=1.-smoothstep(1.058,1.15,k);
	ALBEDO=out_;
	ALPHA=clamp(a,.0,.99);
}
