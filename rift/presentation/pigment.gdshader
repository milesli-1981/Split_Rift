shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://rift/presentation/lantern.gdshaderinc"
#include "res://rift/presentation/reflection.gdshaderinc"

uniform vec3 accent : source_color;
uniform float power = 0.;
uniform float impact = 0.;
uniform float vanish = 0.;
varying vec3 world_n;
varying vec3 local;

void vertex() {
	world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	local=VERTEX;
}

void fragment() {
	vec3 n=normalize(world_n);
	vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
	float rim=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
	vec3 base=COLOR.rgb;
	lustre=.19;
	specular_tint=vec3(.54,.43,.34);
	vec3 col=indirect(base,n,eye,rim,.0);
	col+=accent*power*(.052+rim*.57);
	col=mix(col,vec3(1.,.57,.38),impact*.76);
	if (vanish>.001) {
		vec3 cell=floor(local*103.);
		float wash=.50+.17*sin(local.y*18.)+.19*sin(local.x*25.);
		float edge=wash+.31*(fract(dot(cell,vec3(.319,.714,.291)))-.5)-vanish;
		if(edge<0.) discard;
		col+=accent*1.24*(1.-smoothstep(.0,.085,edge));
	}
	if (lamp_a.w>.001) {
		vec3 p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		col+=reflected_light(p,NORMAL,lustre)*(1.-vanish);
	}
	ALBEDO=base*max(.0,1.-impact*.73);
	EMISSION=col;
	ROUGHNESS=.67;
}
