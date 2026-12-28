shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float bank_x;
varying float lane_x;
varying vec4 wind;
void vertex(){
	lane_x=(MODEL_MATRIX*vec4(VERTEX,1.)).x-bank_x;
	wind=INSTANCE_CUSTOM;
}
void fragment(){
	vec2 q=UV*2.-1.;
	float taper=max(.001,1.-q.y*q.y);
	float stem=q.x+wind.y*(q.y*q.y-.48);
	float d=abs(stem)/sqrt(taper);
	float core=1.-smoothstep(.038,.18+min(.36,.55*fwidth(stem)),d);
	float halo=1.-smoothstep(.05,.95,d);
	float a=taper*(.72+.26*q.y)*(.86*core+.29*halo);
	if(wind.x>.5){
		// Condensation curls into separate strokes of unequal thickness.
		float echo=abs(stem+.46*sign(wind.y)*taper);
		a*=.76;
		a+=.23*taper*(1.-smoothstep(.0,.24,echo));
	}else{
		float bead=1.-smoothstep(.0,.73,length(vec2(q.x*1.38,(q.y-.42)*3.91)));
		a+=bead*.49;
	}
	ALBEDO=COLOR.rgb*(1.03+.27*wind.z+.17*core);
	ALPHA=clamp(a*wind.w,.0,.888)*smoothstep(.05,.34,min(lane_x,8.-lane_x));
}
