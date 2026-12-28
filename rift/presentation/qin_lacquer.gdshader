shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://rift/presentation/lantern.gdshaderinc"
#include "res://rift/presentation/reflection.gdshaderinc"

uniform vec3 accent : source_color;
uniform float power = 0.;
uniform float impact = 0.;
uniform float vanish = 0.;
// x is elapsed time, y is the plucked string, z is its envelope, w is the sweep.
uniform vec4 note;
uniform vec2 silk;
uniform vec3 stop_at;
uniform float pluck_at = -.3;
varying vec3 n_world;
varying vec3 local;
varying float resonance;
varying float wave;

void vertex() {
	local=VERTEX;
	n_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	resonance=0.;
	wave=0.;
	if (UV.x>3.5) {
		float k=UV.x-4.;
		float active_string=1.-smoothstep(.2,1.12,abs(k-note.y));
		float excite=active_string*note.z + note.w*(.43+.32*active_string);
		float u=clamp((VERTEX.x+.396)/max(.15,stop_at.x+.396),0.,1.);
		float stopped=(1.-smoothstep(.2,1.,abs(k-stop_at.y)))*stop_at.z;
		float beyond=clamp((.697-VERTEX.x)/max(.21,.697-stop_at.x),0.,1.);
		VERTEX.y-=.007*min(u,beyond)*stopped;
		float vibration=mix(UV.y,u,stopped);
		float knot=sin(vibration*3.14159265);
		float pulse=sin(note.x*74.+k*1.8+vibration*6.283);
		VERTEX.z+=.0031*excite*knot*pulse;
		VERTEX.y+=.0019*excite*knot*sin(note.x*51.+k);
		wave=excite*smoothstep(.0,.13,knot);
		resonance=excite*(.23+.77*exp(-abs(local.x-pluck_at)*6.));
	} else if (UV.x>2.5) {
		// The top knot stays fixed to the wood. Only the free silk trails.
		float tail=UV.y;
		vec2 bend=silk*tail*tail;
		VERTEX.xz+=bend;
		VERTEX.y+=1.34*dot(bend,bend);
	}
}
void fragment() {
	vec3 base=COLOR.rgb;
	if (UV.x>.35 && UV.x<.55) {
		vec2 p=local.xz-vec2(.0,.125);
		float r=length(p*vec2(1.,1.28));
		float w=atan(p.y,p.x);
		float braid=sin(r*574.+.8*sin(w*83.))*cos(154.*w+r*30.);
		base*=.69+.21*braid+.13*sin(39.*w);
	}
	if (UV.x>.11 && UV.x<.25) {
		float warp=4.7*sin(21.*local.x+11.*local.z);
		base*=.93+.09*cos(101.*local.y+warp)+.072*sin(57.*local.z+warp);
	}
	float wood=1.-step(.33,abs(UV.x-1.));
	float string=step(3.5,UV.x);
	float along=local.z*425.+local.y*557.+2.45*sin(local.x*7.+local.z*17.);
	float grain=sin(along+.45*sin(along*.32))+sin(along*.34);
	base*=1.+.061*wood*grain;
	vec3 n=normalize(n_world);
	vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
	float rim=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
	float brass=step(1.5,UV.x)*gilt(base);
	lustre=.14+.6*wood+.72*brass;
	specular_tint=mix(vec3(.51,.43,.32),vec3(1.49,1.07,.55),brass)+vec3(.41,.34,.28)*wood;
	vec3 col=indirect(base,n,eye,rim,.0)+bounce_light(local.y,n,base);
	col+=accent*power*(.046+.47*rim);
	col+=vec3(.33,.56,.46)*(.085+power*.32)*string;
	col+=(vec3(.79,.91,.53)*resonance+vec3(.17,.67,.59)*wave)*.87;
	if (lamp_a.w>.001) {
		vec3 p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		col+=reflected_light(p,NORMAL,lustre)*(1.-vanish);
	}
	if (vanish>.001) {
		vec3 q=floor(local*95.);
		float wash=.5+.17*sin(local.y*18.3)+.19*sin(local.x*24.);
		float edge=wash+.31*(fract(dot(q,vec3(.319,.714,.291)))-.5)-vanish;
		if (edge<0.) discard;
		col+=accent*1.24*(1.-smoothstep(.0,.085,edge));
	}
	ALBEDO=base*(1.-impact*.68);
	EMISSION=mix(col,vec3(1.,.57,.38),impact*.76);
	ROUGHNESS=.75-.40*lustre;
}
