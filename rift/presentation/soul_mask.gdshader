shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// Reuse the dead creature's own porcelain, headdress and sleeves.
// The paper hem thins first, leaving two dark eyes in a pale afterimage.
instance uniform vec4 wake=vec4(0.);
varying float piece;
varying float y;
varying float x;
void vertex(){
	piece=round(UV2.x);
	y=VERTEX.y;
	x=VERTEX.x;
	float t=wake.x;
	float hem=1.-smoothstep(-.41,.14,y);
	float drag=hem*smoothstep(.12,.62,wake.y);
	VERTEX.x*=1.-.63*drag;
	VERTEX.x+=hem*(.051*sin(t*9.2+y*13.)+.02*sin(y*26.-t*6.));
	VERTEX.y+=hem*(.34*drag-.09+.035*cos(x*17.+t*7.));
}
void fragment(){
	float t=wake.x;
	float q=wake.y;
	float rim=pow(1.-clamp(abs(dot(NORMAL,VIEW)),.0,1.),1.43);
	float grain=sin(65.*x+3.*sin(y*17.+t*9.)+t*4.);
	float body=smoothstep(-.51,-.11,y+.031*grain-.22*q);
	float light=clamp(dot(COLOR.rgb,vec3(.39,.48,.13)),.0,1.);
	vec3 color=mix(vec3(.006,.082,.113),vec3(.27,.86,.76),light);
	color+=vec3(.19,.52,.46)*(rim+.12*grain);
	float density=body*(.12+.28*light+.36*rim);
	if(abs(piece-1.)<.1){
		vec2 p=vec2(abs(UV.x),UV.y)-vec2(.435,-.084);
		p.y-=(.46+.26*float(wake.w==2.)-.36*float(wake.w==1.))*p.x;
		float eye=1.-smoothstep(.76,1.17,length(p/vec2(.35,.21)));
		float pupil=1.-smoothstep(.25,.77,length(p/vec2(.125,.17)));
		color=mix(vec3(.59,1.38,1.07)+vec3(.34)*rim,vec3(.004,.027,.046),eye);
		color+=vec3(1.3,.42,.11)*pupil;
		density=.96;
	}else if(piece>5.8){
		color=vec3(.94,.35,.137);
		density*=.83;
	}
	ALBEDO=color;
	ALPHA=clamp(density*wake.z*smoothstep(.01,.129,t)*(1.-smoothstep(.54,.90,q)),.0,.97);
}
