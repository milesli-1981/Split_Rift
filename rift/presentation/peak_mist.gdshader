shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
// A distant bank behind the pine, and a second, low bank in front of the
// cliff. Painted in view space. The negative space over the swords stays open.
instance uniform vec4 air=vec4(0.);
instance uniform vec4 tide=vec4(0.);
float hash(vec2 p){
	vec3 v=fract(p.xyx*vec3(.1231,.1013,.1397));
	v+=dot(v,v.yzx+39.31);
	return fract((v.x+v.y)*v.z);
}
float n(vec2 p){
	vec2 b=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(b),hash(b+vec2(1.,0.)),f.x),mix(hash(b+vec2(0.,1.)),hash(b+vec2(1.)),f.x),f.y);
}
float vapor(vec2 p){
	return .56*n(p)+.28*n(p*2.12)+.13*n(p*4.41)+.06*n(p*9.12);
}
float band(float v,float w){
	float f=.004+.47*min(fwidth(v),.026);
	return 1.-smoothstep(w-f,w+f,abs(v));
}
void fragment(){
	vec2 p=(UV-.5)*vec2(3.56,-2.67);
	float t=air.x;
	float lift=air.y;
	float kick=air.z;
	float front=air.w;
	float quality=tide.x;
	float birth=tide.y;
	float away=tide.z;
	float scatter=tide.w;
	float f=vapor(vec2(2.62*p.x+.43*t,4.7*p.y-.25*t));
	float w=vapor(p*vec2(4.71,7.9)+vec2(.36*t,.18*t)+f);
	float light=.32+.37*lift+.39*kick;
	vec3 shade=vec3(.006,.036,.069);
	vec3 jade=vec3(.104,.356,.338);
	vec3 ivory=vec3(.96,.943,.743);
	vec3 c=vec3(.0);
	float alpha=.0;
	float cut=(1.-smoothstep(1.34,1.77,abs(p.x)))*(1.-smoothstep(1.03,1.32,abs(p.y)));
	if(front<.5) {
		// Soft, asymmetrical backlight. The edge breaks into horizontal
		// drifting cloud strips instead of a permanent circular reticle.
		vec2 q=(p-vec2(-.056,.084))*vec2(.807,.93);
		float r=length(q)+.15*(f-.48);
		float base=1.-smoothstep(.421,1.18,r);
		float high=1.-smoothstep(.15,.98,length(p-vec2(.135,.474))+.113*(w-.5));
		float haze=high*(.53+.47*f);
		c=mix(shade,jade,.044+.23*f+light*.19);
		c+=vec3(.127,.166,.147)*haze;
		c+=vec3(.043,.051,.034)*haze*haze;
		float cloud=1.-smoothstep(.58,1.16,r+.29*(w-.54));
		alpha=base*.77+cloud*.163;
		c+=vec3(.069,.116,.106)*kick*cloud*quality;
	}
	// In profile one bank crosses the rocky point, another splits around
	// the near ledge. The empty gap in the middle shows the falling rock.
	float x=p.x;
	float y=p.y+.516+.068*cos(x*3.74+.78*t)+.047*x;
	y+=.147*(f-.51)+.075*(w-.5)+.146*(1.-birth)+.08*kick;
	y+=front*(.107-.26*x);
	float bank=abs(y)-.178*w-.058*f;
	float strength=1.-smoothstep(.0,1.48+.21*f,abs(x+.088));
	float body=(1.-smoothstep(-.21,.143,bank))*strength;
	float crest=band(y-.119*w-.049*f,.002+.004*f)*strength;
	float streaks=band(y-.158-.076*f-.021*sin(6.*x+t),.009)*smoothstep(.19,.79,w)*strength;
	float rain=(.37+.63*f)*(1.-smoothstep(.02,.41,abs(y)))*strength;
	float veil=body+.32*rain+.25*(crest*.32+streaks*.48);
	vec3 silk=mix(jade,ivory,.19+.37*f+.38*smoothstep(-.16,.13,y));
	silk+=vec3(.32,.35,.27)*(crest+streaks)*quality;
	float k=clamp(veil*(.72+.22*kick+.41*away),.0,1.);
	if(front>1.5){
		// The broken peak leaves only two drifting streamers of mist.
		float h=kick;
		float z=abs(p.y+.063*sin(p.x*5.+t)-.14*p.x+.41*(w-.5)+.052);
		float spray=1.-smoothstep(.0,.29+.36*w,abs(z-.157*h));
		float split=abs(abs(x+.358*h)-.845*h);
		float lip=1.-smoothstep(.0,.046,abs(z-.209*h-.12*w));
		silk+=vec3(.72,.619,.413)*lip*quality;
		k=clamp((spray+.33*lip+.61*rain)*(1.-smoothstep(.16,.92,split))*(.27+.81*w),.0,1.);
	}
	c=mix(c,silk*.62,front>.5?1.:k);
	alpha=max(alpha,k);
	if(front>.5) {
		alpha*=front>1.5?.96:.413+.471*smoothstep(.013,.43,abs(x));
		// A few needles dislodged at each release, following the wind.
		float flecks=.0;
		for(int i=0;i<9;i++){
			float j=float(i);
			float u=fract(t*.54+.618*j);
			vec2 d=p-vec2(1.09*sin(j*6.82)-.62*u+.17*sin(5.*u+j),.728+.227*cos(j*2.79)-1.6*u);
			float a=5.*t+34.5*j;
			d=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*d;
			float leaf=length(d*vec2(1.,2.4));
			flecks+=(1.-smoothstep(.009,.028,leaf))*smoothstep(.03,.23,u)*(1.-smoothstep(.62,.95,u));
		}
		c=mix(c,vec3(1.56,.753,.165),min(1.,flecks));
		alpha=max(alpha,flecks*quality);
	}
	ALBEDO=c;
	ALPHA=clamp(alpha*cut*scatter,0.,1.);
}
