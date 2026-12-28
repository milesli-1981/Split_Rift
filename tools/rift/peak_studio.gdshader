shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2D sky : source_color,filter_linear_mipmap;
uniform vec3 pan;
void fragment(){
	vec2 xy=UV-.5;
	vec2 pos=xy*vec2(.97,.541)*(1.+.171*pan.y)+vec2(.5+pan.x*.137,.42+.054*pan.z);
	vec3 far_hills=textureLod(sky,pos,3.42).rgb;
	vec3 wash=vec3(.008,.024,.045)+.25*far_hills*vec3(.82,.97,1.);
	float value=dot(xy*vec2(1.81,1.),xy*vec2(1.81,1.));
	float light=exp2(-value*4.17);
	vec3 ink=mix(vec3(.007,.016,.029),wash,.184+.74*light);
	ALBEDO=ink+vec3(.014,.043,.048)*light;
}
