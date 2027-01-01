shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://rift/presentation/moon_motion.gdshaderinc"
#define SILVER_GUARD
#include "res://rift/presentation/moon_form.gdshaderinc"

uniform sampler2D pelt : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment(){
	// The grain is combed into the mesh. Only the tips deflect in
	// the breeze, so the texture does not swim across the muzzle.
	vec2 strokes=fibres(UV2,0.,strand.x);
	float u=mod(UV2.x,2.);
	float f=UV2.y-2.;
	float seed=floor(.5*UV2.x);
	vec2 at=vec2(711.,410.)+vec2(482.,-482.)*rest.xy;
	vec2 head=(at-vec2(516.,270.))/vec2(102.,117.);
	float throat=(1.-smoothstep(.32,.99,length(head)))*(strand.x<4.5 ? 1.:0.);
	float base_of_ear=1.-smoothstep(.01,.97,length((at-vec2(548.,170.))/vec2(115.,87.)));
	vec3 paint=texture(pelt,at/vec2(1536.,1024.)).rgb;
	float gate=smoothstep(.026,.24,paint.g);
	float raised=smoothstep(.27,.747,strokes.x);
	float base=clamp(.44+.66*rest.y+.34*rest.z,.0,1.);
	vec3 shade=dye*mix(vec3(.184,.217,.274),vec3(.467,.55,.681),base);
	float comb=u+.041*sin(9.3*f+4.73*seed)+.023*sin(13.*f+11.9*u);
	float width=clamp(.106+.45*fwidth(u),.103,.307);
	float light=1.-smoothstep(.0,width,abs(comb-.52));
	float taper=smoothstep(.02,.31,f)*(1.-smoothstep(.60,1.,f));
	float glint=light*taper*(.63+.32*sin(seed*1.47+.81*moon.x-4.6*f));
	float fine=.55+.74*raised;
	vec3 silk=mix(shade,paint,.61*gate)*fine;
	vec3 pearl=vec3(.808,.913,1.003);
	float sky=.33+.67*smoothstep(-.17,.46,rest.y);
	silk+=pearl*(.26*glint+.064*f)*(sky+.16*pose.x);
	if(strand.x>=7. && strand.x<=8.)silk*=.93-.56*strand.y;
	silk=mix(silk,shade*vec3(.39,.456,.549),throat);
	if(strand.x==5.)silk*=1.-.19*base_of_ear;
	float opacity=(strokes.y*(.52+.23*gate+.28*raised)+.29*glint)*fract(UV.x)*3.2;
	opacity*=1.-smoothstep(.65,1.,abs(u-.5)*2.);
	if(strand.x==20.){
		silk=pearl;
		opacity=.257*taper*(1.-smoothstep(.0,.31,abs(u-.5)));
	}
	ALBEDO=mix(silk,vec3(1.06,1.16,1.19),moon.z*moon.w*.45);
	ALPHA=clamp(opacity*(1.-.23*throat),.0,.94);
}
