shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
instance uniform vec4 pigment;
instance uniform float flow;

// One tapered brush stroke, two thin threads and a few drifting flecks.
// Both ends fade so the player can always tell where the actual shot is.
void fragment() {
	float y=UV.y;
	float u=UV.x-.5;
	float k=flow+y*6.4;
	float tip=1.-smoothstep(.05,1.,y);
	float x=u-.116*y*sin(k);
	float width=.018+.057*tip;
	float veil=exp2(-49.*x*x)*.21;
	float core=exp2(-pow(abs(x)/width,2.));
	float fine=exp2(-2700.*pow(abs(x-.083*sin(k+.7)),2.));
	float silk=exp2(-1900.*pow(abs(x+.114*sin(1.54*k-.2)),2.));
	float pearl=pow(.5+.5*cos(39.*y-2.1*flow),18.);
	float glow=veil+.68*core+.6*fine+.18*silk+.44*silk*pearl;
	vec3 colour=mix(pigment.rgb,vec3(1.,.95,.72),.22*core);
	ALBEDO=colour*glow*1.64;
	ALPHA=tip*pigment.a*smoothstep(.0,.083,y);
}
