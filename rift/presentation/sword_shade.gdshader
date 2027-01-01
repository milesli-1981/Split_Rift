shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, fog_disabled;
// The two outside silhouettes are an apparition of the sword tomb.
// Keep the cutting edge but let the tassel, wrapping and guard evaporate.
instance uniform vec4 polish;
instance uniform vec2 forming;
varying vec3 local;
void vertex(){
	local=VERTEX-vec3(-.0018,.0214,.0);
	VERTEX.xy-=local.xy*(.82*smoothstep(1.09,1.57,local.z));
}
void fragment(){
	float t=polish.x;
	float u=(local.z+1.143)/2.697;
	float x=abs(local.x);
	float ridge=smoothstep(.022,.06,x);
	float ripple=.5+.5*cos(17.*u-7.*t+local.x*9.);
	float edge=pow(1.-abs(dot(normalize(NORMAL),VIEW)),1.4);
	float tip=smoothstep(.81,1.,u);
	float shade=clamp(ridge+.82*edge+tip,.0,1.);
	float fade=smoothstep(.04,.5,u);
	vec3 jade=vec3(.005,.26,.255);
	vec3 pearl=vec3(.55,1.23,1.11);
	ALBEDO=mix(jade,pearl,shade*.74+.19*ripple+.3*forming.y);
	ALPHA=clamp((.08+.51*fade+.083*ripple+.16*forming.y)*smoothstep(-.14,.21,u),.0,.93);
}
