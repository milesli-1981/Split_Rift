shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://rift/presentation/lantern_play.gdshaderinc"
uniform sampler2D cutting : filter_linear_mipmap_anisotropic, repeat_enable;
// Seconds on station, distance of the physical grip, remaining seconds, reduced.
instance uniform vec4 station=vec4(.0);
varying vec3 local;
void vertex(){
	local=VERTEX;
	grain_axis=paper_axis(MODELVIEW_MATRIX);
}
void fragment(){
	float t=station.x;
	float fade=(.27+.73*smoothstep(0.,.57,station.z))*station.y*(1.-.18*station.w);
	// Keep an ink trace below the rim and the outline of the lotus.
	// The actual brass fittings, braces and lamps travel back with her.
	float mat=floor(UV2.x+.5);
	if(mat==4.){
		float core=1.-smoothstep(.0,.016,abs(local.x)+.4*abs(local.y-.341));
		ALBEDO=vec3(.036,.372,.408)+vec3(.107,.196,.207)*core;
		ALPHA=(.37+.14*core)*fade;
	}else if(mat==3. && local.y>.3){
		float chase=.5+.5*cos(8.*t-184.*local.y);
		ALBEDO=mix(vec3(.075,.023,.051),vec3(.117,.308,.317),UV2.y*chase);
		ALPHA=(.078+.19*UV2.y)*fade;
	}else if(mat==0. && local.y<.039){
		float trace=smoothstep(-.147,-.038,local.y)*(1.-smoothstep(-.017,.03,local.y));
		ALBEDO=mix(vec3(.195,.007,.021),vec3(.452,.033,.064),trace);
		ALPHA=.31*trace*fade;
	}else if(mat==3. && length(local.xz)>.247){
		ALBEDO=vec3(.438,.063,.088);
		ALPHA=.37*fade;
	}else if(mat==1.){
		vec2 p=paper_plane(UV);
		float r=UV.y;
		vec3 folding=paper_folds(UV);
		float cane=folding.x;
		float light=(1.-.7*cane)*(1.+folding.y-.29*folding.z);
		vec4 company=paper_theatre(p,play.x);
		float hem=smoothstep(.878,.968,r);
		float petal=texture(cutting,vec2(UV.x*4.,r)).b;
		float breath=.92+.08*sin(4.*t-5.9*r);
		vec3 paper=vec3(.284,.009,.038)*(.83+1.13*folding.y-.56*hem);
		paper+=vec3(.106,.028,.002)*petal;
		paper+=vec3(.006,.125,.139)*light*company.a;
		paper+=vec3(.004,.075,.086)*light*lantern_runner(p,play.x);
		paper=mix(paper,vec3(.018,.003,.014),min(1.,company.r+company.g+company.b));
		paper+=vec3(.095,.524,.56)*(company.g+1.62*company.b)*light;
		paper=mix(paper,vec3(.026,.003,.019),.93*cane);
		paper+=vec3(.13,.012,.024)*folding.z;
		paper+=vec3(.034,.166,.166)*(1.-smoothstep(.06,.153,r));
		float opacity=.523+.21*hem+.41*cane+.48*company.r+.34*company.a+.47*(company.g+company.b);
		ALBEDO=paper;
		ALPHA=min(.9,opacity*breath)*fade;
	}else{
		discard;
	}
}
