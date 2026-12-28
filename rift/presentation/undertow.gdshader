shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
// x = clock, y = intensity, z = paper parasol or quiet undertow, w = restraint
instance uniform vec4 hour=vec4(0.);
float hash(vec2 p) {
	vec3 s=fract(p.xyx*.1031);
	s+=dot(s,s.yxz+33.33);
	return fract((s.x+s.y)*s.z);
}
float fb(vec2 p){
	vec2 i=floor(p),u=fract(p);
	u=u*u*(3.-2.*u);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),u.x),u.y);
}
float smoke(vec2 p){return fb(p)*.52+fb(p*2.22)*.269+fb(p*4.39)*.145+fb(p*9.96)*.066;}
float aa(float v,float w){float f=.002+.57*fwidth(v);return 1.-smoothstep(w-f,w+f,abs(v));}
void fragment(){
	float t=hour.x;
	float laid=hour.z;
	float strength=hour.y;
	vec2 p=UV*2.-1.;
	float a=atan(p.y,p.x+.00001);
	float r=length(p);
	float h=smoke(p*vec2(4.,6.7)+vec2(.32*t,.16*t));
	float d=smoke(p*vec2(6.,9.)-vec2(.13*t,t*.47)+h);
	float water=mix(r,r+.069*(h-.5)+.018*(d-.5),.8);
	float sweep=t*(.206+.22*laid);
	float wind=mix(.14,.48,laid);
	float pool=smoothstep(.035,.27,water)*(1.-smoothstep(.459,.945,water));
	float soot=1.-smoothstep(.3,.95,r+.37*(d-.5));
	float black=clamp((.64+.21*d)*soot+.46*pool,.0,1.);
	float vein=0.;
	float luster=0.;
	for(int k=0;k<3;k++){
		float x=fract(sweep+float(k)/3.);
		float v=water-(.082+.807*x);
		float rim=(1.-smoothstep(.43,.999,x))*smoothstep(.0,.32,x);
		float roll=sin(a+float(k)*1.42+t*.51);
		float z=smoothstep(.14,.66,h+.27*roll);
		vein+=aa(v,.0061+.0048*d)*rim*z;
		luster+=(exp2(-abs(v)*66.)+.49*aa(v-.025,.002))*rim*z;
	}
	// Fine vermilion threads float clear of each other and curl back into the ink.
	float thread=.0;
	float gold=.0;
	for(int j=0;j<3;j++){
		float k=float(j);
		float angle=a+.73*t*(.58+.24*k)+2.03*k;
		float v=r-(.498+.053*k+.047*sin(angle*3.+k)+.093*cos(angle*2.-t*.71));
		float w=.0024+.003*(.5+.5*sin(angle*2.+.6));
		float q=smoothstep(-.79,.69,sin(angle*2.-1.66*k)+.57*(d-.5));
		thread+=(aa(v,w)+.136*exp2(-abs(v)*68.))*q;
		gold+=aa(v,w*.49)*smoothstep(.826,.969,sin(angle*3.))*q;
	}
	float shine=(.25+.354*laid)*(.46+.54*strength);
	float scarlet=pool*(.13+.97*smoothstep(.43,.81,h)*smoothstep(.34,.77,d));
	vec3 blood=vec3(.44,.003,.023);
	vec3 ink=vec3(.006,.002,.014)+vec3(.029,.026,.094)*h;
	vec3 col=ink+blood*scarlet*shine;
	col+=vec3(.737,.007,.037)*vein+vec3(.211,.007,.036)*luster;
	col+=shine*(vec3(.962,.013,.041)*thread+vec3(1.1,.559,.218)*gold);
	float alpha=max(.87*black,max(luster,vein)+shine*thread);
	// The paper tilts above the field. Show the actual round reach as
	// a few broken brush strokes of light on the water underneath it.
	if(laid>.5){
		vec2 reach=p*vec2(4.89,3.98)/(2.*1.13);
		float radial=length(reach)-1.;
		float curl=atan(reach.y,reach.x+.00001);
		float wet=smoothstep(-.42,.66,sin(curl*4.+t*1.8+.51*h)+.36*cos(9.*curl-.65*t));
		float wake=aa(radial,.009)*(.17+.83*wet);
		float mist=exp2(-abs(radial)*38.)*wet;
		col+=vec3(.574,.066,.103)*wake+vec3(.212,.022,.046)*mist;
		alpha=max(alpha,.93*wake+.28*mist);
	}
	ALBEDO=col*(1.-.26*hour.w);
	ALPHA=clamp(alpha,.0,1.)*(1.-smoothstep(.82,.999,r))*strength;
}
