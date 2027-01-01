shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
uniform sampler2D print_mask:filter_linear_mipmap,repeat_disable;
uniform bool finishing=false;
instance uniform float finish=0.;
instance uniform float fade=0.;

void fragment() {
	float x=abs(2.*UV.x-1.);
	float fiber=sin(31.*UV.x+3.5*sin(45.*UV.y)+2.*cos(187.*UV.y));
	float rim=smoothstep(.51,.92,x+.083*fiber);
	float hot=smoothstep(.03,.61,fade);
	vec3 red=mix(vec3(.64,.021,.002),vec3(1.18,.271,.024),.47+.22*fiber);
	ALBEDO=mix(red,vec3(1.55,.977,.39),rim+.78*hot*(1.-rim));
	ALPHA=(1.-fade)*(1.-smoothstep(.875,1.12,x+.052*fiber));
	if (finishing) {
		float imprint=texture(print_mask,UV).a;
		float edge=1.34*finish-.13;
		float appear=1.-smoothstep(edge-.21,edge+.11,UV.y);
		float pigment=smoothstep(.06,.68,imprint);
		vec3 seal=mix(vec3(.81,.081,.006),vec3(1.43,.713,.19),pigment);
		ALBEDO=mix(seal,vec3(1.48,.922,.32),hot);
		ALPHA=(1.-fade)*appear*smoothstep(.01,.54,imprint);
	}
}
