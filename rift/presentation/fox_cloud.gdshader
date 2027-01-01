shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://rift/presentation/moon_motion.gdshaderinc"

// Keep the field visible through a small moving patch of moonlit cloud.
void fragment(){
	vec2 p=vec2(UV.x-.5,.5-UV.y)*vec2(3.58,2.84);
	vec2 q=p-vec2(.673,.557);
	float t=moon.x;
	vec2 wind=p*vec2(2.18,3.78)+vec2(.21*t,.078*t)+.195*sin(p.yx*3.86+vec2(-.31,.52)*t);
	float mist=.46*noise21(wind)+.34*noise21(wind*2.231)+.2*noise21(wind*4.468);
	float margin=max(abs(UV.x-.5),abs(UV.y-.5));
	float dim=1.-smoothstep(.318,.498,margin);
	float disk=dot(q,q);
	float silver=exp(-disk*9.1)*(1.-(.31+.58*beat.z)*pose.y);
	float dusk=1.-smoothstep(.56,1.659,length((p+vec2(.046,.0))*vec2(.94,1.32))-.68*(mist-.51));
	float crown=1.-smoothstep(.138,.727,length((p-vec2(-.409,.343))*vec2(.91,1.18))+.16*(mist-.51));
	// A second, low wash separates the silver wrist from light scenery.
	// It thins toward the attack lanes instead of dimming the whole arena.
	vec2 foot=p-vec2(-.435-.12*pose.y,-.29+.14*pose.x-.106*pose.y);
	float wrist=1.-smoothstep(.086,.598,length(foot*vec2(1.22,.94))+.16*(mist-.42));
	float spine=1.-smoothstep(.03,.64,length((p-vec2(.42,-.19))*vec2(.69,1.16)));
	float cover=clamp(max(crown,wrist)*.84+.41*spine,.0,1.);
	float fog=1.-smoothstep(.07,.81,disk+.14*(.5-mist));
	float vapor=smoothstep(.22,.89,mist-.08*p.y);
	vec3 tint=mix(vec3(.007,.018,.045),vec3(.023,.067,.104),vapor);
	tint=mix(tint,vec3(.011,.021,.049),cover*.71);
	tint+=silver*vec3(.148,.238,.369)*(.53+.46*vapor+.35*pose.x);
	ALBEDO=tint;
	ALPHA=dim*clamp(dusk*(.34+.32*vapor)+.28*fog+.47*cover,.0,.883);
}
