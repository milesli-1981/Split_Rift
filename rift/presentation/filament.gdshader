shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix, fog_disabled;
// Two lifted ends, two strokes along the lip and two loose plumes.
// Every strand grows out of the mesh. The actor clock also drives the sparks.
uniform sampler2D billow : repeat_enable, filter_linear_mipmap;
uniform float haze : hint_range(0.,1.)=.78;
uniform vec3 dye : source_color;
uniform vec3 light : source_color;
uniform vec3 highlight : source_color;
uniform float style=1.;
instance uniform vec4 phase;
instance uniform vec4 flow;
varying float path;
varying float lightness;
varying float softness;
varying float shift;
varying float type;

vec3 thread_at(float u,float i,float t,float speed) {
	float s=mod(i,2.)<.5?-1.:1.;
	float turn=sin(2.*t+2.21*i);
	float swing=sin(8.2*u-2.*t+1.41*i);
	float v=u*u;
	float rear=style<1.5?.694:(style<4.?.579:.715);
	float wake=0.;
	vec3 p;
	if(i<2.){
		// The tips bend twice like wind-blown ink, above the outermost roll.
		float reach=style<1.5?.475:(style<4.?.202:(s<0.?.622:.271));
		p.x=s*(.522+.504*u+.043*swing+.067*turn*u);
		p.y=-.021+reach*u+.055*cos(u*7.6+2.*t+i);
		p.z=-.139-.411*u-.073*v*(1.+turn);
		wake=.46*u;
	}else if(i<4.){
		// A broad underfold below the toes, visible in profile. A separate
		// brushstroke traces the scallops that face the battle camera.
		float r=(u-.48)*2.;
		p.x=(.815+.023*turn)*r*s;
		p.y=-.12+.193*r*r+.066*sin(10.11*u+t+i);
		p.z=s*(.94*rear*sqrt(max(.0,1.04-.892*r*r))+.035*swing);
		if(s>.0)p.z*=.82;
		wake=s<0.?.302:.035;
	}else{
		p.x=s*(.289+.644*u+.032*swing+.067*turn*v);
		p.y=-.102+.16*u+.043*sin(8.8*u+t+i);
		p.z=-.184-.571*u+.161*v*turn;
		wake=u*.703;
	}
	p.y+=wake*(.083*phase.y+.14*phase.z+.033*swing);
	p.xz-=flow.xy*wake;
	p.z-=wake*(.57*speed+.152*phase.z);
	return p;
}

void vertex(){
	float k=VERTEX.x;
	float t=phase.x;
	float speed=flow.z;
	float u=UV.x;
	vec3 vx=normalize(vec3(MODELVIEW_MATRIX[0].x,MODELVIEW_MATRIX[1].x,MODELVIEW_MATRIX[2].x));
	vec3 vy=normalize(vec3(MODELVIEW_MATRIX[0].y,MODELVIEW_MATRIX[1].y,MODELVIEW_MATRIX[2].y));
	vec3 view=cross(vx,vy);
	path=u;
	if(k<-.5){
		// Scalloped lower rim, rising side curls, then two filaments lost
		// into the slipstream. Their anchors turn and bank with the mount.
		type=2.;
		float id=-1.-k;
		float side=mod(id,2.)<.5?-1.:1.;
		float wave=sin(2.*t+2.4*id+.218*style);
		float a=id*.785398+.104*wave;
		float turn=cos(3.*t+id*3.52+.16*style);
		float release=-.086*phase.y+.096*phase.z;
		float scale_=style<1.5?.98:(style<4.?.91:1.);
		vec3 c=vec3(.624*cos(a),-.164+.039*wave,.479*sin(a));
		vec2 extent=vec2(.443+.056*turn,.243+.036*wave);
		float drag=.15-.12*sin(a);
		float slope=.15*turn;
		float alpha=.601+.084*wave;
		if(id>7.5){
			c=vec3(side*(.797+.051*turn),.091+.051*wave,-.148-.07*turn);
			extent=vec2(.437,.238);
			drag=.282;
			slope=.41*side+.09*wave;
			alpha=.55;
		}
		if(id>9.5){
			c=vec3(side*(.332+.151*turn),-.101+.037*wave,-.55-.042*wave);
			extent=vec2(.513,.207+.026*turn);
			drag=.476;
			slope=.27*side*turn;
			alpha=.46;
		}
		if(id>11.5){
			// A fine breath runs across the upper lip, below the ankles.
			c=vec3(side*(.512+.073*wave),.035+.041*turn,.263+.157*wave);
			extent=vec2(.437+.051*turn,.167);
			slope=side*.176+.193*turn;
			drag=.094;
			alpha=.373;
		}
		vec2 q=UV*2.-1.;
		c.xz*=scale_+release;
		c.y+=.051*phase.y*wave;
		c.xz-=flow.xy*drag;
		c.z-=drag*(.43*speed+1.7*release);
		extent*=1.+release+.063*speed;
		float roll=slope+.14*wave;
		vec2 axis=vec2(cos(roll),sin(roll));
		vec2 at=axis*q.x*extent.x+vec2(-axis.y,axis.x)*q.y*extent.y;
		VERTEX=c+vx*at.x+vy*at.y;
		path=id;
		shift=turn;
		lightness=.307+.133*wave+.163*step(7.5,id);
		softness=alpha*(1.+.11*phase.y-.17*phase.z);
	}else if(k<6.){
		type=0.;
		vec3 c=thread_at(u,k,t,speed);
		vec3 tan_=thread_at(u+.005,k,t,speed)-thread_at(u-.005,k,t,speed);
		// Projected length vanishes smoothly at an edge-on turn. Normalizing
		// blindly here used to flip the full strip across the view in one step.
		vec3 axis=cross(tan_,view);
		axis/=max(.0105,length(axis));
		lightness=.59+.33*cos(16.*u-t*3.+1.95*k);
		softness=clamp(sin(u*3.14159),.0,1.);
		shift=k*3.7+t;
		float width_=(.044+.04*lightness+speed*.018+.019*phase.y)*(1.+haze*.53);
		if(k>=4.)width_*=.68;
		softness=pow(softness,.72);
		if(k>=2.&&k<4.)softness*=1.-haze*(.79+.16*cos(u*17.+t*2.));
		VERTEX=c+axis*(2.*UV.y-1.)*width_*softness;
	}else{
		type=1.;
		float id=k-6.;
		float size=fract(id*.7189+.0417);
		float birth=fract(.72427*id+t*(2.+floor(2.*fract(id*.82459)))/6.2831853);
		float a=6.28318*fract(.41*id)+birth*(1.46+.23*speed);
		float r=.43+.365*size+.028*cos(t+id)+.145*birth;
		vec3 c=vec3(cos(a)*r,-.045+birth*(.39+.41*fract(.187*id)),sin(a)*r*.77);
		c.xz-=flow.xy*birth;
		c.z-=birth*(.14+.34*speed);
		c.y+=.055*cos(a*5.+t)+phase.y*.25;
		float spin=a+3.7*birth+id;
		vec3 across=cos(spin)*vx+sin(spin)*vy;
		vec3 along=-sin(spin)*vx+cos(spin)*vy;
		softness=smoothstep(.02,.24,birth)*(1.-smoothstep(.48,1.,birth));
		lightness=fract(id*.671);
		shift=spin;
		float size_=mix(.009,.024,size)*(1.+.45*phase.y+.26*phase.z);
		VERTEX=c+(across*(2.*UV.x-1.)+along*(2.*UV.y-1.))*size_*softness;
	}
}
void fragment(){
	if(type>1.5){
		vec2 q=UV*2.-1.;
		float t=phase.x;
		float id=path;
		vec2 cycle=vec2(sin(t+id),cos(t+id));
		float bounds=1.-smoothstep(.46,1.,dot(q,q));
		vec2 st=q*vec2(.196,.208)+vec2(.31,.41)*id+cycle*.099;
		float f=texture(billow,st).r-.5;
		float fold=sin(q.x*3.72+shift*1.42+id)*.168;
		q.y+=fold+.41*f;
		vec2 uv=q*vec2(.161,.308)+id*.516+vec2(f*.123,f*.29);
		float d=texture(billow,uv+cycle.yx*.116).r-.5;
		float edge=texture(billow,1.94*uv+vec2(.073*d,.16*d)-.128*cycle).r-.5;
		float thin=f*.38+d*.5+edge*.12;
		float r=dot(q,q);
		float soft=bounds*(1.-smoothstep(.025,1.17,r));
		float glaze=smoothstep(.128,.86,.501+thin*1.35-.228*r);
		float smoke=soft*glaze;
		float trace=1.-smoothstep(.0,.126,abs(q.y+.51*d+.37*edge+.154));
		float hair=trace*soft*glaze;
		ALBEDO=mix(dye,light,lightness+.2*thin+.12*hair)+highlight*(.061*glaze+.102*hair);
		float shade=style<1.5?1.19:1.;
		ALPHA=haze*softness*(smoke*.711+soft*.086+hair*.237)*shade;
	}else if(type<.5){
		float x=path;
		float h=UV.y*2.-1.;
		float v=abs(h+.067*cos(27.*x+shift));
		float core=1.-smoothstep(.23,.83,v);
		float rim=1.-smoothstep(.025,.106,abs(h-.553-.109*cos(13.*x-shift)));
		float pool=pow(max(0.,1.-v),2.);
		float spot=pow(max(.0,cos(14.*x-5.*shift)),12.);
		float gleam=clamp(rim*.79+(spot+.34*phase.y)*core,0.,1.);
		ALBEDO=mix(dye,light,.26+.63*rim+.25*lightness)+highlight*gleam*.26;
		float wisps=texture(billow,vec2(.54*x+.071*cos(shift),.087*h+.091*sin(shift))).r;
		ALPHA=(.21*pool+.301*core+.29*rim)*softness*(.53+.43*lightness+.21*spot)*(1.-.57*haze);
		ALPHA*=mix(1.,.15+1.08*wisps,haze);
	}else{
		vec2 p=UV*2.-1.;
		float ember=step(.43,lightness);
		float glint=abs(p.x)+abs(p.y)*.51;
		vec2 l=vec2(p.x-.33*p.y*p.y,p.y);
		float seed=length(l*vec2(1.49,1.17));
		float shape=mix(1.-smoothstep(.61,.93,seed),1.-smoothstep(.13,.43,glint),ember);
		float glow=pow(max(.0,1.-length(p)),2.);
		ALBEDO=mix(dye*.92,highlight*1.94+.04,ember)+light*glow*.41;
		ALPHA=(shape*.81+glow*.39)*softness;
	}
	ALPHA*=phase.w>.5?(type>1.5?.84:.46):1.;
}
