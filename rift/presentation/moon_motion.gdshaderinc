// Swallow Moon: all poses are a function of the battle clock.
// moon = seconds, launch, hit, quality. pose = inhale, leap, release, blink.
instance uniform vec4 moon=vec4(0.,0.,0.,1.);
instance uniform vec4 pose=vec4(0.);
// tap, sweeping turn, two-paw plunge, breath after the third strike.
instance uniform vec4 beat=vec4(1.,0.,0.,0.);
varying vec3 strand;
varying vec3 rest;
varying vec3 dye;
vec2 turn2(vec2 p,float a){
	float c=cos(a),s=sin(a);
	return vec2(c*p.x-s*p.y,s*p.x+c*p.y);
}
vec3 joint(float x,float y,float z){
	return vec3(x-711.,410.-y,z)/482.;
}
void curl(inout vec3 v,inout vec3 n,vec3 axis,float a){
	v.xy=turn2(v.xy-axis.xy,a)+axis.xy;
	n.xy=turn2(n.xy,a);
}
void nod(inout vec3 v,inout vec3 n,vec3 axis,float a){
	v.yz=turn2(v.yz-axis.yz,a)+axis.yz;
	n.yz=turn2(n.yz,a);
}
void look(inout vec3 v,inout vec3 n,vec3 axis,float a){
	v.xz=turn2(v.xz-axis.xz,a)+axis.xz;
	n.xz=turn2(n.xz,a);
}

float hash21(vec2 p){
	vec3 f=fract(p.xyx*vec3(.1031,.1030,.0973));
	f+=dot(f,f.yzx+33.33);
	return fract((f.x+f.y)*f.z);
}
float noise21(vec2 p){
	vec2 i=floor(p);
	vec2 a=fract(p);
	a*=a*(3.-2.*a);
	return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),a.x),
		mix(hash21(i+vec2(0.,1.)),hash21(i+1.),a.x),a.y);
}

// Small broken strokes follow the coat in bind space. The fine pass
// vanishes before it can alias at split-screen or phone scale.
float fur_grain(vec2 p,float k){
	vec2 d=p-vec2(548.,248.);
	float x=d.x-.15*d.y;
	float h=d.y;
	if(k==5.){
		// Sweep out towards the cheeks and down the nasal bridge.
		x+=.43*d.y*smoothstep(236.,290.,p.y)*sign(x);
		x*=1.-.0022*max(.0,225.-p.y);
		float wing=smoothstep(23.,81.,abs(d.x));
		x=mix(x,d.y+.48*abs(d.x)+9.*sin(.034*d.x),wing);
		h=mix(h,d.x,wing);
	}else if(k==1. || k==2.){
		x=p.x+.56*p.y+13.*sin(.031*p.y);
	}else if(k==7. || k==8.){
		x=p.x+(k==7.?-.14:.54)*p.y;
	}else if(k<5.){
		x=p.y-.27*p.x+27.*sin(.019*p.x+.003*p.y);
		h=p.x;
	}
	x+=1.7*sin(h*.069+p.x*.047)+.54*sin(h*.253-x*.17);
	float scale=fwidth(x);
	float broad=noise21(vec2(x*.20,h*.037))-.5;
	float fine=noise21(vec2(x*.61,h*.068))-.5;
	return .40*broad*(1.-smoothstep(2.5,8.,scale))+
		.79*fine*(1.-smoothstep(.83,3.58,scale));
}
// Long tapered, slightly broken fibres. Their direction is part of the mesh
// so that gestures and the return motion never slide through the pigment.
float bristle(vec2 uv,float seed){
	float u=uv.x;
	float v=uv.y;
	float hair=u+.013*sin(11.7*v+14.*u+seed)+.005*sin(23.95*v-33.*u+seed*3.);
	float fade=1.-smoothstep(.014,.135,fwidth(u));
	float t=noise21(vec2(19.*hair,7.*v+seed))-.5;
	float b=noise21(vec2(53.*hair+4.57,11.*v))-.5;
	float c=noise21(vec2(118.*hair+8.,15.*v+seed))-.5;
	return fade*(.125*t+.17*b+.29*c);
}

// Break long washes into wisps, from broad changes in direction to
// individual hairs. Two texture coordinates follow the moving lock.
vec2 fibres(vec2 uv,float t,float seed){
	float u=mod(uv.x,2.);
	float f=uv.y-2.;
	float key=floor(uv.x*.5)*3.16+seed;
	float s=sin(f*8.1+key+u*4.19+t*.51);
	float d=u+.071*s+.026*cos(17.4*f+key*1.7-u*5.61+t*.67);
	float a=noise21(vec2(d*6.15+key,3.47*f));
	float b=noise21(vec2(d*14.6+key,5.56*f+1.24));
	float c=noise21(vec2(d*38.7+key,9.1*f+key));
	float h=noise21(vec2(d*93.2+key,13.8*f));
	float fuzz=1.-smoothstep(.013,.15,fwidth(u));
	float lint=.45*a+.31*b+.15*mix(.5,c,fuzz)+.09*mix(.5,h,fuzz);
	float tip=1.-smoothstep(.61,.993,f+.37*(.47-lint));
	float edge=abs(u-.5)*2.;
	float width=1.-smoothstep(.076,.98,edge+.56*(.52-lint));
	float opacity=smoothstep(.017,.42,f)*tip*width*(.32+.68*smoothstep(.34,.71,lint));
	return vec2(lint,opacity);
}
