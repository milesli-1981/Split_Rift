shader_type spatial;
render_mode unshaded, depth_draw_always, cull_disabled, fog_disabled;
// The pattern is measured across the flat bolt of silk, never projected
// from the camera. Channel 0 of the first UV keeps wood separate from cloth.
uniform sampler2D brocade : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform vec4 chant=vec4(0.0);
instance uniform vec4 rite=vec4(1.0,0.0,0.0,0.0);
varying vec3 rest;
varying float material_id;
varying vec3 body;

void vertex() {
	rest=VERTEX;
	float t=chant.x;
	float mat=floor(UV.x+.5);
	float sway=1.-.66*rite.y;
	float length_free=UV.y;
	material_id=mat;
	body=COLOR.rgb;
	// The anchor points on the eaves and at the poles stay fixed.
	if(mat==8. || (mat==1. && abs(rest.x)<.53 && length_free>.001) || (mat==0. && abs(rest.x)<.51 && length_free>.001)){
		float fold=sin(t*4.2+rest.x*5.3+rest.y*2.7+rest.z);
		float draft=sin(t*2.9+rest.y*2.5-.6*rest.x);
		float f=length_free*sway;
		VERTEX.x+=f*(.042*draft+sign(rest.x)*(.014+.029*fold));
		VERTEX.z+=f*sign(rest.z)*(.06+.063*fold+.019*sin(t*6.3+rest.x*14.));
		VERTEX.y+=f*(.016+.019*fold+.014*draft);
	} else if (length_free>.0) {
		bool pendant=abs(rest.x)>.587 && abs(rest.z)>.524 && rest.y>.582;
		float phase=sign(rest.x)*.38+sign(rest.z)*.22;
		if (pendant) {
			float a=sway*(.157*sin(4.87*t+phase)+.077*sin(8.36*t-.7+phase));
			float b=sway*(.126*cos(5.02*t+phase)-.074);
			VERTEX.x+=length_free*sin(a);
			VERTEX.y+=length_free*(1.-cos(a)*cos(b));
			VERTEX.z+=length_free*sin(b);
			if(mat==12.)VERTEX.x+=max(0.,length_free-.42)*.46*sin(t*6.16+phase-1.25)*sway;
		} else {
			float w=length_free*length_free*sway;
			VERTEX.x+=w*(.108*sin(t*5.24+rest.y*3.+phase)+.084*sin(4.*rest.z+6.2*t));
			VERTEX.z-=w*(.082*cos(t*5.13+phase+rest.y*3.8)+.109);
			VERTEX.y+=w*.102*sin(t*4.89+rest.z*5.83+.37*rest.x);
		}
	}
}

void fragment() {
	float t=chant.x;
	float mat=material_id;
	vec3 n=normalize(NORMAL);
	if(n.z<0.)n*=-1.;
	vec3 sun=normalize(vec3(-.46,.72,.61));
	float key=max(0.,dot(n,sun));
	float moon=max(0.,dot(n,normalize(vec3(.57,.55,-.46))));
	float rim=pow(1.-abs(n.z),3.0);
	float spec=max(0.,dot(n,normalize(vec3(-.354,.46,1.))));
	float beat=(1.-smoothstep(.0,.104,abs(t-.783)))*(1.-.82*rite.y);
	float under=1.-.68*smoothstep(.77,1.169,rest.y)*(1.-smoothstep(1.205,1.31,rest.y));
	float lantern=1.-smoothstep(.042,.575,length(vec3(abs(rest.x)-.76,rest.y-1.027,abs(rest.z)-.72)));
	vec3 lamp=vec3(1.,.53,.19)*lantern;
	vec3 silk=body;
	if (mat==8.)silk=texture(brocade,UV2).rgb;
	vec3 c=silk*(vec3(.362,.321,.37)+key*vec3(1.03,.847,.713)+.86*lamp)*under;
	c+=vec3(.057,.115,.16)*(moon*.22+rim*.41);
	if (mat==1.) {
		// Antiqued copper and sparse needle highlights.
		c+=vec3(.67,.394,.15)*(.048+pow(spec,20.)*.74+rim*.092)*under;
	} else if (mat==8. || mat==0. || mat==7. || mat==12.) {
		float fibres=.5+.5*cos(135.*rest.x+54.*rest.z+29.*rest.y);
		float shine=.074+.048*fibres;
		c+=vec3(.94,.35,.18)*shine*under*(pow(spec,6.)+.32*rim);
		if(mat==8.) {
			c+=silk*vec3(.24,.173,.107)*pow(spec,9.);
			c+=vec3(.062,.021,.008)*(1.-smoothstep(.0,.045,abs(rest.x)));
		}
	} else if (mat==11.) {
		float grain=.91+.056*cos(103.*rest.y);
		float breathe=.97+.045*sin(t*5.3+rest.x*2.);
		c=mix(vec3(.57,.088,.019),vec3(1.64,.756,.274),pow(abs(n.z),1.16))*grain*breathe;
	} else if(mat==10.) {
		float gap=1.-smoothstep(.02,.189,abs(rest.x));
		float hush=smoothstep(.0,.56,rest.y)*(1.-smoothstep(.53,1.08,rest.y));
		float glow=.35+.65*hush;
		float mist=.078+.054*sin(5.*t+rest.y*4.);
		c=vec3(.012,.002,.007)+vec3(.18,.74,.62)*mist*gap*glow;
	} else if(mat==9.) {
		float glaze=.5+.5*cos(15.*rest.y+4.8*rest.x+3.65*rest.z);
		c*=.54+.34*glaze;
		c+=vec3(.089,.067,.062)*pow(spec,24.)+.047*moon*vec3(.3,.64,1.);
	} else {
		c+=vec3(.106,.048,.031)*pow(spec,18.);
	}
	float air=clamp(chant.z,0.,1.);
	// The chair exits into mist from the runners upward.
	float mist=smoothstep(.0,.49,1.-air)*.24*(1.-smoothstep(-.1,1.07,rest.y));
	c+=vec3(.12,.243,.251)*mist;
	c+=vec3(.172,.045,.009)*beat;
	if (mat!=11.) {
		float edge=smoothstep(.48,.81,abs(rest.x));
		c*=.90+.16*key;
		c+=vec3(.024,.063,.098)*edge*moon;
	}
	float gate=smoothstep(.01,.55,chant.y+rest.y*.147);
	if (air*gate<.013)discard;
	ALBEDO=c;
	ALPHA=air*gate;
}
