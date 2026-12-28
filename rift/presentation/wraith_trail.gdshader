shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
instance uniform vec4 verse=vec4(0.);
instance uniform vec4 jet=vec4(0.);
instance uniform vec4 hook=vec4(0.);
varying float clock;
varying float line;
varying float wind;
void vertex(){
	// A swept wake folded out of the real mouth. No trail exists
	// before the hinge has passed the first quarter of its travel.
	float u=UV.x;
	float t=verse.x;
	float id=verse.y;
	float s=verse.z;
	float width=verse.w;
	float bend=sin(PI*u);
	vec3 end=jet.xyz;
	vec3 offset=hook.xyz;
	vec3 p=mix(offset,end,u);
	p.x+=width*(.463*sin(u*5.3+id+t*6.)+.523*sin(u*7.41-t*3.7+id))*bend;
	p.y+=width*(1.43+sin(t*4.1+id))*bend;
	p.z+=width*bend*(.739+.79*sin(t*5.+id));
	p.x+=width*(UV.y-.5)*(1.7+.73*bend);
	VERTEX=p;
	clock=t;
	line=id;
	wind=s;
}
void fragment(){
	float u=UV.x;
	float d=(UV.y-.5)*2.;
	float sh=sin(u*31.-clock*15.+line);
	float grain=.56+.34*sin(17.*u-9.*clock+line+sh)+.10*sh;
	float thread=exp2(-58.*d*d);
	float ribbon=exp2(-7.*d*d)*grain;
	float fade=.147+.853*pow(max(0.,sin(u*PI)),.56);
	vec3 c=mix(vec3(1.1,.17,.057),vec3(.258,.521,.559),smoothstep(.043,.69,u));
	ALBEDO=c*(.52*thread+.74*ribbon);
	ALPHA=fade*wind;
}
