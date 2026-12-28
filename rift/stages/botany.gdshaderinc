uniform sampler2D botany : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

vec4 brush_tip(float tag,vec2 uv){
	vec2 tile=vec2(mod(tag,2.),step(35.5,tag));
	vec2 q=vec2(uv.x,tag==35.?uv.y:1.-uv.y);
	vec4 paint=texture(botany,(tile+.007+.986*q)*.5);
	return paint;
}

vec3 tip_wind(vec3 p,vec2 uv,float time,float seed,vec2 wind,bool vine){
	float t=2.38*time+13.73*seed-.82*uv.y;
	float u=uv.y*uv.y*(vine?1.:.317);
	return p+u*vec3(.019*sin(t)+.088*wind.x,.013*cos(t)*wind.y,.029*sin(t*.817)+.046*wind.y);
}
