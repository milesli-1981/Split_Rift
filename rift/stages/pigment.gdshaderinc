float grain_id(vec2 cell){
	vec3 p=fract(cell.xyx*.1031);
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float brush(vec2 v){
	vec2 i=floor(v);
	vec2 f=fract(v);
	f=f*f*(3.-2.*f);
	return mix(mix(grain_id(i),grain_id(i+vec2(1,0)),f.x),
		mix(grain_id(i+vec2(0,1)),grain_id(i+vec2(1)),f.x),f.y);
}
