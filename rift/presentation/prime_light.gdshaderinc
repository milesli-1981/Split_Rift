// Direct and reflected gold light in the private perspective stage.
// All distances are in stage units. The blade is a moving line light.
uniform vec4 grip;    // xyz hilt, w age
uniform vec4 point;   // xyz tip, w reduced effects
float bell(float d,float w){
	return exp2(-d*d/(w*w));
}
float fleck(vec2 p){
	vec3 q=fract(p.xyx*vec3(.13731,.1611,.1671));
	q+=dot(q,q.yxz+19.19);
	return fract((q.x+q.y)*q.z);
}
float ink(vec2 p){
	vec2 q=floor(p),a=fract(p);
	a=a*a*(3.-2.*a);
	return mix(mix(fleck(q),fleck(q+vec2(1.,0.)),a.x),mix(fleck(q+vec2(0.,1.)),fleck(q+1.),a.x),a.y);
}
vec3 gild(vec3 col,vec3 surf,vec3 eye,vec3 pos,float shine,float edge) {
	vec3 n=normalize(surf);
	if(dot(n,eye)<0.)n=-n;
	vec3 sun=normalize(vec3(-.563,.66,.47));
	vec3 sky=vec3(.32,.174,.083);
	vec3 back=normalize(vec3(.733,.23,-.61));
	float key=max(dot(n,sun),0.);
	float warm=.61*smoothstep(-.27,.74,dot(n,sun))+.39*key;
	float cool=max(0.,dot(n,back));
	float rim=pow(1.-clamp(dot(eye,n),0.,1.),3.);
	float gloss=pow(max(.0,dot(n,normalize(eye+sun))),12.);
	vec3 ray=point.xyz-grip.xyz;
	float u=clamp(dot(pos-grip.xyz,ray)/max(1.,dot(ray,ray)),.142,1.);
	vec3 lamp=grip.xyz+ray*u-pos;
	float charge=bell(grip.w-.63,.127);
	float cut=bell(grip.w-.872,.089);
	float energy=(.286+.536*charge+.666*cut)*(1.-.45*point.w);
	float glow=(max(.0,dot(n,normalize(lamp)))+.19)*energy*bell(length(lamp),213.);
	vec3 gilt=vec3(1.48,.701,.158);
	vec3 core=vec3(1.43,1.084,.576);
	vec3 lit=col*(sky+warm*vec3(1.19,1.098,.914)+cool*gilt*.63);
	lit+=gilt*(.052+col*1.16)*glow;
	lit+=shine*(gilt*gloss*.27+core*pow(gloss,6.)*.616);
	lit+=edge*(pow(cool,2.)*.57+rim*(.468+.41*key))*gilt;
	lit+=core*rim*rim*.73*edge;
	return lit;
}
