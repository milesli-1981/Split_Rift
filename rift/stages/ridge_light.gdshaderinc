// Same-size cells on the four corners of each layer, in mesh space.
// Green and alpha store opposing directions of direct sunlight.
uniform sampler3D radiance : filter_linear, repeat_disable;
vec4 ridge_light(vec3 p,float index){
	vec3 dims=vec3(80.,104.,80.);
	vec3 block=vec3(mod(index,2.),mod(floor(index*.5),2.),floor(index*.25));
	vec3 cell=(p+vec3(2.5,2.8125,2.5))*16.;
	vec3 uvw=(block*dims+clamp(cell,vec3(.51),dims-.51))/(2.*dims);
	return textureLod(radiance,uvw,.0);
}
const vec3 RIDGE_SUN=vec3(-.46,.746,.48);
float ridge_day(vec4 sample_light,vec4 placement){
	// Project the world sun onto this model's local +X axis. The
	// reflection is applied after yaw, exactly as in the vertex pass.
	vec2 local_right=vec2(placement.z*placement.x,-placement.y);
	float from_right=dot(local_right,RIDGE_SUN.xz);
	return mix(sample_light.g,sample_light.a,smoothstep(-.21,.21,from_right));
}
