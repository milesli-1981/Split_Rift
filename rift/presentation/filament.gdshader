shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix, fog_disabled;
// Two interwoven strokes and suspended particles share one mesh. Their
// anchors are in the cloud volume, so the glints pass behind the hem.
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
	float s=i<.5?-1.:1.;
	float angle=-.62+u*4.91-.25*i+.29*cos(.96*t+i);
	float r=.646+.26*u+.164*cos(4.43*u+t*.69+1.8*i);
	float wave=.07*sin(4.25*u+.95*t+i*2.01)+.06*sin(8.72*u-1.64*t);
	float v=u*u;
	vec3 p=vec3(cos(angle)*s*r,.06+wave+.14*v,sin(angle)*r*.77);
	p.y+=.26*v*(.7+.61*sin(t*.84+1.66*i));
	p.x+=.86*v*s+.11*s*sin(t+u*6.);
	p.z-=v*(.51+.68*speed);
	p.xz-=flow.xy*(.16+v);
	if(style>4.){
		p.z*=.91;
		p.y=.048+wave*.67+.27*v;
	}
	p.y+=.078*phase.y+.12*v*phase.z;
	return p*(style<1.5?1.:.83);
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
	if(k<2.){
		type=0.;
		vec3 c=thread_at(u,k,t,speed);
		vec3 tan_=thread_at(u+.005,k,t,speed)-thread_at(u-.005,k,t,speed);
		vec3 axis=normalize(cross(tan_,view)+vec3(.00001));
		lightness=.59+.33*cos(16.*u-t*2.46+1.95*k);
		softness=clamp(sin(u*3.14159),.0,1.);
		shift=k*3.7+.6*t;
		float width_=(.029+.026*lightness+speed*.017+.019*phase.y);
		if(style>4.)width_*=.62;
		VERTEX=c+axis*(2.*UV.y-1.)*width_*softness;
	}else{
		type=1.;
		float id=k-2.;
		float size=fract(id*.7189+.0417);
		float birth=fract(.72427*id+t*(.239+.176*fract(id*.82459)));
		float a=6.28318*fract(.41*id)+birth*(1.46+.23*speed);
		float r=.43+.365*size+.028*cos(t+id)+.22*birth;
		vec3 c=vec3(cos(a)*r,-.045+birth*(.39+.41*fract(.187*id)),sin(a)*r*.77);
		c.xz-=flow.xy*birth;
		c.z-=birth*(.14+.34*speed);
		c.y+=.055*cos(a*5.+t*.74)+phase.y*.25;
		float spin=a+3.7*birth+id;
		vec3 across=cos(spin)*vx+sin(spin)*vy;
		vec3 along=-sin(spin)*vx+cos(spin)*vy;
		softness=smoothstep(.02,.24,birth)*(1.-smoothstep(.48,1.,birth));
		lightness=fract(id*.671);
		shift=spin;
		float size_=mix(.011,.031,size)*(1.+.45*phase.y+.26*phase.z);
		VERTEX=c+(across*(2.*UV.x-1.)+along*(2.*UV.y-1.))*size_*softness;
	}
}
void fragment(){
	if(type<.5){
		float x=path;
		float h=UV.y*2.-1.;
		float v=abs(h+.067*cos(27.*x+shift));
		float core=1.-smoothstep(.037,.217,v);
		float rim=1.-smoothstep(.013,.054,abs(h-.37-.165*cos(17.*x-shift)));
		float pool=pow(max(0.,1.-v),2.);
		float spot=pow(max(.0,cos(14.*x-5.*shift)),12.);
		float gleam=clamp(rim*.79+(spot+.34*phase.y)*core,0.,1.);
		ALBEDO=mix(dye,light,core*.61)+highlight*gleam*1.35;
		ALPHA=(.42*pool+.37*core+.55*rim)*softness*(.51+.46*lightness+.29*spot);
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
	ALPHA*=phase.w>.5?.46:1.;
}
