shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
// x = age relative to launch, y = force, z = warning, w = relic number.
instance uniform vec4 temper=vec4(0.);
instance uniform vec2 accent=vec2(0.);
varying vec3 paint;
varying flat float kind;
varying vec3 crossway;
void vertex(){
	vec3 p=VERTEX;
	kind=round(UV2.x);
	float t=temper.x;
	paint=COLOR.rgb;
	if(kind==9.) {
		// The thread is tied to the pommel. Its free end hangs down until
		// the sword is drawn, then swings back behind the accelerating hilt.
		float u=UV2.y;
		float lag=temper.w*1.81+u*3.8;
		float swing=-1.597-.81*u+.276*sin(6.3*t-lag)+.145*sin(11.3*t+lag);
		float angle=mix(swing+accent.y,-.209+.18*sin(12.4*t-lag),smoothstep(.23,1.,temper.z));
		float span=u*(.218+.021*cos(temper.w*7.));
		p.x+=span*sin(angle);
		p.y+=span*cos(angle);
		p.z+=u*(.062+.034*sin(7.53*t-lag));
	}
	crossway=normalize(MODELVIEW_MATRIX[0].xyz);
	VERTEX=p;
}
void fragment(){
	vec3 n=normalize(NORMAL);
	if(n.z<0.)n=-n;
	float bank=crossway.z;
	float charge=temper.z;
	float t=temper.x;
	float key=dot(n,normalize(vec3(-.32,.72,.58)));
	vec3 amber=vec3(.948,.399,.064);
	vec3 green=vec3(.06,.611,.554);
	vec3 hue=mix(green,vec3(.011,1.18,.924),charge);
	vec3 c;
	if(kind==6.) {
		float y=clamp(UV.y,.0,1.);
		float x=clamp(UV.x,-1.,1.);
		float aa=clamp(fwidth(x)*.52,.01,.27);
		float side=smoothstep(-aa,aa,x);
		float bright=mix(side,1.-side,smoothstep(-.19,.21,bank-.081));
		float reflection=mix(y,1.-y,side)+.29*bank-.062*x;
		float luster=.48+.52*cos(7.29*reflection+t*2.+temper.w);
		float flash=1.-smoothstep(.0,.155,abs(y-.21*x-1.53*fract(1.39*t+temper.w*.123)+.21));
		float border=smoothstep(.71-aa,.84+aa,abs(x));
		vec3 shade=mix(vec3(.008,.042,.062),vec3(.002,.064,.087),charge);
		vec3 sky=mix(vec3(.646,.794,.792),vec3(.529,.983,.921),charge);
		c=mix(shade,sky,clamp(.012+.65*bright+.136*luster,.0,1.));
		c=mix(c,sky*(.96+.164*luster-.49*bright),border);
		c+=mix(vec3(.98,.89,.65),vec3(.83,1.16,1.14),charge)*(.058+.331*temper.y)*flash;
		float spine=1.-smoothstep(.082,.16+aa,abs(x));
		float line=1.-smoothstep(.011,.029+aa*.42,abs(x));
		c=mix(c,shade,.87*spine)+hue*(.41+.51*temper.y)*line;
		float leaf=abs(abs(x)-(.194+.37*pow(max(.0,5.*y-4.),1.984)));
		c+=amber*(1.-smoothstep(.019,.052+aa*.64,leaf))*smoothstep(.74,.92,y);
		c+=hue*(.33*charge+.53)*(1.-smoothstep(.0,.123,y));
		c+=hue*charge*(.036+.243*border);
		float temper_line=abs(abs(x)-(.66+.037*sin(41.*y)));
		c+=sky*.326*(1.-smoothstep(.011,.021+aa*.42,temper_line));
		float worn=abs(x)-.406-.271*sin(14.*y+.5*temper.w);
		c*=.847+.15*step(.036,abs(worn));
		if(temper.w==2.) {
			// Burnished bronze with a lozenge pattern. Fade fine engraving
			// when the weapon is only a few pixels wide in the arena.
			vec2 grid=vec2(x*1.69,y*7.8);
			vec2 cell=abs(fract(grid)-.5);
			float pattern=abs(cell.x+cell.y-.5);
			float clear=1.-smoothstep(.16,.49,fwidth(grid.x));
			float dark=(1.-smoothstep(.054,.129,pattern))*clear*smoothstep(.17,.28,y)*(1.-border);
			c=mix(c,c*vec3(1.24,1.03,.62),.76*(1.-charge));
			c*=1.-.51*dark;
		}
		float mark=abs(x)+5.15*abs(y-.816);
		c+=amber*(1.-smoothstep(.032,.063+aa,abs(mark-.291)));
	} else if(kind==7.){
		float metal=smoothstep(.056,.959,key+.17*sin(9.*n.x));
		float spark=pow(max(.0,dot(n,normalize(vec3(-.83,.28,.67)))),19.);
		float etch=abs(fract(UV.x*10.-UV.y*1.4)-.5);
		c=mix(vec3(.061,.024,.011),amber,.132+.58*metal);
		c+=vec3(.93,.661,.38)*(.23*pow(metal,4.)+.72*spark);
		c*=.84+.16*smoothstep(.043,.102,etch);
		c+=vec3(.24,.433,.388)*pow(1.-abs(n.z),3.)*.45;
		float patina=.5+.5*cos(UV.y*23.+sin(4.9*UV.x+temper.w)*5.1);
		float age=temper.w==2.?.62:(temper.w==.0?.79:.217);
		c=mix(c,vec3(.018,.102,.094)+.11*metal,age*(.24+.63*patina)*(1.-.76*spark));
	} else if(kind==8.){
		float weave=1.-smoothstep(.07,.16,abs(fract(6.*UV.y+.63*UV.x)-.5));
		c=pow(clamp(paint,vec3(.0),vec3(1.)),vec3(2.1))*(.5+.71*key)+(.008+.12*weave)*amber;
	} else if(kind==9.) {
		float silk=clamp(max(paint.r,max(paint.g,paint.b)),.0,1.);
		c=mix(vec3(.006,.039,.052),vec3(.014,.477,.413),silk*silk)*(.87+.51*key);
		c+=vec3(.11,.51,.424)*charge*(.15+.46*pow(1.-abs(n.z),2.));
	} else {
		float rim=pow(max(0.,1.-abs(n.z)),1.41);
		vec3 jewel=mix(pow(clamp(paint,.0,1.),vec3(2.37)),hue,charge);
		c=jewel*(.14+rim*.49+.48*pow(max(.0,dot(n,normalize(vec3(.37,-.69,.45)))),4.))+.17*jewel*charge;
		c+=vec3(.93)*pow(max(.0,dot(n,normalize(vec3(-.54,.33,.87)))),36.);
		if(temper.w==.0||temper.w==2.) {
			float edge=abs(UV.x)+abs(UV.y);
			c+=jewel*(.33+.15*UV.y);
			c=mix(c,amber,smoothstep(.69,.88,edge)*.88);
		}
	}
	ALBEDO=mix(clamp(c,vec3(.0),vec3(1.29)),vec3(1.47,1.18,.96),accent.x*.68);
}
