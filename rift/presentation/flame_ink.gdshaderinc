// Shared by the short, hot sheet and the much cooler flight history.
// The five gradients are in scene linear colour. Only the hottest
// filaments reach white, so the hue remains visible against a bright sky.
struct Kiln {
	vec3 coal;
	vec3 edge;
	vec3 fire;
	vec3 bright;
	vec3 white;
};

Kiln flame_ink(float family, float rank) {
	if (family < .5) {
		return Kiln(vec3(.189,.005,.001),vec3(1.04,.036,.003),vec3(1.56,.218,.006),
			vec3(1.88,.718,.045),vec3(2.22,1.64,.724));
	}
	if (family < 1.5) {
		return Kiln(vec3(.064,.003,.169),vec3(.291,.015,.908),vec3(.889,.047,1.102),
			vec3(1.67,.319,.673),vec3(2.11,1.393,.885));
	}
	if (family > 2.5) {
		return Kiln(vec3(.18,.001,.018),vec3(.784,.001,.023),vec3(1.46,.043,.045),
			vec3(1.88,.302,.101),vec3(2.27,1.34,.691));
	}
	if (rank < 1.5) {
		return Kiln(vec3(.002,.082,.067),vec3(.001,.457,.204),vec3(.034,.948,.146),
			vec3(.53,1.24,.177),vec3(1.66,1.94,.796));
	}
	if (rank < 2.5) {
		return Kiln(vec3(.197,.033,.002),vec3(.93,.218,.004),vec3(1.51,.53,.006),
			vec3(1.79,.972,.058),vec3(2.24,1.82,.721));
	}
	return Kiln(vec3(.002,.042,.123),vec3(.003,.384,.539),vec3(.012,.991,.843),
		vec3(.32,1.283,1.468),vec3(1.589,2.039,1.992));
}

float speck(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float eddy(vec2 p) {
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(speck(i),speck(i+vec2(1.,0.)),f.x),
		mix(speck(i+vec2(0.,1.)),speck(i+vec2(1.)),f.x),f.y)-.5;
}

// Separate widths make the broad swaths of fire survive at game scale.
vec3 glaze(Kiln k, float h) {
	vec3 pigment=mix(k.coal,k.edge,smoothstep(-.15,.105,h));
	pigment=mix(pigment,k.fire,smoothstep(.123,.293,h));
	pigment=mix(pigment,k.bright,smoothstep(.342,.54,h));
	return mix(pigment,k.white,smoothstep(.584,.834,h));
}
