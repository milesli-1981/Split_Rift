// Logical X, survey distance and height in the same units as Course.space.
// The camera travels along the view ray. All three axes stay rigid as
// the pitch changes. Carry homogeneous w through to rasterisation.
vec3 sight(vec3 at,vec4 optics){
	float w=1.-optics.z*optics.w*dot(at.yz,optics.yx);
	return vec3(optics.z*vec2(at.x,at.y*optics.x-at.z*optics.y),w);
}
// Intersect the same ray with a lower horizontal stratum. This is the
// exact inverse of sight on that plane, including at the upper corners.
vec2 below_plane(vec2 delta,float h,vec4 optics){
	float slope=optics.x+delta.y*optics.y*optics.w;
	return vec2(delta.x*(optics.x/optics.z-2.*h*optics.w),
		delta.y/optics.z+h*(optics.y-delta.y*optics.x*optics.w))/max(.001,slope);
}
vec4 lane_point(vec3 ray,float side,float layer){
	vec3 v=ray.z*vec3(-4.+8.*side,layer,layer+.848528137);
	return vec4(v+vec3(ray.x*.01,0.,ray.y*.01414213562),ray.z);
}
// Increasing height corresponds to decreasing distance on any one view
// ray. Reserve the front of the orthographic playfield for combat.
float street_depth(float h){
	return -6.94+h*.0176;
}
