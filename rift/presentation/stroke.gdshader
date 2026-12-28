shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, blend_add;
#include "res://rift/presentation/immortal.gdshaderinc"
#include "res://rift/presentation/prime_wave.gdshaderinc"
uniform int role=0;
uniform vec3 ink : source_color = vec3(1.);
instance uniform float span=0.;

instance uniform vec4 sabre=vec4(0.);
instance uniform vec4 focus_points; // projected sword hand and face

// Plasma rides the actual steel from guard to point. Avoid a copy of
// the weapon by measuring all light in its projected tangent frame.
vec3 split_sky(vec2 p,float t) {
	vec2 blade=sabre.zw-sabre.xy;
	float len=max(.1,length(blade));
	vec2 tangent=blade/len;
	vec2 rel=p-sabre.xy;
	float u=dot(rel,tangent);
	float v=dot(rel,vec2(-tangent.y,tangent.x));
	float q=clamp(u/len,.0,1.);
	float at=length(rel-q*blade);
	float spark=smoothstep(.272,.628,t);
	float swing=arc_time(t,.667,.798,.978,1.096);
	float body=smoothstep(.24,.393,t)*(1.-smoothstep(1.34,1.61,t));
	float core=wisp(at,4.)*.137+wisp(at,21.)*.175+wisp(at,59.)*.077;
	vec2 tip=sabre.xy+blade*spark;
	vec2 h=p-tip;
	float flare=wisp(t-.619,.079)+.453*swing;
	float pin=wisp(length(h),10.)+.37*wisp(length(h),42.);
	float cross_=wisp(h.y+.153*h.x,1.32)*wisp(h.x,111.)+wisp(h.x-.17*h.y,1.2)*wisp(h.y,61.);
	vec3 gold=vec3(1.72,.724,.116);
	vec3 white=vec3(1.67,1.42,.947);
	float bright=wisp(q-spark,.16)*wisp(at,16.)*arc_time(t,.237,.429,.648,.742);
	vec3 col=gold*body*core*(.375+.534*swing+.28*q)+white*.49*bright;
	col+=(gold*pin+white*cross_)*flare;
	return col;
}

void fragment() {
    float t=verse.x;
    vec2 pt=UV*vec2(800.,900.);
    vec2 offset=pt-verse.yz;
    vec2 home=pt-seal_at.xy;
    vec3 col=vec3(0.);
    float r=length(offset);
    if(t<.54) {
        float n=mist(pt*.019+vec2(0.,t*3.));
        float shell=r-1398.*(t+.044)+n*71.;
        col+=ink*(wisp(shell,5.)*.56+wisp(shell+22.,66.)*.46)*n*(1.-smoothstep(.19,.474,t));
        col+=ink*wisp(r,78.+158.*t)*(1.-smoothstep(.0,.33,t))*.85;
    }
    if(role==0 && t>.018 && t<1.61)col+=split_sky(pt,t);
    if(role==0 && t>.841 && t<1.69) {
        vec3 path=pressure(pt,t);
        if(abs(path.x)<170.)col+=cutting_light(pt,path,t,focus_points.zw)*smoothstep(82.,167.,pt.y);
    }
    if(role==0)col*=mix(.12,1.,smoothstep(34.,83.,length(pt-focus_points.xy)));
    float theta=atan(home.y,home.x+.00001);
    float radial=length(home*vec2(1.,1.28));
    float feed=1.-smoothstep(2.68,3.,t);
    float pulse=.64+.24*sin(t*5.+theta*3.);
    float orbit=radial-(88.+28.*(1.-smoothstep(.06,.36,t)))+4.*sin(theta*3.-5.*t);
    float swirl=wisp(orbit,1.57)+.27*wisp(orbit,9.);
    col+=ink*(swirl*pulse*.74+.19*wisp(radial,91.))*feed;
    float quiet=1.-.64*verse.w;
    float edge=smoothstep(.002,.045,UV.x)*(1.-smoothstep(.955,.998,UV.x));
    ALBEDO=col*quiet*edge;
    ALPHA=1.;
}
