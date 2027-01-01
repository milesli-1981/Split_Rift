shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_opaque;
instance uniform vec4 polish; // seconds, charge, spark, aperture
instance uniform vec4 compass; // reflected normal, reserved, is master
float rise(float d,float w){return 1.-smoothstep(.0,w,abs(d));}
vec2 turn(vec2 p,float a){return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p;}
float billow(vec2 q,float phase){
	float bank=q.y+.038*sin(q.x*6.+phase)+.022*sin(q.x*16.-phase)+.026*cos(q.x*3.);
	return smoothstep(-.09,.025,bank)*(1.-smoothstep(.03,.17,bank));
}
void fragment(){
	vec2 p=(UV-.5)*2.;
	float d=length(p);
	if(d>1.)discard;
	float t=polish.x;
	float w=polish.y;
	float spark=polish.z;
	float master=compass.w;
	float a=atan(p.y,p.x+.0001);
	float h=sin(t*1.31)*.14;
	vec3 gold=vec3(1.,.57,.176);
	vec3 moon=vec3(.89,1.,.94);
	vec3 backing=vec3(.026,.10,.095);
	vec2 q=turn(p,h);
	// Tarnished vermilion bronze turns to shallow reflected sky.
	float tile=.5+.5*sin(9.*a+27.*d);
	vec3 col=mix(vec3(.051,.116,.09),vec3(.35,.13,.028),.5+.36*cos(a*2.)+.11*tile);
	col+=gold*(rise(d-.54,.032)+rise(d-.28-.15*cos(6.*a),.033))*.63;
	float axis=dot(p,normalize(compass.xy+vec2(.00001)));
	vec2 sky=q*(.95+.07*d)+.08*compass.xy;
	vec3 water=mix(vec3(.006,.024,.055),vec3(.055,.37,.44),clamp(.52-sky.y*.65,.0,1.));
	water+=vec3(.17,.28,.33)*billow(sky+vec2(t*.082,.052),2.);
	water+=vec3(.24,.39,.34)*billow(sky+vec2(-t*.041,-.135),-1.);
	float sun=length(sky+vec2(.146,.207));
	water+=moon*(1.-smoothstep(.153,.184,sun))*.59;
	water+=vec3(.25,.62,.72)*exp2(-4.*sun);
	water+=moon*rise(q.x+q.y*.71+.337*sin(t*2.05),.107)*(.18+.41*w);
	water+=vec3(.21,.75,.74)*rise(d-.665,.066)*(.52+sin(a*1.6+t)*.19);
	water=mix(water,vec3(.73,.211,.028),w*.52);
	water+=gold*(w*.74*rise(axis-.56,.11)+.28*spark+master*.08);
	float open=smoothstep(-.18,.16,polish.w+axis*.11);
	col=mix(col,water,open);
	if(d>.72){
		float theta=a+.03*t;
		float ornament=rise(d-.827-.043*sin(theta*12.),.021)+rise(d-.811+.033*cos(theta*12.),.018);
		float dots=rise(d-.828,.036)*smoothstep(.76,.996,cos(12.*theta));
		col=backing*.55+gold*(.17+ornament*.68+dots*.62+.11*cos(theta*3.));
		col+=gold*rise(d-.731,.039)*1.25;
		col+=gold*(rise(d-.924,.022)+rise(d-.95,.016))*.93;
	}
	col+=moon*spark*exp2(-d*3.)*.55;
	ALBEDO=col;
}
