shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://rift/presentation/lantern.gdshaderinc"
// Local phase, brightness, flight, reduced effects.
instance uniform vec4 lamp=vec4(.0,1.,.0,.0);
instance uniform vec4 face_guard=vec4(5.);
varying vec3 normal_w;
varying vec3 point;
void vertex() {
	if (UV.x>2.5){
		float u=UV.y;
		VERTEX.xz+=vec2(sin(6.73*lamp.x-u*1.84)*.008,cos(lamp.x*4.4-u)*.006+lamp.z*.006)
			*(1.-.76*lamp.w)*u*u;
	}
	// Camera may orbit the pose after sampling. Shorten the cord only
	// where its flame would cross the eyes in this particular view.
	vec3 gap=face_guard.xyz+vec3(.0,.054,.0)*face_guard.w;
	float dist=length((MODELVIEW_MATRIX*vec4(gap,.0)).xy)/max(.00001,length(MODELVIEW_MATRIX[0].xyz));
	VERTEX*=smoothstep(.058,.12,dist);
	point=VERTEX;
	normal_w=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec3 n=normalize(normal_w);
	vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
	float edge=pow(1.-clamp(abs(dot(NORMAL,VIEW)),.0,1.),2.42);
	float metal=step(.5,UV.x)*(1.-step(1.5,UV.x));
	vec3 base=COLOR.rgb*mix(vec3(.78,.714,.674),vec3(.62,.49,.391),metal);
	specular_tint=mix(vec3(.28,.13,.046),vec3(1.635,1.11,.53),metal);
	lustre=mix(.23,.93,metal);
	vec3 lamp_light=vec3(.026,.617,.669);
	float gain=lamp.y*(.91+.087*sin(lamp.x*6.55-1.2));
	vec3 bounce=indirect(base,n,eye,edge,.0)+base*vec3(.28,.16,.104);
	if(UV.x>1.5 && UV.x<2.5){
		float flame=1.-smoothstep(.0,.013,abs(point.x+.0021*sin(point.y*247.+lamp.x*6.2))+.37*abs(point.y+.052));
		base*=.174;
		bounce=lamp_light*gain*(.69+.65*flame)+vec3(.29,.83,.92)*gain*flame*(1.-edge);
	} else {
		float spill=1.-smoothstep(.01,.033,abs(point.y+.054));
		bounce+=lamp_light*gain*spill*spill*(.138+.167*metal);
	}
	ALBEDO=base;
	EMISSION=bounce;
	ROUGHNESS=.76-metal*.48;
}
