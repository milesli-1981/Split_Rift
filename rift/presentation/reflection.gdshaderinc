// Local reflected light on the two pilots. Lights are specified by
// projected world XY, tint index and exposure, in linear colour space.
// Dormant on shared summoned steel, in the lobby and for reduced effects.
uniform vec4 lamp_a=vec4(0.);
uniform vec4 lamp_b=vec4(0.);

vec3 falloff(vec4 source,vec2 pt,vec3 normal_v,float metal) {
	if(source.w<.001)return vec3(0.);
	vec2 offset=source.xy-pt;
	float d2=dot(offset,offset);
	float reach=(1.-smoothstep(.14,2.89,d2))/(1.+d2*1.44);
	vec3 L=normalize(vec3(offset,.269));
	float wrap=clamp((dot(L,normal_v)+.19)*.84,.0,1.);
	vec3 h=normalize(L+vec3(.0,.0,1.));
	float highlight=pow(max(.0,dot(h,normal_v)),mix(9.,42.,metal));
	vec3 hue=vec3(1.,.265,.023);
	if(source.z>6.5)hue=vec3(.21,1.19,1.32);
	else if(source.z>5.5)hue=vec3(1.25,.637,.037);
	else if(source.z>4.5)hue=vec3(.427,.631,1.47);
	else if(source.z>3.5)hue=vec3(.009,.94,.81);
	else if(source.z>2.5)hue=vec3(1.,.048,.029);
	else if(source.z>1.5)hue=vec3(.043,1.,.32);
	else if(source.z>.5)hue=vec3(.691,.092,1.);
	float strength=mix(.49,.23,metal)*wrap+(.186+.81*metal)*highlight;
	return hue*((.026+strength)*reach*source.w);
}

vec3 reflected_light(vec3 world_pt,vec3 view_normal,float metal) {
	vec2 pt=vec2(world_pt.x,(world_pt.y-world_pt.z)*.70710678);
	vec3 n=normalize(view_normal);
	vec3 sum=falloff(lamp_a,pt,n,metal)+falloff(lamp_b,pt,n,metal);
	return sum/(1.+.751*sum);
}
