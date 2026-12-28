shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, depth_test_disabled, fog_disabled;
#include "res://rift/presentation/flame_ink.gdshaderinc"

// On the fourth break the wielder's weapon replaces the fire. Split the
// last embers into two open strokes along its flanks, leaving the blade,
// fox, seal etc. unobscured. The centre never gets a projectile highlight.
instance uniform vec4 owner_tint;
instance uniform float phase;
void fragment(){
	vec2 p=(UV-.5)*2.;
	float aa=clamp(.72*fwidth(p.x),.004,.044);
	float back=clamp((p.y+.567)/1.49,.0,1.);
	float k=phase*8.94;
	float gust=eddy(vec2(5.7*p.x,3.72*p.y-k))*.091;
	float spread=.309+.284*sin(3.57*back)+.036*sin(7.*p.y-k)+gust;
	float x=abs(p.x)-spread;
	float lift=sin(3.27*back+.047)*(.72+.28*cos(3.54*p.y+k+sign(p.x)));
	float width=max(.0,lift*(.158+gust));
	float slice=smoothstep(-aa,aa,width-abs(x));
	float tip=(1.-smoothstep(.29,.89,p.y))*(smoothstep(-.534,-.08,p.y));
	float flick=tip*smoothstep(-.08,.34,lift+gust);
	float brush=slice*(.53+.4*flick);
	float glint=(1.-smoothstep(.01,.044+aa,abs(x+.078*lift)))*slice;
	float fleck=(1.-smoothstep(.007,.031+aa,abs(x-.158+gust)))*flick;
	float split=smoothstep(.18,.31,abs(p.x));
	float fire=brush+.68*fleck+.29*glint;
	ALBEDO=owner_tint.rgb*(1.13+.4*flick)+vec3(.44)*glint;
	ALPHA=min(1.,fire)*owner_tint.w*split*tip;
}
