shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
uniform vec3 begin;
uniform vec3 rise;
uniform vec3 bend;
uniform vec3 finish;
// seconds, position, remaining length, opacity
uniform vec4 brush;
// running light, brass clasp, time since impact, reduced effects
uniform vec4 phase;
instance uniform bool accent=false;
instance uniform bool at_chest=false;
instance uniform float brightness=0.;
void vertex(){
	if(!accent){
		float s=brush.y-clamp(UV.x,0.,1.)*brush.z;
		float r=1.-s;
		vec3 a=begin*r*r+2.*r*s*rise+s*s*bend;
		vec3 b=rise*r*r+2.*r*s*bend+s*s*finish;
		vec2 normal=vec2(a.y-b.y,b.x-a.x);
		normal*=inversesqrt(max(.00001,dot(normal,normal)));
		float span=.234*(1.-.42*phase.w)*(.61+.39*sin(PI*UV.x));
		VERTEX=mix(a,b,s)+vec3(normal*(2.*UV.y-1.)*span,.038);
	}
}
float stroke(float d,float w){
	float x=d/max(w,fwidth(d)*.54);
	return exp(-x*x);
}
void fragment(){
	float t=brush.x;
	vec3 teal=vec3(.077,.67,.63);
	vec3 ivory=vec3(.81,1.17,.857);
	if(at_chest){
		vec2 p=(UV-.5)*2.;
		float d=length(p*vec2(1.32,.93));
		float haze=exp2(-5.9*d*d);
		float lip=exp(-8.6*abs(p.x+.028*sin(9.*p.y-4.2*t))-2.9*abs(p.y));
		ALBEDO=vec3(.016,.436,.509)*(.48*haze+.39*lip);
		ALPHA=brightness*(1.-smoothstep(.67,.995,length(p)));
	}else if(accent){
		vec2 p=(UV-.5)*2.;
		float r=length(p);
		float shine=phase.y*.69;
		float head=phase.x*brush.w;
		vec3 color=teal*exp(-4.34*r)*(.95*head+.83*shine);
		color+=ivory*exp(-12.1*r)*(1.83*head+1.29*shine);
		// The glint runs along the brass fitting for just a few frames.
		vec2 q=mat2(vec2(.955,-.296),vec2(.296,.955))*p;
		color+=vec3(.26,.81,.795)*shine*stroke(q.y,.019)*exp(-4.53*abs(q.x));
		color*=.81;
		float cut=stroke(q.x,.023)*exp(-7.3*abs(q.y));
		color+=ivory*(.41*shine+.6*head)*cut;
		ALBEDO=color;
		ALPHA=1.-smoothstep(.67,1.,r);
	}else{
		float u=clamp(UV.x,0.,1.);
		float v=UV.y*2.-1.;
		float fade=(1.-u)*(1.-.49*u)*smoothstep(.0,.023,u);
		float spread=sin(PI*u*.86);
		float wave=.27*sin(11.*u-7.*t)+.14*sin(u*19.+3.*t);
		float mid=v-spread*wave;
		float mist=stroke(mid,.42+.18*sin(u*17.-t*6.));
		float reed=stroke(mid,.077+.028*cos(u*32.-t*9.));
		float fine=stroke(v+.46*sin(u*9.+t*4.)*spread,.042);
		float red=stroke(v-.61*sin(u*7.-t*8.)*spread,.032);
		vec3 ink=teal*(.31*mist+.42*fine)+ivory*.81*reed;
		ink+=vec3(.94,.16,.04)*.48*red*(1.-phase.w);
		ALBEDO=ink;
		ALPHA=brush.w*fade*(1.-smoothstep(.78,1.,abs(v)));
	}
}
