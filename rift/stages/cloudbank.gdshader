shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// A layer between the eaves and the rider. The pilot never passes behind
// the veil. In a dive they exit the cloud layer and the light opens up.
uniform vec4 path; // distance, altitude, seconds, exposure
uniform vec4 focus; // pilot, ground contact
uniform vec3 haze:source_color;
uniform float strength;
uniform float soft;
uniform float opacity=1.;

float hash(vec2 p){
	vec3 t=fract(p.xyx*.1031);
	t+=dot(t,t.yzx+33.33);
	return fract((t.x+t.y)*t.z);
}
float mist(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);
}
void fragment(){
	vec2 q=UV*vec2(800.,900.);
	float climb=smoothstep(.215,.91,path.y);
	float edge=abs(2.*UV.x-1.);
	float drift=q.y-path.x*1.63;
	vec2 p=vec2(q.x*.0042+.06*path.z,(drift+q.x*.38)*.0064);
	float air=mist(p)*.52+mist(p*2.09+vec2(.0,path.z*.11))*.281+mist(p*4.15+.21)*.141+mist(p*8.309+1.02)*.058;
	float bank=smoothstep(.433,.746,air+.064*edge);
	float height=climb*(.124+.048*(1.-UV.y)+(.391+.076*edge)*bank);
	vec2 d=(q-focus.xy)/vec2(76.,96.);
	float occlusion=exp2(-dot(d,d)*1.27)*(.263-.156*strength);
	vec2 toe=q-focus.zw;
	toe.x-=toe.y*.22;
	toe/=mix(vec2(34.,16.),vec2(81.,39.),path.y);
	occlusion+=.148*exp2(-dot(toe,toe)*.91)*(1.-smoothstep(.09,.67,path.y));
	float veil=height*opacity*(1.-soft*.59)*(.88+.12*strength);
	float a=occlusion+veil*(1.-occlusion);
	vec3 fog=haze*(.66+.67*air);
	ALBEDO=mix(fog,vec3(.007,.011,.025),occlusion/max(.01,a));
	ALPHA=a*path.w;
}
