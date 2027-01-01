shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://rift/presentation/lantern.gdshaderinc"
#include "res://rift/presentation/reflection.gdshaderinc"

uniform vec3 accent : source_color = vec3(1.,.44,.09);
uniform float power=0.;
uniform float impact=0.;
uniform float vanish=0.;
// Clock, glance toward the tamer, eyelid closure, leap.
instance uniform vec4 flight=vec4(0.);
varying vec3 local;
varying vec3 world_n;
varying vec2 patch;

vec2 turn(vec2 p,float a) {
	float c=cos(a),s=sin(a);
	return vec2(c*p.x-s*p.y,s*p.x+c*p.y);
}
void vertex() {
	float g=floor(UV.x+.5);
	float w=UV.y;
	float t=flight.x;
	local=VERTEX;
	patch=vec2(g,w);
	vec3 p=VERTEX;
	vec3 n=NORMAL;
	if(g>8.5) {
		// Root stays in the rump. The tails follow three offset arcs
		// with progressively later turns out to their ivory tips.
		float k=g-10.;
		float sway=t*2.513274-2.88*w+.89*k;
		float flex=w*(.21+.79*w);
		float yaw=(.111*sin(sway)+.062*sin(t*4.3982-w*5.+k))*flex;
		float arc=(.112*cos(sway*.5+.47*k)+.06*sin(sway+1.7)+.083*flight.w)*flex;
		p.z+=.226;
		p.xz=turn(p.xz,yaw);
		p.yz=turn(p.yz,arc);
		n.xz=turn(n.xz,yaw);
		n.yz=turn(n.yz,arc);
		p.z-=.226;
	} else if(g>4.5) {
		if (g>6.5) {
			float s=g<7.5?-1.:1.;
			float twitch=pow(max(0.,sin(t*3.14159+.62*s)),19.);
			float flick=s*w*(.115+.27*twitch+.24*flight.w);
			p.xy=turn(p.xy-vec2(.09*s,.218),flick)+vec2(.09*s,.218);
			n.xy=turn(n.xy,flick);
		} else if (g>5.5) {
			p.y-=flight.z*w;
			p.z-=.005*flight.z;
		}
		p-=vec3(0.,.064,.158);
		float glance=.184*flight.y-.093*cos(t*1.88496);
		float nod=-.068*cos(t*3.14159)+.124*flight.y-.102*flight.w;
		p.yz=turn(p.yz,nod);
		n.yz=turn(n.yz,nod);
		p.xz=turn(p.xz,glance);
		n.xz=turn(n.xz,glance);
		p+=vec3(0.,.064,.158);
	} else if(g>.5) {
		float fore=1.-step(2.5,g);
		vec2 anchor=vec2(-.08,mix(-.184,.112,fore));
		float gait=(.215*sin(t*4.39823+g*2.)+.25*flight.w)*w;
		p.yz=turn(p.yz-anchor,gait)+anchor;
		n.yz=turn(n.yz,gait);
	}
	VERTEX=p;
	NORMAL=n;
	world_n=normalize(MODEL_NORMAL_MATRIX*n);
}

void fragment() {
	vec3 n=normalize(world_n);
	vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
	float rim=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),2.62);
	float eyes=1.-step(.45,abs(patch.x-6.));
	float plumes=step(8.5,patch.x);
	vec3 base=COLOR.rgb;
	float fur=sin(local.x*191.+local.y*241.+sin(local.z*61.+local.x*17.)*2.6);
	float comb=cos(local.y*411.+local.x*372.+local.z*26.+fur);
	base*=mix(.825+.031*fur+.019*comb,1.,eyes);
	// The companion's outer locks carry a cross-strand coordinate.
	// Fade the filament contrast at distance to avoid shimmering in flight.
	float across=UV.x-patch.x;
	float strand=across*107.+patch.y*15.;
	float detail=1.-smoothstep(.45,3.,fwidth(strand));
	if(plumes>.5 && across>.01) {
		float strands=sin(strand)+.52*sin(strand*1.81);
		base*=1.08+.099*detail*strands;
		base=mix(base,vec3(1.,.83,.57),.084*rim);
	}
	lustre=.021*(1.-plumes)+.79*eyes;
	specular_tint=mix(vec3(.38,.24,.16),vec3(1.15,.93,.73),eyes);
	vec3 glow=indirect(base,n,eye,rim,.63);
	glow+=rim*vec3(.071,.035,.019)*(.68+plumes);
	glow+=base*eyes*.145;
	glow+=accent*power*(.045+rim*.33+plumes*patch.y*.18);
	if (lamp_a.w>.001) {
		vec3 p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		glow+=reflected_light(p,NORMAL,.08)*(1.-vanish);
	}
	if(vanish>.001) {
		vec3 grain=floor(local*86.);
		float edge=.52+.19*sin(local.z*14.)+.15*sin(local.x*25.)-vanish;
		edge+=.31*(fract(dot(grain,vec3(.367,.51,.292)))-.5);
		if(edge<.0) discard;
		glow+=accent*(1.-smoothstep(.0,.13,edge));
	}
	ALBEDO=base*(1.-impact*.73);
	EMISSION=mix(glow,vec3(1.,.57,.38),impact*.76);
	ROUGHNESS=.83-.56*eyes;
}
