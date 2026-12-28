shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
uniform vec3 tint : source_color = vec3(.4,.95,1.);
uniform float intensity = 1.;
uniform float phase = 0.;
uniform int style = 0;
uniform float strokes = 8.;
const float TAU_ = 6.28318530718;
float line(float d, float w) {
	float aa = clamp(fwidth(d),.002,.04);
	return 1.-smoothstep(w-aa, w+aa, abs(d));
}
float teeth(float a, float n) {return abs(fract(a*n/TAU_+.5)-.5);}
void fragment(){
	vec2 p=UV*2.-1.;
	float r=length(p);
	float a=atan(p.y,p.x+.000001);
	float fade=1.-smoothstep(.94,1.,r);
	float power=0.;
	float hot=0.;
	if(style==0) {
		power=pow(max(1.-r,0.),2.75);
	} else if(style==1){
		// The return of a dry brush. Vary pressure, leave notches and let
		// the hairs spread. Do not repeat a clock face around every actor.
		float spin=a+phase*.29;
		float press=.5+.5*sin(2.*spin+.87*sin(3.*spin));
		float pressure=pow(max(press,.0),1.36);
		float base=r-.746+.069*sin(2.*spin+.21)+.029*sin(spin*5.);
		float dry=.71+.18*sin(a*31.+.39*phase+.71*sin(a*12.))+.11*cos(a*19.+5.*r);
		float gap=smoothstep(.21,.75,dry);
		float hair=.012+.043*pressure;
		float stroke=line(base,hair)+.33*line(base-.034-.847*hair,.006);
		float crease=line(base+.07+.044*dry,.004);
		power=(stroke*pressure*(.46+.63*gap)+crease*dry)*.83+.089*exp(-abs(base)*7.);
		float bud=.742+.13*cos(spin*strokes*.5);
		hot=.241*line(r-bud,.006)*press+.337*line(base+hair*.21,.007)*dry;
	} else if(style==2) {
		float b=pow(max(0.,1.-r),1.75);
		power=b+.16*line(r-.66-.046*sin(a*3.+phase),.008);
		hot=pow(max(0.,1.-abs(p.x*p.y)*23.),7.)*pow(max(0.,1.-r),1.8);
	} else if(style==3) {
		float wave=sin(a*strokes+phase)*.034+sin(a*15.-phase*2.)*.023;
		float d=abs(r-.73-wave);
		power=.52*exp(-d*10.)+line(d,.019);
		hot=line(d,.008);
	} else if(style==4) {
		float sweep=fract(a/TAU_+phase*.253);
		float d=abs(r-.76+.18*sweep);
		power=(.62*exp(-d*14.)+line(d,.06*sweep))*sweep;
		hot=line(d,.012*sweep)*sweep;
	} else if(style==5) {
		float y=clamp(UV.y,0.,1.);
		float w=.12+.31*y+.10*sin(y*17.+phase);
		float x=abs(p.x+.13*sin(y*10.+phase)*y);
		float k=smoothstep(.0,.17,y)*(1.-y);
		power=k*exp(-x/w*2.2)*3.;
		hot=k*exp(-x*19.)*1.45;
	} else {
		float spin=a+phase;
		float glyph=abs(p.x)+abs(p.y);
		power=line(glyph-.77,.025)+line(glyph-.66,.008)+line(r-.465,.012)
			+.64*line(teeth(spin,strokes),.037)*line(r-.33,.11);
		hot=line(r-.19,.014);
	}
	ALBEDO=(tint*power+mix(tint,vec3(1.),.5)*hot)*intensity*fade*(style==5?.31:.54);
	ALPHA=1.;
}
