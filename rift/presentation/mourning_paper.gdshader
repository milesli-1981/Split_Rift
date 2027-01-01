shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
#include "res://rift/presentation/mourning.gdshaderinc"
varying float material_id;
varying vec3 here;
varying vec3 dye;

void vertex(){
	float t=candle.x;
	float tag=round(UV2.x);
	float u=UV2.y;
	vec3 p=VERTEX;
	material_id=tag;
	dye=COLOR.rgb;
	here=p;
	float flow=guest.x;
	float follow=flow*.94-.47*cos(t*1.67-.47);
	if(tag==4. || tag==5.){
		// A folded paper streamer bends from its stitched end. The short
		// red tie moves independently, with the same source of wind.
		float side=sign(p.x);
		float lag=t*3.7-u*3.14+side*.94+(tag-4.)*1.81;
		float air=follow*(.19+.15*u)+.163*sin(lag)+.025*sin(lag*2.45);
		air+=candle.w*side*.171*lantern_light.z-.106*side*candle.y;
		p.x+=u*air;
		p.y+=u*u*(.16*air*air+.026*sin(lag));
		p.z+=u*(.117*cos(lag)+.036*flow);
	}else if(tag==6.){
		p.x+=u*(.083*follow+.062*sin(t*4.2-u*1.81));
		p.z+=.04*u*u*sin(t*4.5-u*2.);
	}
	VERTEX=p;
}

vec3 silk(vec2 p,vec3 n){
	float t=candle.x;
	float close=candle.y;
	float pulse=candle.w*lantern_light.z;
	float hush=candle.z*lantern_light.z;
	float flow=guest.x;
	float facing=guest.y;
	float chill=clamp(.026+.025*sin(5.12*t)+.948*close+.31*pulse,.0,1.);
	vec2 grain=p*vec2(23.,37.);
	float warp=stains(grain*.381);
	float spots=stains(grain*1.65)*.47+stains(grain*.67)*.53;
	float fiber=soot(floor(p*vec2(177.,325.)));
	float rib=sin(179.*p.y+.58*warp);
	float edge=pow(abs(2.*p.y),3.)+.84*pow(abs(p.x*1.87),3.);
	vec2 wick=p-vec2(.097*flow+.022*sin(6.*t),.024*sin(7.21*t)+.023);
	float fire=clamp(1.14-dot(wick*vec2(1.98,1.63),wick*vec2(1.98,1.63))+.23*(warp-.5)-edge*.25,.0,1.);
	float flick=.89+.093*sin(t*8.2+.86*sin(t*5.8))+.046*sin(t*17.11);
	float rust=smoothstep(.0,.48,edge-.051+stains(grain*.29)*.41-.22);
	vec3 rim=mix(vec3(.159,.002,.009),vec3(.004,.055,.061),chill);
	vec3 red=mix(vec3(.389,.002,.012),vec3(.009,.223,.222),chill);
	vec3 center=mix(vec3(.804,.052,.011),vec3(.581,1.09,.811),chill);
	vec3 lit=mix(rim,red,fire);
	lit=mix(lit,center,smoothstep(.19,.95,fire));
	lit+=pow(fire,4.)*mix(vec3(.95,.231,.027),vec3(.57,.699,.33),chill)*.72;
	lit*=.97-.33*rust+.24*(warp-.52);
	lit=mix(lit,vec3(.069,.004,.009),.61*smoothstep(.58,.88,edge+.33*spots));
	lit+=vec3(.145,.013,.0)*smoothstep(.405,.468,abs(p.y));
	// Printed red on red at rest. As the wick cools the pasted mark
	// disappears, leaving a black figure behind the gauze.
	float paper=lantern_light.w;
	float stamp=wedding(vec2(.5)+p*vec2(1.98,-1.931));
	float distress=mix(.61,1.,smoothstep(.22,.42,fiber*.39+.61*spots));
	lit=mix(lit,vec3(.096,.001,.003),stamp*paper*distress);
	vec2 h=p-vec2(.144*flow*(1.-close)-facing*.052*close,-.114+.064*close);
	h=turn(-.138*flow+.046*sin(3.3*t)+.11*close*facing) * h;
	h.y-=.011*sin(t*2.14+flow);
	vec2 q=h*vec2(1.32,-1.02)/(.845+.211*close)+.5;
	q.x+=.012*sin(t*3.1+9.*q.y)*(1.-close);
	vec4 ink=widow(q);
	float film=stains(p*vec2(32.,6.)+vec2(t*.6,.0));
	float behind=.07+.17*smoothstep(.21,.9,abs(flow));
	float apparition=clamp(mix(.984,behind,paper)-.99*pulse+.097*(film-.5),.0,1.);
	vec3 shadow=vec3(.007,.002,.009)+ink.r*mix(vec3(.16,.004,.007),vec3(.394,.007,.012),close);
	shadow+=ink.g*vec3(.926,.281,.046);
	lit=mix(lit,shadow,apparition*ink.a);
	// Fingers arrive at different heights on successive beats.
	float contact=clamp(.88*(1.-paper)+pulse,.0,1.);
	vec2 hand=p-vec2(facing*(.216+.199*(1.-contact)),-.044-.124*(1.-contact));
	hand=turn(facing*(.154+.161*close))*hand;
	float palm=imprint(hand*vec2(3.11*facing,-1.55)+.5);
	lit=mix(lit,vec3(.012,.001,.004)+.013*lit,palm*contact*.981);
	lit*=1.+.069*rib+.22*(fiber-.5)+.21*(spots-.5);
	// A draught catches the wick for a moment on long rests.
	float falter=smoothstep(.66,1.,sin(t*4.6-.23*sin(5.3*t)))*paper;
	lit*=flick*(1.-.41*hush)-.077*pulse-.32*falter*lantern_light.z;
	lit+=pulse*(1.-palm)*vec3(.004,.353,.29)*pow(fire,2.);
	lit+=vec3(.068,.109,.08)*pow(1.-abs(n.z),2.);
	return lit;
}

void fragment(){
	float id=material_id;
	vec3 n=normalize(NORMAL);
	if(n.z<.0)n=-n;
	float t=candle.x;
	float edge=pow(1.-abs(n.z),2.);
	float moon=dot(n,normalize(vec3(-.416,.71,.47)));
	float fire=candle.w*lantern_light.z;
	vec3 c=pow(max(vec3(.0),dye),vec3(2.1));
	if(id==3.){
		c=silk(here.xy,n);
	}else if(id==4. || id==5.){
		float fold=abs(UV.x);
		vec2 q=vec2(.5+UV.x*.58,(UV.y-.083)*7.29);
		float seal=wedding(q);
		float stain=stains(vec2(UV.x,UV.y*18.));
		float sootmark=smoothstep(.58,.962,UV.y+stain*.139);
		float rune=abs(abs(UV.x)+7.9*abs(UV.y-.433)-.562);
		float calligraphy=1.-smoothstep(.061,.223,rune);
		calligraphy+=.66*(1.-smoothstep(.026,.129,abs(UV.x)))*smoothstep(.207,.34,UV.y)*(1.-smoothstep(.62,.84,UV.y));
		float stripe=smoothstep(.764,.944,fold);
		vec3 ash=mix(vec3(.42,.385,.256),vec3(.28,.55,.53),candle.y);
		c=mix(ash,vec3(.152,.004,.008),max(stripe,max(seal,calligraphy*.86)));
		if(id==5.)c=vec3(.51,.01,.023);
		c*=.77+.25*moon+.27*stain+.121*fold+.28*fire;
		c=mix(c,vec3(.041,.008,.013),sootmark*.89);
	}else{
		c*=.64+.42*moon;
		float spec=pow(max(.0,dot(n,normalize(vec3(-.42,.633,.65)))),14.);
		float bottom=1.-smoothstep(.47,.651,abs(here.y));
		vec3 wick=mix(vec3(1.,.163,.043),vec3(.052,.68,.586),candle.y);
		if(id==1.){
			c+=vec3(1.,.567,.177)*(.21*edge+spec*.87)+wick*.16;
		}else if(id==6. || id==2.){
			c+=vec3(.22,.021,.009)*(.47+edge);
		}else{
			c+=wick*(edge*.057+spec*.11)*bottom;
		}
		c+=vec3(.028,.129,.141)*edge;
	}
	ALBEDO=mix(c,vec3(1.17,.557,.39),lantern_light.x*.604*lantern_light.z);
}
