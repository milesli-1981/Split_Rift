shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://rift/presentation/lantern.gdshaderinc"
#include "res://rift/presentation/reflection.gdshaderinc"
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 accent : source_color;
uniform float power = 0.0;
uniform float impact = 0.0;
uniform float lightness = 1.0;
uniform float vanish = 0.0;
varying vec3 world_normal;
varying vec3 skin_coord;
void vertex() {
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	skin_coord = VERTEX;
}
void fragment() {
	vec3 n=normalize(world_normal);
	vec3 albedo=texture(cloth,UV).rgb;
	float rim=pow(1.0-abs(dot(normalize(NORMAL),VIEW)),3.0);
	vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
	vec3 base=albedo*lightness;
	float gold=gilt(base);
	lustre=.26+gold*.74;
	specular_tint=mix(vec3(.56,.49,.43),vec3(1.88,1.34,.66),gold);
	vec3 col=indirect(base,n,eye,rim,.0)+bounce_light(skin_coord.y,n,base);
	col+=accent*power*(rim*.79+.072);
	col=mix(col,vec3(1.,.57,.38),impact*.76);
	if (vanish>0.001){
		vec2 p=floor(UV*94.);
		float grain=fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));
		float wash=.51+.17*sin(UV.x*19.71+sin(13.*UV.y))+.13*sin(UV.y*31.+UV.x)+.35*(grain-.5);
		float border=wash-vanish*1.06;
		if(border<0.)discard;
		col=mix(col,accent*1.3+vec3(.43,.30,.19),1.-smoothstep(.0,.12,border));
	}
	if (lamp_a.w>.001) {
		vec3 place=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		col+=reflected_light(place,NORMAL,.0)*(1.-vanish);
	}
	ALBEDO=base*max(.0,1.-impact*.73);
	EMISSION=col;
	ROUGHNESS=.73-.3*lustre;
}
