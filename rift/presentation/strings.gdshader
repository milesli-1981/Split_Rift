shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
instance uniform vec4 song=vec4(0.);
// Crossed string mask, branch side, time after touch, lane x.
instance uniform vec4 resonance=vec4(0.);
float stroke(float v,float width){
	float f=.002+.58*fwidth(v);
	return 1.-smoothstep(width-f,width+f,abs(v));
}
void fragment(){
	float t=song.x;
	float note=song.y;
	float x=(UV.x-.5)*2.25;
	float bank=resonance.w+x*song.z;
	if(bank<0. || bank>8.)discard;
	float y=UV.y*1.98-.4;
	float s=abs(x);
	float warm=step(.5,resonance.x);
	float joined=step(2.5,resonance.x);
	float cyan=step(1.5,resonance.x)-joined;
	float wing=abs(resonance.y);
	float age=resonance.z;
	float touch=warm*exp2(-age*9.);
	// Curve in the same world units as the collision surface.
	float v=y-.11*x*x*song.z*song.z;
	float taper=1.-smoothstep(.83,1.014,s);
	float fret=sin(x*13.47+note*4.01-t*14.);
	float line=0.;
	float mist=0.;
	for(int j=0;j<5;j++){
		float k=float(j);
		float a=(.8+.2*fret)*max(.0,1.-.166*k)*(.42+.58*taper);
		float gap=v-(.075+.024*warm-.019*wing)*k+.024*k*sin(t*7.47+x*(5.43+.6*k)+k*1.45);
		a*=mix(1.,.93-.10*k,wing);
		line+=a*stroke(gap,.004+(.015+.006*warm)*max(.0,1.-k*.24));
		mist+=a*exp2(-abs(gap)*12.)*.49;
	}
	float tremolo=pow(max(.0,cos(16.*x-9.*t))*.91,22.)*exp2(-abs(v)*24.);
	float fire=exp2(-abs(v)*24.);
	vec3 glow=mix(vec3(.57,.238,.82),vec3(.17,.65,.84),.23*note);
	glow=mix(glow,vec3(1.06,.481,.092),warm);
	glow=mix(glow,vec3(.17,.54,.87),cyan);
	glow=mix(glow,mix(vec3(.116,.838,.75),vec3(.14,.68,.87),wing),joined);
	vec3 silk=mix(vec3(.97,.779,.98),vec3(1.18,.97,.57),warm);
	silk=mix(silk,vec3(.71,.94,1.12),cyan);
	silk=mix(silk,vec3(.92,1.15,1.),joined);
	// A bright thread unspools to both ends, separating into two
	// softer side crests. The leading strand stays on the hit curve.
	float run=warm*exp2(-14.*abs(s-5.8*age))*exp2(-12.*abs(v));
	float tip=warm*exp2(-24.*length(vec2((s-.84),v-.023)));
	float back=exp2(-abs(v-.17)*6.)*(.11+.13*touch)*warm;
	vec3 q=glow*(.71*mist+.38*fire+back)+silk*(line+.24*touch*fire)
		+vec3(1.18,.95,.53)*(tremolo+.7*run+.47*tip);
	q*=1.-.18*warm-.08*wing;
	ALBEDO=q*(1.-.39*song.w);
	ALPHA=taper*min(1.,line+fire+mist+back+tip+run)*smoothstep(0.,.065,min(bank,8.-bank));
}
