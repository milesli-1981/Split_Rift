// The same four colour masks are used on the translucent paper and the mist.
// RGB hold red silk, gold pins, and India ink. Alpha is the silhouette.
uniform sampler2D cutouts : filter_linear_mipmap,repeat_disable;
instance uniform vec4 candle=vec4(0.0);
instance uniform vec4 guest=vec4(0.0);
instance uniform vec4 lantern_light=vec4(0.0);
float soot(vec2 p){
	vec3 a=fract(p.xyx*vec3(.1031,.107,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float stains(vec2 p){
	vec2 k=floor(p);
	vec2 u=fract(p); u=u*u*(3.-2.*u);
	return mix(mix(soot(k),soot(k+vec2(1.,0.)),u.x),
		mix(soot(k+vec2(0.,1.)),soot(k+1.),u.x),u.y);
}
vec4 widow(vec2 q){
	vec2 fade=smoothstep(vec2(.0),vec2(.018,.054),min(q,1.-q));
	return texture(cutouts,vec2(clamp(q.x,.003,.496*2.)*.5,q.y))*fade.x*fade.y;
}
float imprint(vec2 q){
	vec2 fade=smoothstep(vec2(.0),vec2(.04,.1),min(q,1.-q));
	return texture(cutouts,vec2(.5+.25*clamp(q.x,.028,.972),q.y)).a*fade.x*fade.y;
}
float wedding(vec2 q){
	vec2 fade=smoothstep(vec2(.0),vec2(.04),min(q,1.-q));
	return texture(cutouts,vec2(.77+.209*clamp(q.x,.0,1.),.22+.46*clamp(q.y,.0,1.))).a*fade.x*fade.y;
}
mat2 turn(float a){
	float s=sin(a);float c=cos(a);
	return mat2(vec2(c,-s),vec2(s,c));
}
