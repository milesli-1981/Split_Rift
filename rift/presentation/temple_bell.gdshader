shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://rift/presentation/reflection.gdshaderinc"

uniform sampler2D charm : source_color, filter_linear_mipmap_anisotropic;
uniform bool belt=false;
uniform vec3 accent : source_color;
uniform float power=0.;
uniform float impact=0.;
uniform float vanish=0.;
varying vec3 world_n;
varying vec3 local;
varying float rough;
varying vec3 polished;

float fleck(vec3 a) {
	a=fract(a*.1031);
	a+=dot(a,a.zyx+31.32);
	return fract((a.x+a.y)*a.z);
}
float mottling(vec3 p) {
	vec3 id=floor(p);
	vec3 u=fract(p);
	u=u*u*(3.-2.*u);
	vec2 a=vec2(fleck(id),fleck(id+vec3(0,0,1)));
	vec2 b=vec2(fleck(id+vec3(1,0,0)),fleck(id+vec3(1,0,1)));
	vec2 c=vec2(fleck(id+vec3(0,1,0)),fleck(id+vec3(0,1,1)));
	vec2 d=vec2(fleck(id+vec3(1,1,0)),fleck(id+vec3(1,1,1)));
	vec2 s=mix(mix(a,b,u.x),mix(c,d,u.x),u.y);
	return mix(s.x,s.y,u.z);
}

void vertex() {
	world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	local=VERTEX;
}

// Soft horizon, a window of cool sky and broad warm lanterns. Reflections
// stay in world space even when both the camera and the bell are moving.
vec3 reflection(vec3 r,float wear) {
	float width=.036+.11*wear;
	float sky=smoothstep(.04-width,.135+width,r.y);
	float ground=1.-smoothstep(-.64,-.16,r.y);
	vec3 env=mix(vec3(.034,.022,.022),vec3(.53,.65,.86),sky);
	env+=vec3(.40,.239,.143)*ground;
	float low=max(.0,dot(r,normalize(vec3(-.61,-.63,.37))));
	env+=vec3(.48,.43,.36)*pow(low,12.);
	env+=vec3(.29,.37,.46)*smoothstep(.44,.83,r.x)*ground;
	env+=vec3(.43,.32,.17)*smoothstep(.25,.81,r.y);
	float key=max(.0,dot(r,normalize(vec3(-.67,.84,.67))));
	float soft=max(.0,dot(r,normalize(vec3(.79,.23,-.61))));
	env+=vec3(1.84,1.52,1.13)*pow(key,10.+wear*5.);
	env+=vec3(3.71,3.1,2.67)*pow(key,81.-wear*49.);
	env+=vec3(1.76,1.34,.84)*pow(soft,21.);
	float lintel=1.-smoothstep(.04,.15+width,abs(r.y-.264-.074*r.x));
	env+=vec3(.68,.87,1.19)*lintel*smoothstep(-.75,.52,r.z);
	return env;
}

void fragment() {
	float edge=1.-step(.38,abs(UV.x-1.));
	float metal=1.-step(1.51,UV.x);
	float dark=1.-step(.48,abs(UV.x-2.));
	float bead=step(3.5,UV.x);
	vec3 n=normalize(world_n);
	vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
	float rim=pow(1.-clamp(abs(dot(n,eye)),.0,1.),3.);
	vec3 base=COLOR.rgb;
	if(belt) {
		base=texture(charm,UV).rgb;
		edge=smoothstep(.32,.66,base.r);
		dark=1.-smoothstep(.05,.17,base.r);
		metal=1.-dark;
	}
	vec3 light=base*(.17+.18*n.y);
	rough=.59-.41*bead;
	if (metal>.5) {
		vec3 p=local*28.;
		float grain=mottling(p*13.);
		float patina=.47*mottling(p)+.34*mottling(p*3.8)+.19*grain;
		float oxide=(1.-smoothstep(.245,.41,patina))*(1.-.82*edge);
		float burnish=clamp(.12+.41*edge+.49*patina-.21*oxide,.0,1.);
		rough=.52-.30*burnish+.044*grain;
		base=mix(base,vec3(.064,.081,.054),oxide*.69);
		base*=.77+.38*patina+.21*(grain-.42);
		vec3 r=reflect(-eye,n);
		vec3 env=reflection(r,1.-burnish);
		vec3 tint=mix(base,vec3(1.,.77,.42),.06+.52*rim);
		light=env*tint*(.72+.58*burnish);
		light+=vec3(.034,.014,.006)+base*.076;
	} else if (dark>.5) {
		light=vec3(.009,.003,.002);
		base*=.17;
	}
	polished=mix(vec3(.08+.66*bead),mix(vec3(1.,.74,.37),base,.31),metal);
	light+=accent*power*(.043+.57*rim);
	if (lamp_a.w>.001) {
		vec3 p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		light+=reflected_light(p,NORMAL,metal)*(1.-vanish);
	}
	if (vanish>.001) {
		float border=.47+.14*sin(local.y*53.)+.35*(fleck(floor(local*150.))-.5)-vanish;
		if (border<.0) discard;
		light+=accent*1.34*(1.-smoothstep(.0,.087,border));
	}
	ALBEDO=base;
	METALLIC=metal*.92;
	ROUGHNESS=rough;
	EMISSION=mix(light,vec3(1.,.57,.38),impact*.77);
}

void light() {
	vec3 key=LIGHT_COLOR*(ATTENUATION/PI);
	float lit=max(.0,dot(NORMAL,LIGHT));
	float h=max(.0,dot(normalize(LIGHT+VIEW),NORMAL));
	DIFFUSE_LIGHT+=key*lit*(1.-.73*METALLIC);
	SPECULAR_LIGHT+=key*polished*lit*(.21*pow(h,19.)+1.26*pow(h,mix(119.,27.,rough)));
}
