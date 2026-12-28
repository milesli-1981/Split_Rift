shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, skip_vertex_transform, fog_disabled;
instance uniform vec4 draft; // time, air speed, lateral slip, change of bearing
instance uniform vec3 level; // intensity, flying copy, simplified effects
varying vec2 curve;
varying vec3 dye;
varying float force_;
varying float haze;
varying float spark;

vec3 knot(float u,float id) {
	float t=draft.x;
	float speed=draft.y;
	float slip=draft.z;
	float lean=draft.w;
	float left=mod(id,2.)*2.-1.;
	float wav=sin(u*7.1-t*5.3+id*1.54);
	float ripple=cos(u*10.9-t*6.7+id*.859);
	float length_=(.982+speed*(2.28+level.y*.87))*(1.-.073*id+.08*wav);
	length_*=1.-.41*level.z;
	float spread=.101+u*(.071+.129*speed);
	float x=left*spread*(id>1.5?.58:1.)+.039*wav*u;
	float y=.009+.013*left+u*(.055*wav+.041*ripple-.034);
	float z=-.499-length_*u;
	if (id>3.5) {
		x=.115*u*wav;
		y-=.013;
		z-=.246;
	}
	// Strong steering bends the part farthest behind the guard first.
	x-=u*u*(.43*slip+.68*lean);
	y+=u*u*(.114*left+.072*speed);
	return vec3(x,y,z);
}
void vertex() {
	float u=VERTEX.x;
	float side=VERTEX.y;
	float id=VERTEX.z;
	float speed=draft.y;
	float t=draft.x;
	curve=vec2(u,side);
	vec3 jade=vec3(.067,1.21,.967);
	vec3 pearl=vec3(.83,1.34,1.24);
	vec3 amber=vec3(1.24,.692,.235);
	float unit=length(MODEL_MATRIX[2].xyz);
	haze=step(3.5,id);
	spark=step(4.5,id);
	vec3 pos=knot(u,id);
	vec3 point=(MODELVIEW_MATRIX*vec4(pos,1.)).xyz;
	vec2 tangent=(MODELVIEW_MATRIX*vec4(knot(u+.001,id)-knot(u-.001,id),0.)).xy;
	vec2 width=normalize(vec2(-tangent.y,tangent.x)+vec2(.00000001));
	float taper=sin(PI*pow(u,.722));
	float s=.17+.83*sqrt(max(.0,taper));
	float r=mix(.044-.0052*id,.211,haze)*s*unit;
	dye=id<1.5?mix(jade,pearl,.53):(id>2.5 && id<3.5?amber:jade);
	force_=(.16+.84*speed)*taper*(1.-u*.91)*(1.-.106*id);
	if (id>1.5 && id<3.5)force_*=1.-level.z;
	if (spark>.5) {
		point=(MODELVIEW_MATRIX*vec4(-.0018,.0214,1.554,1.)).xyz;
		point.xy+=vec2(2.*u-1.,side)*unit*.212;
		force_=(.095+.89*pow(.5+.5*cos(3.76*t+.34*speed),8.))*(.41+.67*speed);
	} else {
		point.xy+=width*side*r;
	}
	VERTEX=point;
	force_*=level.x*(1.-.49*level.z);
}

void fragment() {
	float u=curve.x;
	float edge=abs(curve.y);
	float d=2.*u-1.;
	float w=max(.085,.5*fwidth(edge));
	float spine=(1.-smoothstep(.113-w,.113+w,edge))*min(1.,.18/w);
	float glow=exp(-4.73*edge*edge);
	float pulse=.5+.5*sin(u*31.-draft.x*16.);
	ALBEDO=dye*mix(spine*(.834+.331*pulse)+.194*glow,.214*glow,haze);
	if (spark>.5) {
		vec2 p=vec2(d,curve.y);
		vec2 h=abs(p);
		float rays=exp(-h.x*37.-h.y*5.)+exp(-h.y*61.-h.x*3.1);
		ALBEDO=dye*exp(-dot(p,p)*13.)+vec3(1.41,1.89,1.66)*rays;
	}
	ALPHA=force_;
}
