shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
instance uniform vec4 flight=vec4(0.);
instance uniform vec4 curve=vec4(0.);
instance uniform vec2 banks=vec2(-4.,4.);
instance uniform float unit=1.;
varying float lateral;

void vertex(){
	float u=UV.x;
	float t=flight.x;
	float bend=sin(3.14159*u);
	// The last third of a second of the actual flight, combed down by gravity.
	vec2 first=curve.xy+vec2(-.115*flight.y,-.42);
	vec2 last=.81*curve.zw+vec2(-.18*flight.y,-.67);
	vec2 centre=mix(first*2.*u,last*u,u)+vec2(0.,.115);
	float flutter=.093*sin(5.7*t-8.7*u)+.041*sin(9.1*t-14.*u);
	centre.x+=flutter*bend;
	vec2 slope=(1.-2.*u)*first+last*u;
	vec2 normal=normalize(vec2(-slope.y,slope.x)+vec2(.0001,0.));
	float breadth=(.202+.031*sin(6.9*t-11.*u))*(1.25-1.03*u);
	vec2 p=centre+normal*((UV.y-.5)*2.*breadth);
	lateral=p.x*unit;
	VERTEX=vec3(p,-.047-.089*u);
}
void fragment(){
	float u=UV.x;
	float y=2.*UV.y-1.;
	float t=flight.x;
	float curl=.25*sin(13.*u-6.2*t)+.21*sin(20.*u-4.7*t);
	float v=y-curl;
	float wisp=exp2(-10.*v*v)+.43*exp2(-80.*(v+.32)*(v+.32));
	float smoke=.47*exp2(-4.*y*y)+wisp*(.43+.16*sin(26.*u+4.6*y-7.4*t));
	float dissolve=smoothstep(.0,.26,u)*(1.-smoothstep(.39,1.,u));
	float edge=smoothstep(.0,.14,min(lateral-banks.x,banks.y-lateral));
	ALBEDO=mix(vec3(.112,.501,.472),vec3(.164,.589,.684),u);
	ALPHA=flight.z*(.34+.139*flight.w)*smoke*dissolve*edge*(1.-smoothstep(.69,1.,abs(y)));
}
