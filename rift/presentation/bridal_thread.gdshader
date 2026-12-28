shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Local space, starting at the left ring finger. The far end is held
// for an instant where the absent attendant's hand would have been.
instance uniform vec4 tether; // clock, reveal, tension, radius
instance uniform vec3 destination;
varying float phase;

vec3 cord(float u){
	float t=tether.x;
	float pull=tether.z;
	float free_length=1.-pull;
	float lag=3.8*u-2.67*t;
	float belly=4.*u*(1.-u);
	vec3 p=destination*u;
	p.y-=belly*(.075+.38*free_length);
	p.x+=belly*(.11+.055*sin(lag));
	p.z+=belly*(.17*free_length+.055*cos(lag*1.4));
	// A curl travels away from the fingers just before the strand goes taut.
	float coil=sin(3.14159265*u)*free_length*(.056+.043*sin(t*3.-u*3.));
	p.xy+=coil*vec2(sin(8.7*u-t*2.),cos(8.7*u-t*2.));
	return p;
}

void vertex(){
	float u=UV.x;
	phase=u;
	vec3 p=cord(u);
	vec3 tangent=(MODELVIEW_MATRIX*vec4(cord(u+.002)-p,0.)).xyz;
	vec3 side=normalize(vec3(-tangent.y,tangent.x,.000003));
	vec3 axis=(vec4(side,0.)*MODELVIEW_MATRIX).xyz;
	VERTEX=p+normalize(axis)*(UV.y*2.-1.)*tether.w*(1.-.37*u);
}

void fragment(){
	float u=phase;
	float strand=abs(UV.y*2.-1.);
	float extent=smoothstep(.0,.19,tether.y-u*.71);
	float glint=1.-smoothstep(.001,.077,abs(u-fract(tether.x*.81)));
	float gold=pow(max(.0,1.-strand),2.)*(.38+.61*glint);
	ALBEDO=mix(vec3(.58,.006,.015),vec3(1.7,.215,.046),1.-strand)+gold*vec3(1.4,.82,.42);
	ALPHA=extent*(1.-smoothstep(.68,1.,u))*(1.-smoothstep(.18,1.,strand))*min(1.,tether.y*2.);
}
