shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled;
#include "res://rift/presentation/immortal.gdshaderinc"
uniform sampler2D incarnation : source_color, filter_linear, repeat_disable;
const vec2 SIZE=vec2(800.,900.);

void fragment() {
	float t=verse.x;
	vec2 pt=UV*SIZE;
	vec4 src=texture(incarnation,UV);
	if(src.a<.006)discard;
	float grain=mist(vec2(11.,7.)*UV-vec2(.57,-1.32)*t);
	float flake=mist(vec2(35.,38.)*UV-vec2(.473,1.68)*t);
	float rise=smoothstep(.012,.412,t);
	float sink=smoothstep(1.361,2.186,t);
	float reveal=UV.y+.248*(grain-.54)+.072*(flake-.32)-1.04+rise*1.236;
	float outer=length((UV-vec2(.54,.34))*vec2(1.2,1.));
	float melt=.586+.463*grain+.363*flake-.527*outer-1.42*sink;
	float frontier=min(reveal,melt);
	float wash=smoothstep(-.043,.101,frontier);
	float hem=smoothstep(.707,.981,UV.y+.19*(grain-.52)+.07*(flake-.5));
	float cloak=1.-smoothstep(1.46,2.15,t);
	float side=smoothstep(.001,.03,UV.x)*(1.-smoothstep(.97,.999,UV.x));
	float lights=1.-.68*verse.w;
	float ink=wisp(frontier,.071)*.643;
	// Only the local camera sees this surface. Keep a rim on the actual
	// moving silhouette while the robe gradually blends into cloud.
	vec2 px=1.8/SIZE;
	float nearby=texture(incarnation,UV+vec2(px.x,.0)).a+texture(incarnation,UV-vec2(px.x,.0)).a+
			texture(incarnation,UV+vec2(.0,px.y)).a+texture(incarnation,UV-vec2(.0,px.y)).a;
	float silhouette=clamp(4.-nearby,.0,1.);
	vec3 gold=vec3(1.58,.783,.142);
	vec3 base=src.rgb;
	float focus=wisp(t-.671,.115)+1.6*wisp(t-.882,.066);
	float shine=pow(clamp(base.r*base.g*base.b,.0,1.),4.);
	vec3 col=base*vec3(1.036,.977,.911);
	col+=gold*(.062*grain*base.r+(.422*shine+.595*silhouette)*(.92+.201*focus)+ink)*lights;
	float distance_to_pilot=length(pt-seal_at.xy);
	float air=mix(.57,1.,smoothstep(23.,143.,distance_to_pilot));
	float glow=1.-smoothstep(.771,.99,UV.y);
	float margin=smoothstep(.078,.134,UV.y)*side;
	ALBEDO=col;
	ALPHA=clamp(src.a*wash*margin*(1.-hem*.922)*cloak*(.937-.196*verse.w)*air*glow,0.,1.);
}
