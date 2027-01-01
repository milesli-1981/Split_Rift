shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://rift/presentation/reflection.gdshaderinc"

uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic;
uniform float power=0.;
uniform float impact=0.;
uniform float vanish=0.;
// Clock, slipstream, bank and metal finish (rider, jade, vermilion, azure, gold).
instance uniform float buried=0.;
instance uniform vec4 polish=vec4(0.);
instance uniform vec2 forming=vec2(0.);
varying vec3 local;
varying vec3 normal_ws;
varying vec3 across;
varying vec3 up;
varying vec3 eye;
varying float cord;

float band(float d,float w,float aa) {
	return 1.-smoothstep(w-aa,w+aa,abs(d));
}

// The stance is locked to the deck by Fighter.step_leg. The contact
// shadow uses the measured heel and ball of each shoe in prop coordinates.
float sole(vec2 p,vec2 heel,vec2 toe) {
	vec2 span=toe-heel;
	float t=clamp(dot(p-heel,span)/dot(span,span),.0,1.);
	vec2 gap=p-heel-span*t;
	float width=.029+.011*smoothstep(.27,.8,t);
	float d=length(gap*vec2(1.,.666))/width;
	return .526*(1.-smoothstep(.69,1.26,d))+.42*exp2(-.73*d*d);
}

void vertex() {
	vec3 p=VERTEX;
	float t=polish.x;
	float speed=polish.y;
	float spirit=step(.5,polish.w);
	local=p-vec3(-.0018,.0214,0.);
	cord=0.;
	// The cord in the source model runs out to the left of the grip.
	// Bend only the loose end around its knot, with a phase lag along it.
	if (p.z>-.954 && p.z<-.696 && p.x<-.071) {
		vec3 pin=vec3(-.071,.002,-.888);
		vec3 v=p-pin;
		float s=smoothstep(.001,.3,length(v.xz));
		float w=smoothstep(.002,.064,-v.x);
		float a=(-.62-.693*speed-.42*spirit+.265*polish.z+.231*sin(5.*t-2.7*s))*w;
		p=pin+vec3(cos(a)*v.x+sin(a)*v.z,v.y,-sin(a)*v.x+cos(a)*v.z);
		p.y+=s*(.061*sin(5.84*t-3.9*s)+.039*speed-.068);
		p.z-=s*.16*speed;
		p.x-=.04*s;
		cord=w;
	}
	// Draw the tip out and reinforce the lower facet without raising the
	// deck under either foot. The bright line is bound to the bevel.
	if (p.z>-.467) {
		float u=clamp((p.z+.43)/1.999,0.,1.);
		float taper=1.-(.277+.723*spirit)*(.433*u+.164*smoothstep(1.31,1.51,p.z));
		p.z-=(.42+.58*spirit)*min(max(.0,p.z-.494)*.27,max(.0,1.55414-p.z)*1.067);
		p.x=-.0018+local.x*taper;
		p.y=.0214+local.y*(1.+.23*spirit-.55*u*spirit);
		p.y+=min(local.y,.0)*(.624-.41*spirit)*smoothstep(-.492,-.353,p.z);
	}
	VERTEX=p;
	normal_ws=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	across=normalize(MODEL_MATRIX[0].xyz);
	up=normalize(MODEL_MATRIX[1].xyz);
	eye=normalize(INV_VIEW_MATRIX[2].xyz);
}

void fragment(){
	// Negative clips tip first on entry. Positive unveils tip first on exit.
	if(buried<.0 && local.z>1.55414+2.69698*buried)discard;
	if(buried>.0 && local.z<(-1.211+2.778*buried))discard;
	float t=polish.x;
	float speed=polish.y;
	bool copy=polish.w>.5;
	bool red=abs(polish.w-2.)<.25;
	bool blue=polish.w>2.5;
	vec3 aqua=red?vec3(1.67,.043,.031):(blue?vec3(.09,.57,1.43):vec3(.026,1.18,.909));
	vec3 pearl=red?vec3(1.61,.873,.61):vec3(.974,1.34,1.27);
	vec3 dark=red?vec3(.086,.007,.019):vec3(.003,.017,.043);
	vec3 light=red?vec3(.93,.311,.169):vec3(.57,.769,.812);
	vec3 n=normalize(normal_ws);
	vec3 v=normalize(eye);
	float key=dot(n,normalize(vec3(-.62,.84,.4)));
	float grazing=pow(1.-clamp(abs(dot(v,n)),.0,1.),3.);
	vec3 raw=texture(cloth,UV).rgb;
	vec3 col;
	if(local.z>-.503) {
		float u=clamp((local.z+.504)/2.058,0.,1.);
		float radius=mix(.0693,.0893,smoothstep(.0,.92,u));
		float point=max(.005,1.-pow(clamp((local.z-1.341)/.214,0.,1.),1.51));
		float x=local.x/max(.003,radius*point);
		float edge=abs(x);
		float aa=clamp(.53*fwidth(x),.007,.28);
		float tiny=smoothstep(.054,.219,aa);
		float split=smoothstep(-aa,aa,x);
		// Two opposing facets reflect a sky, dark horizon and warm ground.
		// The narrow moving bands follow both the eye and the roll.
		vec3 facet=normalize(up*sign(local.y)+across*(split-.5)*.64);
		vec3 refl=reflect(-v,facet);
		float phil=dot(refl,vec3(-.57,.71,.28));
		float angle=dot(v,across);
		float sheen=u+.253*angle-.118*x+.121*phil;
		float phase=fract((copy?.65:.284)*t+.06*sin(t*.76)+.079*polish.z);
		float pass=1.-smoothstep(.0,.113,abs(sheen-1.94*phase+.459));
		float broad=.5+.5*sin(8.61*sheen+2.5*phil+sin(t*.73));
		float sharp=band(fract(1.46*sheen+.21*phil+.065*t)-.56,.039,.013);
		float sunlit=mix(split,1.-split,smoothstep(-.16,.16,dot(across,vec3(.38,.26,.59))));
		float lum=.025+.069*broad+.042*phil+.718*sunlit;
		vec3 plane=mix(dark,light,clamp(lum,.0,1.12));
		plane*=.423+.755*broad;
		float streak=band(fract(1.46*sheen+.21*phil+.065*t)-.628,.007,.005);
		plane+=pearl*(.43*pass+.203*sharp+.104*streak+.019*grazing+.014*max(.0,key));
		// Longitudinal polishing marks break up a flat reflection at close range.
		float temper=sin(81.*x+1.8*sin(22.*u)+2.*sin(137.*x+u*17.));
		plane*=1.+.047*temper*(1.-smoothstep(.012,.06,aa));
		col=mix(plane,raw*(.5+.56*max(.0,key)),copy?.013:.109);
		// Heat travels inside the dark fuller. Gold inlay opens into a split
		// lotus leaf at the guard, clear of the cutting edges.
		float spine=band(x,.113,aa);
		float filament=band(x,.027+.031*tiny,aa);
		float shoulder=smoothstep(.654-aa,.708+aa,edge);
		float honed=smoothstep(.888-aa,.959+aa,edge);
		col=mix(col,dark*.55,spine*.89);
		col+=aqua*filament*(.264+pass+speed*.34+.54*power);
		col+=pearl*band(edge-.113,.011+.012*tiny,aa)*(.043+.125*sunlit+.29*pass);
		// A narrow return facet catches the opposite horizon.
		vec3 bevel=mix(dark*.9,light,(1.-sunlit)*(.39+.54*broad));
		col=mix(col,bevel+aqua*(.061+.11*speed)+pearl*.107*sharp,shoulder*.93);
		col+=pearl*band(edge-.67,.018+.014*tiny,aa)*(.071+.32*sunlit+.23*pass);
		col=mix(col,pearl*(.47+.39*sunlit+1.13*pass+.14*speed+.29*broad),honed);
		float leaf=abs(x)-(.566*pow(max(.0,1.-u*5.14),1.81)+.074);
		float vein=band(leaf,.021+.011*tiny,aa)*(1.-smoothstep(.1,.174,u));
		float seal=abs(x)*.82+abs(u-.146)*4.56;
		vein=max(vein,band(seal-.274,.034,aa));
		vein=max(vein,band(abs(leaf)-.165,.023,.76*aa)*(1.-smoothstep(.063,.103,u)));
		vec3 brass=mix(vec3(.268,.082,.012),vec3(1.44,.811,.236),sunlit*.68+.32*broad);
		col=mix(col,brass,clamp(vein*1.13,.0,1.));
		col+=aqua*(1.-smoothstep(.043,.086,seal));
		col+=aqua*smoothstep(.891,.994,u)*(.44+.32*speed);
		col+=pearl*smoothstep(.977,1.,u)*.72;
		// Darker lower face and a wavy temper line inside the cutting edge.
		float lower=1.-smoothstep(-.004,.0005,local.y);
		float wave=.782+.053*sin(47.*u+.91*sin(28.*u+3.1*x))+.023*sin(134.*u+2.2*x);
		float temper_line=band(edge-wave,.014,aa)*(1.-smoothstep(.013,.075,aa));
		col+=light*temper_line*(.12+.35*pass+.077*speed);
		col=mix(col,col*vec3(.317,.417,.499)+dark*.264,lower*(1.-.59*honed));
		if (!copy && local.y>.0 && local.z<.481) {
			vec2 p=local.xz;
			float ground=sole(p,vec2(-.020,-.293),vec2(-.037,-.082));
			ground=max(ground,sole(p,vec2(.009,.037),vec2(.023,.255)));
			col*=1.-.96*ground;
		}
	} else {
		// Patinated brass guard, lacquered wrapping and a silk tassel.
		vec3 r=reflect(-v,n);
		float spec=pow(max(.0,dot(r,normalize(vec3(-.31,.77,.66)))),9.);
		float sun=.092+.878*smoothstep(-.45,.82,key);
		float z=-local.z;
		float angle=atan(local.y,local.x+.00001);
		float wrap=abs(fract(z*16.4+angle/TAU)-.5);
		float braid=smoothstep(.23,.39,wrap);
		vec3 leather=mix(vec3(.006,.014,.021),vec3(.025,.095,.106),braid)*sun;
		col=leather+raw*.325+.049*grazing;
		float fitting=1.-smoothstep(.614,.637,z)+smoothstep(1.041,1.117,z);
		float bands=min(abs(z-.75),abs(z-.982));
		fitting=max(fitting,band(bands,.011,min(.019,fwidth(z))));
		vec3 brass=mix(vec3(.049,.012,.002),vec3(.93,.412,.073),sun);
		brass=mix(brass,raw*1.07,.415)+vec3(1.23,.77,.39)*(1.22*spec+.16*grazing);
		brass*=.40+.76*smoothstep(-.29,.81,r.y);
		brass+=vec3(.11,.094,.087)*max(.0,r.x)*grazing;
		float rim=band(z-.551,.004,.003)+band(z-.527,.003,.005)+band(z-1.098,.005,.003);
		brass+=vec3(1.02,.628,.211)*rim;
		float flute=smoothstep(.057,.126,abs(local.x))*(1.-smoothstep(.146,.16,abs(local.x)));
		float etch=band(z-.538-.006*sin(abs(local.x)*138.),.0034,.0015);
		brass*=1.-.65*flute*etch;
		// Engraved concentric rims and an alternating lotus chase on the guard.
		// Fade details finer than a pixel to avoid shimmering during flight.
		float r_guard=length(vec2(local.x,local.y*1.1));
		float fall=1.-smoothstep(.004,.011,fwidth(r_guard));
		if(z<.616 && r_guard>.049) {
			float spoke=.5+.5*cos(angle*16.);
			float ring=r_guard-.114;
			float groove=band(ring+.018*spoke,.0022,.0016)+band(ring+.027,.0024,.0017);
			vec3 etching=brass*(.26+.47*spoke)+vec3(.018,.063,.049);
			etching*=1.-.69*clamp(groove,.0,1.);
			etching+=vec3(.79,.49,.146)*band(ring-.003+.018*spoke,.0013,.0014);
			brass=mix(brass,etching,fall*smoothstep(.063,.082,r_guard)*(1.-smoothstep(.118,.129,r_guard)));
		}
		col=mix(col,brass,min(1.,fitting));
		vec3 ribbon=mix(dark,aqua,.044+.144*sun)+raw*.54;
		ribbon+=pearl*(.071*spec+.027*grazing);
		float knot=band(-local.x-.149,.013,.006);
		ribbon=mix(ribbon,brass,knot);
		col=mix(col,ribbon,cord);
	}
	if(polish.w>3.5) {
		float l=dot(col,vec3(.27,.53,.20));
		vec3 gilt=mix(vec3(.218,.043,.003),vec3(2.41,1.37,.268),clamp(l,0.,1.));
		col=gilt+vec3(.91,1.05,.87)*max(0.,l-.91);
		col+=vec3(.486,.136,.013)*speed;
	}
	if(forming.x+forming.y>.0){
		// Temper the blade from hilt to point, leaving a bright moving
		// meniscus between translucent qi and the finished steel facets.
		float place=(local.z+1.143)/2.697;
		float front=place-(1.26-1.44*forming.x)+.033*sin(local.x*48.+t*18.);
		float air=smoothstep(-.17,.09,front);
		col=mix(col,aqua*(.71+.49*grazing)+pearl*(.27+.21*sin(23.*local.z-13.*t)),air);
		col+=pearl*.85*band(front,.037,.043);
		col+=forming.y*(aqua*.57+pearl*.41)*smoothstep(.11,.54,place);
	}
	col=mix(col,vec3(1.27,.83,.41),.43*impact);
	if(vanish>.001){
		float edge=.37+.21*sin(local.z*17.)+.34*sin(87.*local.x)-vanish;
		if(edge<.0)discard;
		col+=aqua*(1.-smoothstep(.0,.093,edge));
	}
	if (lamp_a.w>.001) {
		vec3 place=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		col+=reflected_light(place,NORMAL,1.)*(1.-vanish);
	}
	ALBEDO=col;
}
