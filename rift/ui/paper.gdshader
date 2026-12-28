shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D paper_tex : source_color,filter_linear,repeat_disable;
uniform sampler2D trace_tex : filter_linear, repeat_disable;
uniform float clock;
uniform vec2 wake_offset=vec2(0.0);
uniform float center=6.92;

void fragment() {
	vec2 p=SCREEN_UV*vec2(16.0,9.0);
	vec3 page=texture(paper_tex,SCREEN_UV).rgb;
	// A single uneven cinnabar wash behind the sitter. The upper edge is
	// translucent enough to let the fibres, twigs and distant peaks read.
	vec2 a=p-vec2(center+.53,3.28);
	float dist=length(a);
	float ring=texture(trace_tex,a/4.78+.5).a;
	float mottled=clamp(2.1*page.b-.43,.0,1.0);
	float t=(1.0-smoothstep(1.89,1.93,dist-.02*mottled));
	t*=.46+.54*smoothstep(-1.9,1.85,-a.y);
	page=mix(page,page*vec3(.98,.44,.26),t*(.27-.14*mottled)+.41*ring);
	// Soft reflected contact under the feet. Animate in page coordinates,
	// independently of the actual player's aim, camera shake or stage.
	vec2 b=p-vec2(center,7.21)-wake_offset;
	float r=length(b*vec2(.47,3.75));
	float smear=exp(-r*r*1.44);
	float wave=.5+.5*cos(r*24.0-1.34*clock+sin(b.y*18.0)*2.1);
	float ripples=pow(wave,5.0)*smoothstep(.18,.91,r)*(1.-smoothstep(1.0,1.68,r));
	page*=1.-.32*smear-.16*ripples;
	ALBEDO=page;
}
