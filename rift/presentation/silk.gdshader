shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float clock = 0.;
uniform float amount = 0.;
uniform float bend = 0.;
uniform float offset = 0.;
uniform float fade = 1.;
uniform int style = 0;
uniform vec3 ink : source_color;
uniform vec3 edge : source_color;
float hash(vec2 p) {
	vec3 p3=fract(vec3(p.xyx)*0.1031);
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float n(vec2 p) {
	vec2 a=fract(p);
	vec2 h=floor(p);
	a=a*a*(3.-2.*a);
	return mix(mix(hash(h),hash(h+vec2(1,0)),a.x),mix(hash(h+vec2(0,1)),hash(h+vec2(1)),a.x),a.y);
}
float cloud(vec2 p){
	return n(p)*.53+n(p*2.25+5.)*.295+n(p*4.6)*.175;
}
void vertex() {
	if(style==2){
		float t=UV.y;
		VERTEX.x+=sin(t*9.-clock*4.+offset)*.095*t+.12*bend*t*t;
		VERTEX.z+=cos(t*7.-clock*2.+offset)*.051*t;
		VERTEX.y+=.08*sin(clock*4.-t*7.+offset)*t;
	}
}
void fragment(){
	vec2 p=UV*2.-1.;
	float t=clock+offset;
	if (style==0){
		vec2 v=p;
		float r=length(p);
		float a=atan(v.y,v.x+.00001);
		float phi=r*3.6-t*1.12;
		v=mat2(vec2(cos(phi),sin(phi)),vec2(-sin(phi),cos(phi)))*v;
		float g=cloud(v*3.7+vec2(8.+offset,-.25*t));
		float brush=sin(a*5.-r*11.+t*1.51+g*3.7);
		float e=r*.93-g*.29+brush*.089*r;
		float core=1.-smoothstep(.14,.61,e);
		float cusp=pow(clamp(.43+g*.62+brush*.22,0.,1.),4.);
		float fringe=smoothstep(.26,.62,e)*(1.-smoothstep(.55,.69,e));
		ALBEDO=mix(ink,edge,cusp*.77+.21*amount)+edge*fringe*.62*cusp;
		ALPHA=(core*.93+fringe*g*.86)*fade*(1.-smoothstep(.79,.99,r));
	} else if(style==1){
		float h=UV.y;
		float f=cloud(vec2(p.x*2.,p.y*1.78+clock*1.97));
		float z=abs(p.x+sin(h*6.+t*5.)*(1.0-h)*.4+(f-.5)*.54);
		float mask=(1.-smoothstep(.04,.63,z/(h+.19)))*smoothstep(.0,.7,h+f*.36)*(1.-smoothstep(.63,.98,h));
		ALBEDO=mix(ink,edge,mask)*(.78+.97*h);
		ALPHA=mask*fade;
	} else if(style==2){
		float x=abs(p.x);
		float f=n(vec2(p.x*6.,UV.y*8.-clock*2.));
		ALBEDO=mix(ink,edge,clamp(.14+.17*p.x+.3*f+.45*smoothstep(.77,.94,x),0.,1.));
		ALPHA=(1.-smoothstep(.54,1.02,x))*(1.-smoothstep(.32,1.03,UV.y+f*.24))*fade;
	} else {
		float f=cloud(vec2(p.x*3.,p.y*2.7-t*.55));
		float z=length(p*vec2(1.,1.43))+.47-f*.98;
		ALBEDO=mix(ink,edge,pow(f,3.)*(1.+amount));
		ALPHA=(1.-smoothstep(.04,.78,z))*(1.-smoothstep(.71,1.,length(p)))*fade;
	}
}
