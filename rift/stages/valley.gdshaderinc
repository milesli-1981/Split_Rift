// The moving texture and the wake share the metric of Terrain.make().
// Arc distance is used for UVs, projected position for a raised object.
float bank_center(float row,vec4 view,vec4 bend){
	float d=view.x-row;
	float axis=130.*sin(d*.0046+bend.z)+39.*sin(d*.0079+bend.z*1.81);
	return axis*view.w+bend.w;
}
vec2 project_valley(vec2 p,vec4 view,vec4 bend,vec2 section){
	float row=p.y+view.x;
	float x=p.x+bank_center(row,view,bend);
	float a=max(abs(x)-section.x,0.)/section.y;
	float h=.70710678*section.y*(1.-cos(a));
	x=sign(x)*(min(abs(x),section.x)+section.y*sin(a));
	float b=sqrt(2.-bend.y*bend.y);
	float zoom=view.z/max(.29,1.-(row*b+h*bend.y)*view.z*bend.x);
	return vec2(400.,510.)+vec2(x,bend.y*row-b*h)*zoom;
}
// River.texture stores one pair of shores per two survey units.
vec3 shores(sampler2D banks,float y){
	float period=2.*float(textureSize(banks,0).y);
	return textureLod(banks,vec2(.5,-y/period),0.).xyz;
}
float in_river(vec3 edges,float x){
	return edges.z*smoothstep(edges.x,edges.x+18.,x)*(1.-smoothstep(edges.y-19.,edges.y,x));
}
