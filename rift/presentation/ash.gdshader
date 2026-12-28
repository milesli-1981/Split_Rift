shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
// Each piece follows a slow spiral upwards. Avoid camera-space snow.
instance uniform vec4 wind=vec4(0.);
varying vec4 pigment;

void vertex(){
	float k=float(INSTANCE_ID);
	float seed=fract((k+.51)*.618034);
	float high=fract((k+.14)*.31747);
	float t=wind.x;
	float fan=wind.z;
	float spin=t*(.38+.61*seed)+k*3.671;
	float u=fract(t*(.17+.153*seed)+high);
	float flutter=sin(t*(2.3+seed*4.71)+k*7.115);
	float lift=sin(u*PI);
	float orbit=1.89*high+.18;
	float x=cos(spin)*orbit+.34*sin(t*.53+k);
	float y=(u-.33)*(3.74+seed*2.58)+.121*flutter;
	float z=sin(spin)*.42+.114*flutter;
	vec3 position=vec3(x,y,z);
	if(fan>.5){
		float ring=1.08+.52*high+.15*flutter;
		position=vec3(cos(spin*1.41)*ring,sin(spin*1.41)*ring-.46+u,.173*sin(spin*1.41));
	}
	vec2 p=VERTEX.xy;
	p*=vec2(.094*(.23+.77*abs(flutter)),.117+.046*seed)*(.45+.61*high);
	float s=sin(2.*spin+flutter);
	float c=cos(2.*spin+flutter);
	VERTEX=position+vec3(mat2(vec2(c,-s),vec2(s,c))*p,0.);
	vec3 paper=mix(vec3(.903,.815,.65),vec3(.612,.009,.023),step(.31,seed));
	if(mod(k,6.)<.5)paper=vec3(.014,.004,.016);
	pigment=vec4(paper,wind.y*smoothstep(.0,.43,lift)*(1.-.45*wind.w));
}
void fragment(){
	vec2 p=UV-.5;
	p.x+=.52*p.y*p.y;
	float side=.374+.247*p.y;
	float gate=1.-smoothstep(side-.069,side+.054,abs(p.x));
	float split=step(abs(p.x*.56+.073),.5-UV.y+.377);
	ALBEDO=pigment.rgb*(1.-.29*UV.y);
	ALPHA=gate*split*pigment.a;
}
