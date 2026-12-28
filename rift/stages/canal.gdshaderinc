// Rest-space probes baked by tools/rift/river_light.py. No colour-space
// conversion. The border keeps filtering inside one of the town modules.
uniform sampler3D radiance : filter_linear, repeat_disable;
vec3 probes(vec3 p,float index){
	vec3 dims=vec3(88.,72.,88.);
	vec3 block=vec3(mod(index,2.),mod(floor(index*.5),2.),floor(index*.25));
	vec3 cell=(p+vec3(2.,.36,2.2))*20.;
	return (block*dims+clamp(cell,vec3(.51,1.51,.51),dims-.51))/vec3(textureSize(radiance,0));
}
vec4 bank_light(vec3 p,float index){
	return textureLod(radiance,probes(p,index),.0);
}
vec4 water_plan(vec2 pos,float index){
	vec3 addr=probes(vec3(pos.x,-.36,pos.y),index);
	addr.y-=1.01/float(textureSize(radiance,0).y);
	return textureLod(radiance,addr,.0);
}
#include "res://rift/stages/pigment.gdshaderinc"
