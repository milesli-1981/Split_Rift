shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D page : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D sea : source_color, filter_linear, repeat_disable;
uniform int kind;
instance uniform vec2 moon_at;
instance uniform vec4 hand;    // absolute time, performer, warning, after
instance uniform vec4 tint;    // presence, two note envelopes, quiet mode
instance uniform vec4 ferry;   // string centre in lane space, roll, local scale
instance uniform vec4 source;  // live fingertip, bore foot
const vec3 GOLD=vec3(1.061,.614,.196);
const vec3 IVORY=vec3(1.11,.936,.707);
const vec3 INK=vec3(.033,.027,.087);
const vec3 JADE=vec3(.165,.599,.708);
const vec2 SHEET=vec2(1774.,887.);

vec3 painting(vec2 xy){
	return textureLod(page,clamp(xy/SHEET,vec2(.002),vec2(.998)),.22).rgb;
}
float trace(float d,float w){
	float aa=max(.393,.59*fwidth(d));
	return 1.-smoothstep(w-aa,w+aa,abs(d));
}
float band(float value,float a,float b,float width){
	return smoothstep(a-width,a,value)*(1.-smoothstep(b,b+width,value));
}
float hash(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1231,.103,.13787));
	q+=dot(q,q.yzx+21.483);
	return fract((q.x+q.y)*q.z);
}
float soft(vec2 p){
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	p=floor(p);
	return mix(mix(hash(p),hash(p+vec2(1.,.0)),f.x),mix(hash(p+vec2(.0,1.)),hash(p+1.),f.x),f.y);
}
vec2 aboard(vec2 p,float roll){
	vec2 v=(p-ferry.xy)/ferry.w;
	return mat2(vec2(cos(roll),sin(roll)),vec2(-sin(roll),cos(roll)))*v;
}
// Let the live flight course show through. A little reflected moonlight
// and river mist ground the boat. There is no second painted skyline.
vec4 sky(vec2 xy,float t){
	vec2 v=aboard(xy,ferry.z);
	float n=soft(v*vec2(.017,.041)+vec2(.19*t,.0));
	float bank=soft(vec2(v.x*.029+.41*t,v.y*.126-.18*t));
	float wisps=exp2(-abs(v.y-77.+23.*(n-.5)+13.*(bank-.5))*.021);
	float fall=1.-smoothstep(113.,228.,abs(v.x));
	float shade=1.-smoothstep(.43,1.1,length((v-vec2(-24.,-33.))/vec2(222.,211.)));
	vec3 water=texture(sea,vec2(.46+.0011*v.x+.003*t,.711+.0015*(v.y-73.))).rgb;
	vec3 col=mix(vec3(.051,.036,.102),water*.82+JADE*.067,wisps);
	// Broken reflections stay beneath the moon as the boat passes through.
	vec2 d=xy-moon_at;
	float ripple=soft(vec2(d.x*.042+.31*t,d.y*.48-.73*t));
	float wake=smoothstep(43.,74.,d.y)*(1.-smoothstep(107.,147.,d.y));
	float edge=abs(d.x+16.*(bank-.5)+9.*(ripple-.5));
	float path=wake*exp2(-edge*.053);
	float light=path*(.11+.54*smoothstep(.48,.83,ripple))*(.78+.22*tint.y);
	float fog=(shade*.422+wisps*fall*(.153+.236*bank))*smoothstep(3.,23.,xy.x);
	return vec4(mix(col,IVORY,light),max(fog,light));
}

vec4 timber(vec2 d){
	// Shape the near rail of the painted skiff around its deck.
	// Both chair legs and the musician's shoes bear on this same plane.
	float x=d.x/.269+708.;
	float y=d.y/.175+398.;
	float side=smoothstep(1.,4.,x)*(1.-smoothstep(1477.,1489.,x));
	float prow=smoothstep(1280.,1470.,x);
	float p=(x-517.)*.001;
	float curve=762.-p*p*(x<517.?234.:133.)-57.*prow;
	float stem=861.-146.*pow(smoothstep(1211.,1508.,x),2.)-65.*prow;
	float edge=smoothstep(curve-1.,curve+6.,y)*(1.-smoothstep(stem-15.,stem+5.,y));
	float cap=step(1231.,x)*smoothstep(584.,596.,y)*(1.-smoothstep(644.,656.,y))*smoothstep(1398.,1472.,x);
	vec3 oak=painting(vec2(x,y));
	oak=mix(oak,painting(vec2(x+148.,y-4.)),band(x,493.,550.,12.));
	vec3 col=mix(vec3(.045,.023,.023),oak,edge);
	float footboard=572.+16.*sin(x*.004)+188.*smoothstep(1034.,1375.,x);
	float depth=band(y,footboard,curve+9.,14.)*band(x,39.,1285.,44.);
	float board=.24+.116*sin(y*.097+.137*sin(x*.043))+.139*soft(vec2(x*.043,y*.327));
	vec2 plank=vec2(d.x-19.,d.y-52.);
	float pad=exp2(-abs(plank.y)*.212)*(1.-smoothstep(80.,126.,abs(plank.x)));
	float shoe=exp2(-abs(d.y-42.)*.32)*(1.-smoothstep(28.,64.,abs(d.x+80.)));
	col+=vec3(.121,.055,.017)*depth*(.53+board);
	col*=1.-.858*max(pad,shoe);
	col=mix(col,oak,max(edge,cap));
	col+=vec3(.83,.429,.201)*trace(y-curve-4.,1.64)*side;
	float a=side*max(depth,max(edge,cap));
	// Bamboo canopy at the stern, behind the flautist.
	vec2 roof=vec2((d.x+171.)/.36,(d.y+63.)/.355+390.);
	float top=387.+.00189*(168.-roof.x)*(168.-roof.x);
	float eave=1.-smoothstep(122.,143.,roof.x+.266*max(.0,roof.y-580.));
	float bamboo=smoothstep(top-1.,top+5.,roof.y)*eave*(1.-smoothstep(683.,716.,roof.y))*smoothstep(-2.,9.,roof.x);
	col=mix(col,painting(roof),bamboo);
	a=max(a,bamboo);
	float lane=ferry.x+ferry.w*(d.x*cos(ferry.z)+d.y*sin(ferry.z));
	return vec4(col,.84*a*(1.-smoothstep(86.,105.,d.y))*smoothstep(1.,28.,lane));
}

vec4 river(vec2 xy,float t){
	vec2 v=aboard(xy,ferry.z);
	float noise=soft(vec2(v.x*.051+t*.86,v.y*.184-.16*t));
	float mist=soft(vec2(v.x*.018+.21*t,v.y*.054));
	float x=v.x;
	float y=v.y;
	float mask=band(v.x,-167.,167.,58.)*smoothstep(1.,24.,xy.x);
	float wave=y-82.+12.*pow(min(1.,abs(x)*.0049),3.)+(noise-.51)*10.+(mist-.47)*15.;
	float cap=(trace(wave,1.15)+trace(wave-5.8,.71)*.45)*(.23+.39*noise);
	float foam=exp2(-abs(wave)*.082)*(.11+.31*noise);
	float wash=(cap+foam)*mask*(.34+.52*mist+.28*noise);
	float line=y-93.-3.6*sin(x*.066+2.6*t);
	float wake=trace(line,.86)*band(x,-165.,143.,29.)*(.12+.36*mist);
	vec2 tip=xy-source.xy;
	float note=exp2(-abs(tip.x)*.053-abs(tip.y-.033*tip.x)*.36)*tint.y;
	float spark=exp2(-length(tip)*.29)*tint.y;
	float glint=exp2(-length(xy-source.zw)*.19)*tint.z*.21;
	float a=wash+wake+.71*note+spark+glint;
	vec3 col=mix(JADE,IVORY,.43+.46*noise)*(wash+wake)+IVORY*.71*note+GOLD*(glint+spark);
	return vec4(col/max(.0001,a),min(1.,a)*(1.-.41*tint.w));
}

vec4 moonlight(vec2 d,float t){
	float r=length(d);
	float face=1.-smoothstep(52.23,53.71,r);
	float pulse=exp2(-hand.w*5.4)*(1.-.62*tint.w);
	float rim=trace(r-52.56,.84);
	float halo=exp2(-abs(r-52.61)*.091);
	vec3 pigment=painting(vec2(1384.3,199.6)+d*3.382);
	float dust=soft(vec2(d.x*.019+t*.043,d.y*.161));
	float wisp=smoothstep(.55,.933,dust)*smoothstep(-13.,42.,d.y);
	// Within the true contact disc use the mountains and pine painted
	// at the right of the original scroll. The rim stays legible on roofs.
	vec2 ridge=vec2(1633.+d.x*2.43,301.+d.y*3.22);
	vec3 crag=painting(ridge);
	float depth=smoothstep(16.,45.,d.y+.64*d.x+3.*dust);
	float ink=1.-smoothstep(.196,.438,dot(crag,vec3(.20,.66,.14)));
	vec3 body=mix(vec3(.478,.396,.376),pigment,.68)*vec3(.937,.95,.98);
	body=mix(body,mix(vec3(.116,.102,.184),crag,.83),depth*(.48+.48*ink));
	body=mix(body,vec3(.42,.344,.39),wisp*.29);
	vec3 sheen=mix(GOLD,IVORY,.75);
	body=mix(body,sheen,rim*.82)+sheen*(.103*pulse+.046*hand.z);
	return vec4(mix(vec3(.933,.592,.276),body,face),min(1.,face+(.108+.132*pulse)*halo*(1.-smoothstep(61.,82.,r))+.21*rim));
}

void fragment(){
	vec2 xy=UV*vec2(336.,262.);
	float t=hand.x;
	vec4 color;
	if(kind==0)color=sky(xy,t);
	else if(kind==1)color=timber(UV*vec2(468.,181.)-vec2(215.,74.));
	else if(kind==2)color=river(xy,t);
	else color=moonlight((UV-.5)*174.,t);
	if(color.a<.003)discard;
	ALBEDO=color.rgb;
	float edge=(kind==0 || kind==2)?1.-smoothstep(220.,240.,xy.y):1.;
	ALPHA=clamp(color.a*tint.x*edge,.0,1.);
}
