// Superimpose hand-painted pigments on actual directional shadows. Emission
// carries the cool sky and warm edge light, independently of the shadow map.
uniform vec3 uplight = vec3(.0);
varying float lustre;
varying vec3 specular_tint;
float gilt(vec3 base){
	return smoothstep(.06,.41,base.r)*smoothstep(.038,.23,base.g)*smoothstep(.014,.28,base.g-base.b);
}
// Scatter the light of the sword, cloud or brass dial onto the lower
// planes of the costume. Leave the headdress and nearby props untouched.
vec3 bounce_light(float height,vec3 normal,vec3 pigment) {
	float falloff=1.-smoothstep(.01,.92,height);
	float down=clamp(.43-.54*normal.y+.17*normal.x,.0,1.);
	return uplight*falloff*falloff*(.165+down)*(.32+pigment*1.21);
}
vec3 indirect(vec3 base,vec3 n,vec3 eye,float rim,float weave){
	float gold=gilt(base);
	float sky=smoothstep(-.86,.85,n.y);
	float counter=dot(n,normalize(vec3(.72,.4,-.64)));
	float edge=pow(1.-clamp(abs(dot(eye,n)),.0,1.),2.22);
	vec3 fill=mix(vec3(.182,.111,.094),vec3(.257,.36,.537),sky);
	// Deep pigments keep their hue, even on the dark side of a sleeve.
	vec3 col=base*fill;
	float lit=smoothstep(-.05,.77,counter);
	col+=base*vec3(.29,.224,.17)*lit*lit;
	vec3 edge_tint=mix(vec3(.94,.68,.48),vec3(.97,.46,.31),weave);
	col+=edge_tint*edge*(.128+.56*gold+.125*weave)*lit;
	col+=rim*vec3(.052,.081,.123)*smoothstep(.0,1.0,-n.x)*sky;
	return col;
}

void light(){
	float cos_incidence=dot(NORMAL,LIGHT);
	float wrap=smoothstep(-.21,.82,cos_incidence);
	float plane=mix(wrap,max(.0,cos_incidence),.43);
	float band=.81*plane+.19*smoothstep(.055,.36,cos_incidence);
	vec3 key=LIGHT_COLOR*(ATTENUATION/PI);
	DIFFUSE_LIGHT+=band*key;
	vec3 h=normalize(LIGHT+VIEW);
	float d=max(.0,dot(h,NORMAL));
	float glossy=pow(d,14.)*.026+pow(d,66.)*.048;
	float fibre=pow(d,9.)*.032;
	SPECULAR_LIGHT+=key*specular_tint*mix(fibre,glossy,lustre)*plane;
}
