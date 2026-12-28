shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
varying float bank;
varying float opacity;
uniform float lane=0.;
void vertex(){
	bank=(MODEL_MATRIX*vec4(VERTEX,1.)).x+8.*(1.-lane);
	opacity=INSTANCE_CUSTOM.w;
}
void fragment(){
	float light=abs(dot(NORMAL,normalize(vec3(-.39,.71,.61))));
	float fold=smoothstep(-.02,.02,UV.x);
	float rib=1.-smoothstep(.005,.024,abs(UV.x));
	float side=abs(fract((UV.y-abs(UV.x)*1.52)*4.3)-.5);
	float veins=(1.-smoothstep(.012,.116,side))*(1.-smoothstep(.09,.283,abs(UV.x)));
	ALBEDO=COLOR.rgb*(.51+.582*light+.13*fold+.126*rib+.057*veins+.097*UV.y);
	ALPHA=opacity*smoothstep(.02,.14,min(bank,8.-bank));
}
