shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// The same strip follows the two separated crests of the wake. Its U coordinate
// is across the crest and V travels with the water, not with the camera.
uniform bool cloud=false;
#include "res://rift/stages/valley.gdshaderinc"
uniform vec4 view_state;
uniform vec2 section;
uniform vec4 bend;
uniform vec4 flight[72];
uniform vec4 level;
uniform sampler2D banks : filter_linear, repeat_enable;
varying float clock;
varying float cover;
uniform float lane=0.;
varying float bank;
float hash(vec2 p){
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise_at(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
void vertex(){
	int last=min(70,2*int(floor((level.y-1.)*.5)));
	int i=min(last,int(round(VERTEX.y)));
	vec4 at=flight[i];
	vec2 trace=at.xy-flight[min(i+4,last)].xy;
	float d=VERTEX.z;
	float edge=VERTEX.x;
	float age=float(i)/60.;
	float born=level.x-float(i);
	float pulse=sin(.283*born+.94*d)+.38*cos(.417*born);
	float fade=(1.-smoothstep(.24,cloud?1.069:.93,age))*smoothstep(.0,.052,age);
	if(level.y<68.)fade*=smoothstep(.0,6.,level.y-1.-float(i));
	vec2 outward=normalize(vec2(1.,clamp(trace.x*.032,-.93,.93)))*d;
	float reach=(7.+88.*(1.-exp(-1.71*age))+pulse*(1.+age*5.))*(.74+.26*at.z);
	float width=17.+age*29.+5.41*pulse;
	float power=at.z*at.w;
	if(cloud){
		reach=reach*1.43+13.*sin(6.81*age);
		width*=1.69;
		power=.17+.71*at.z;
	}
	vec2 pos=at.xy+outward*(reach+(edge-.5)*width*1.76);
	if(!cloud)power*=in_river(shores(banks,pos.y),pos.x);
	cover=clamp(fade*power*level.z,.0,1.)*level.w;
	vec2 pt=project_valley(pos,view_state,bend,section);
	UV=vec2(edge,.064*born+d);
	bank=pt.x*.01;
	clock=level.x/60.;
	VERTEX=vec3(bank-8.*(1.-lane),-1.89,(pt.y-450.)*.01414213562-1.89);
}
void fragment(){
	float q=UV.x;
	float n=noise_at(vec2(q*6.-clock*1.25,UV.y*2.4));
	float f=noise_at(vec2(q*15.+n*1.6,UV.y*8.+clock*.34));
	float ridge=q-.47+.18*(n-.5)+.14*(f-.5)+.043*sin(5.*UV.y);
	float foam=exp2(-ridge*ridge*46.);
	float shadow=exp2(-92.*(ridge+.237)*(ridge+.237));
	float rim=exp2(-270.*(ridge-.169)*(ridge-.169));
	float brightness=smoothstep(.19,.82,n*.51+f*.49);
	float shape=smoothstep(.0,.236,min(q,1.-q));
	vec3 ice=vec3(.24,.575,.739)+brightness*vec3(.49,.36,.219);
	float density=mix(.096,.85,brightness);
	vec3 c=mix(vec3(.029,.117,.214),ice,clamp(foam*1.7+rim*.83,.0,1.));
	float froth=noise_at(vec2(q*13.+UV.y*.5,UV.y*11.+q*.8-clock*.87));
	float glint=smoothstep(.56,.83,.64*froth+.36*n);
	float a=clamp(foam*density+shadow*.51+rim*.38*brightness+.047,.0,1.);
	c=mix(c,vec3(.73,.88,.95),glint);
	a=a*(.28+.72*smoothstep(.173,.676,froth))+.39*glint;
	if(cloud){
		c=mix(vec3(.19,.46,.62),vec3(.795,.94,.98),.32+.47*n+.17*f);
		a=(.16+.53*foam+.12*rim)*(.42+n*.64);
	}
	ALBEDO=c;
	ALPHA=cover*a*shape*smoothstep(.02,.136,min(bank,8.-bank));
}
