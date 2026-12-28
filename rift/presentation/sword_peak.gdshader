shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// age, hurt, lift, recoil. Never depend on wall time, including on a seek.
instance uniform vec4 mountain;
instance uniform float veil=0.;
varying vec3 paint;
varying vec3 stone;
varying flat float kind;

float hash(vec2 p){
	vec3 v=fract(p.xyx*vec3(.1231,.1013,.1397));
	v+=dot(v,v.yzx+39.31);
	return fract((v.x+v.y)*v.z);
}
float ink(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
void vertex(){
	float t=mountain.x;
	vec3 p=VERTEX;
	stone=p;
	paint=COLOR.rgb;
	kind=round(UV2.x);
	float span=smoothstep(.24,.91,p.y);
	float gust=sin(3.17*t+p.x*2.73)+.47*sin(5.26*t+p.z*6.);
	if(kind==2. || kind==3.) {
		p.x+=span*(.021*gust+.022*mountain.w);
		p.y+=span*(.009*cos(2.23*t+p.x*4.)-.039*mountain.w);
		if(kind==3.) {
			p.x+=.008*gust*UV2.y;
			p.y+=UV2.y*.012*sin(5.39*t+16.*p.x+9.*p.z);
		}
	}
	if(kind==4.) {
		float u=UV2.y;
		p.x+=u*(.067*gust-.094*mountain.w);
		p.y+=u*(.083*sin(t*5.13-u*6.)+.09*mountain.z+.122*mountain.w);
		p.z+=u*.107*sin(2.4*t-u*5.);
	}
	VERTEX=p;
}
void fragment(){
	vec3 n=normalize(NORMAL);
	vec3 face=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(face.z<0.)face=-face;
	if(n.z<0.)n=-n;
	vec3 light=normalize(vec3(-.52,.74,.44));
	vec3 pigment=pow(clamp(paint,.0,1.),vec3(2.1));
	vec3 c=pigment;
	float sun=dot(n,light);
	float edge=pow(max(.0,1.-n.z),2.);
	float breath=mountain.z+.42*mountain.w;
	vec3 q=stone;
	// Uncover the lower ridges in shreds of cloud at the skyline.
	if(veil>.001){
		float edge_y=q.y+.28*(ink(q.xy*vec2(5.,12.))-.5)+.093*(ink(q.xy*32.)-.5);
		float mist=edge_y-mix(-1.43,.22,veil);
		if(mist<.0)discard;
		pigment=mix(vec3(.66,.77,.71),pigment,smoothstep(.0,.26,mist));
	}
	if(kind==0.) {
		// Broken ink streaks run *down* the faces, not across UV seams.
		vec2 v=vec2(q.x+.193*q.z+.147*q.y,q.y);
		float strata=ink(v*vec2(17.,6.)+.25*ink(v*26.));
		float grain=ink(v*vec2(89.,12.)+strata);
		float tooth=ink(v*vec2(38.,63.));
		float value=dot(mix(n,face,.76),light);
		float shelf=smoothstep(.38,.87,face.y);
		float scratch=smoothstep(.56,.76,grain)*smoothstep(.23,.76,strata);
		float silver=smoothstep(.23,.7,value);
		float key=.29+.49*value+.41*silver;
		c=pigment*(key+.13*strata+.12*tooth+.28*scratch);
		float split=smoothstep(.13,.24,grain+.28*strata);
		c*=mix(.47,1.09,split);
		c+=vec3(.12,.108,.078)*silver*clamp(2.3*grain-1.17,.0,.88);
		c+=vec3(.006,.026,.03)*(.39+strata);
		c*=.45+.55*smoothstep(-.91,-.15,q.y);
		c+=vec3(.27,.25,.163)*silver*scratch;
		c+=vec3(.13,.115,.063)*shelf*step(.53,tooth);
		c=mix(c,vec3(.016,.035,.063),.42*(1.-smoothstep(-.84,-.14,q.y)));
		c+=vec3(.028,.111,.103)*edge*(.28+.72*silver);
		float lip=exp2(-abs(q.y+.12)*9.)*smoothstep(.25,.51,q.z);
		c*=1.-.29*lip;
		c+=vec3(.16,.52,.44)*lip*breath*(.35+.65*strata);
	} else if(kind==1. || kind==3.) {
		float high=smoothstep(-.27,.81,.48*sun+.52*dot(face,light));
		c=pigment*(.27+1.18*high);
		if(kind==3.) {
			float clusters=ink(q.xy*vec2(9.,14.)+.76*ink(q.xy*vec2(19.,36.)));
			c*=.44+.68*smoothstep(.26,.74,clusters);
			c+=vec3(.113,.093,.016)*high*clusters*clusters;
		}
		c+=vec3(.004,.024,.023)+vec3(.147,.168,.082)*high*edge;
		c+=vec3(.044,.145,.116)*edge*mountain.w;
	} else if(kind==2.) {
		float grain=ink(UV*vec2(49.,13.)+ink(q.xy*66.)*.5);
		c=pigment*(.45+.56*sun+.28*grain)+vec3(.014,.005,.006);
		c+=vec3(.48,.254,.089)*(edge*.47+.41*grain)*smoothstep(.04,.88,sun);
		c*=.62+.39*smoothstep(.13,.78,grain);
		c+=vec3(.147,.086,.039)*smoothstep(.76,.91,grain);
		c*=.74+.24*smoothstep(-.4,.12,q.y);
		c+=vec3(.04,.057,.05)*(1.-smoothstep(-.24,.21,sun))*edge;
	} else {
		float fold=.5+.48*cos(UV.x*6.28+UV.y*19.);
		c=pigment*(.53+.52*sun+.45*fold)+vec3(.062,.001,.001);
		c+=vec3(.41,.158,.024)*smoothstep(.71,.79,fold)*edge;
	}
	ALBEDO=mix(clamp(c,.0,1.24),vec3(1.6,1.32,1.04),clamp(mountain.y*.71,.0,.72));
}
