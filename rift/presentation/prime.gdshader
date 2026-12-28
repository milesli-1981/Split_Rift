shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://rift/presentation/prime_light.gdshaderinc"
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 place;
varying float kind;
varying float tone;

void vertex(){
	place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	kind=round(UV2.x*24.);
	tone=UV2.y*4.;
}

void fragment(){
	float t=grip.w;
	float s=UV.x;
	float v=UV.y;
	vec3 col=vec3(.2);
	float shine=.18;
	float edge=1.;
	vec3 add=vec3(0.);
	vec3 leaf=vec3(1.58,.872,.246);
	vec3 sun=vec3(1.67,1.237,.699);
	float silk=.56+.323*ink(UV*vec2(44.,13.))+.125*ink(UV*vec2(167.,159.));
	vec3 raw=texture(pigment,UV).rgb;
	int id=int(kind+.1);
	if(id==0){
		// The cheek, brow, nose and hair knot have their own UVs on the
		// original painting. The light continues to turn over those planes.
		col=raw*vec3(1.01,.988,.866);
		edge=.696;
		shine=.082;
		add+=raw*(.315+.144*bell(t-.66,.13));
		float eyes=(bell(s-.484,.006)+bell(s-.548,.004))*bell(v-.227,.00194);
		add+=eyes*leaf*(.017+1.84*bell(t-.661,.049))*(1.-.6*point.w);
	}else if(id==1 || id==6){
		col=vec3(.054,.029,.018)*silk*1.3;
		shine=.286;
		if(id==6){
			float line=abs(fract(v*14.+.18*cos(s*12.566))-.5);
			float glyph=bell(line-.102,.031)*sin(s*3.142);
			add+=leaf*(.048*glyph+.162*bell(abs(s-.5)-.412,.009));
		}
	}else if(id==2){
		col=vec3(.648,.433,.248)*silk;
		edge=.533;
		shine=.207;
	}else if(id==3){
		col=vec3(.608,.266,.038);
		add=vec3(.154,.064,.014);
		shine=1.58;
		edge=1.36;
	}else if(id==4){
		col=vec3(.679,.321,.135);
		add=vec3(.092,.036,.01);
		shine=.123;
	}else if(id==5){
		col=vec3(.073,.035,.017);
		shine=.33;
		edge=.57;
	}else if(id==7){
		float x=abs(s-.5)*2.;
		float sharp=smoothstep(.745,.826,x);
		float heat=bell(t-.625,.114)+1.94*bell(t-.844,.097);
		float ripple=bell(v-(t-.317)*3.09,.096);
		float shoulder=dot(VIEW,NORMAL)+.05*sin(19.*v)+.31*sin(t*3.1);
		col=mix(vec3(.066,.031,.014),vec3(.734,.451,.177),.5+.5*sin(5.*shoulder+10.*v));
		shine=1.26;
		edge=.28;
		add=leaf*((.043+heat*.257)+bell(x-.121,.036)*.65+ripple*.86);
		add+=sun*(sharp*(.764+.261*heat)+bell(x-.98,.039));
		add+=sun*bell(x,.041)*.66;
	}else if(id==8){
		col=vec3(.051,.022,.013);
		shine=.44;
		edge=.38;
	}else if(id==9){
		col=vec3(.005,.19,.174);
		add=vec3(.012,.082,.061);
		shine=1.64;
	}
	vec3 lit=gild(col,NORMAL,VIEW,place,shine,edge);
	ALBEDO=lit*tone+add*(1.-.18*point.w);
}
