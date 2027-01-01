shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
// Fine broken ink, script and thunder heat on the projected plane.
instance uniform vec4 stroke=vec4(0.,0.,1.,.0);
uniform sampler2D paper:filter_linear_mipmap,repeat_disable;
float noise(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float fb(vec2 p){
	vec2 i=floor(p),u=fract(p);
	u=u*u*(3.-2.*u);
	return mix(mix(noise(i),noise(i+vec2(1.,0.)),u.x),mix(noise(i+vec2(0.,1.)),noise(i+vec2(1.)),u.x),u.y);
}
float cloud(vec2 p){return .5*fb(p)+.27*fb(p*2.09)+.153*fb(p*4.28)+.077*fb(p*9.79);}
float line(float x,float w){float a=.002+.58*fwidth(x);return 1.-smoothstep(w-a,w+a,abs(x));}
void fragment(){
	float age=stroke.x;
	float seed=stroke.y;
	float low=stroke.w;
	vec2 p=(UV-.5)*2.;
	float r=length(p);
	float bloom=max(age,.0);
	float hit=(1.-smoothstep(.006,.177,bloom))*smoothstep(-.013,.0,age);
	float fade=1.-smoothstep(.042,.294,age);
	float focus=smoothstep(-.231,-.036,age);
	float a=atan(p.y,p.x+.00001);
	float haze=cloud(p*vec2(4.,5.)+vec2(seed+bloom*1.4,-age*.87));
	float drag=.15*(haze-.47);
	float distance_=r+drag*2.;
	float bed=(1.-smoothstep(.21,.913,distance_))*focus*fade;
	vec3 color=mix(vec3(.008,.005,.031),vec3(.106,.036,.214),haze);
	float alpha=bed*.64;
	vec2 f=p/(.73+.31*focus+.44*bloom);
	float l=length(f);
	// Same inward-to-outward ordering as the printed talisman.
	float angle=a+PI*.625;
	// Eight groups of three strokes. Only the broken lines have a central gap.
	float side=fract(angle/TAU)*8.;
	int house=int(floor(side));
	int codes[8]=int[8](7,6,2,4,0,1,5,3);
	float az=(fract(side)-.5)*TAU/8.;
	vec2 q=l*vec2(sin(az),cos(az));
	float mark=0.;
	for(int i=0;i<3;i++){
		float n=float(i);
		float closed=float((codes[house] >> i) & 1);
		mark+=line(q.y-.412-.043*n,.0091)*line(q.x,.095)*max(closed,smoothstep(.014,.026,abs(q.x)));
	}
	float circle=line(l-.58+drag*.105,.006)*(.5+.52*haze)+line(l-.348+drag*.06,.005);
	vec2 mark_uv=f*vec2(3.28,1.54)+.5;
	float glyph=texture(paper,mark_uv).a*float(l<.342);
	float written=1.-smoothstep(focus-.12,focus+.01,mark_uv.y);
	float ink=clamp((.44*circle+.89*mark+glyph*written*1.58)*fade*focus*(.19+1.32*smoothstep(.265,.737,haze)),0.,1.);
	vec3 print_color=mix(vec3(1.13,.617,.108),vec3(.97,.074,.021),glyph);
	color=mix(color,print_color+vec3(.22,.44,.75)*hit,ink);
	alpha=max(alpha,.86*ink);
	float branches=fb(vec2(a*12.,r*6.+seed))*.67+.33*fb(vec2(a*39.,r*7.-seed));
	float front=.04+.75*pow(smoothstep(.0,.336,bloom),.4);
	float wave=line(r+drag*.56-front,.014)*(1.-smoothstep(.013,.259,bloom))*(.21+.87*haze);
	float star=exp2(-r*(13.+8.*branches))*(2.71+1.19*haze);
	float fields=max(.0,1.-r*1.56)*pow(branches,5.)*4.;
	float heat=(1.-low*.59);
	color+=heat*(vec3(.27,.486,1.27)*(hit*star+wave+hit*fields)+vec3(1.31,1.31,.762)*hit*exp(-r*37.));
	alpha=max(alpha,min(1.,wave+hit*(star+.23*fields)));
	ALBEDO=color;
	ALPHA=alpha*stroke.z*(1.-smoothstep(.87,1.,r));
}
