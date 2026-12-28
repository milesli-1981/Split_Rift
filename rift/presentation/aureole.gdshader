shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
instance uniform vec4 spirit=vec4(0.);
instance uniform vec4 glow=vec4(0.);
float noise(vec2 p){
	vec3 v=fract(p.xyx*.1031);
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float fb(vec2 p){
	vec2 i=floor(p),u=fract(p);
	u=u*u*(3.-2.*u);
	return mix(mix(noise(i),noise(i+vec2(1.,0.)),u.x),mix(noise(i+vec2(.0,1.)),noise(i+vec2(1.)),u.x),u.y);
}
float mist(vec2 p){return .56*fb(p)+.266*fb(p*2.16)+.133*fb(p*4.46)+.061*fb(p*8.7);}
float line(float v,float w){float aa=.002+.5*min(.065,fwidth(v));return 1.-smoothstep(w-aa,w+aa,abs(v));}
void fragment(){
	vec2 p=(UV-.5)*2.;
	float r=length(p);
	float a=atan(p.y,p.x+.00001);
	float t=spirit.x;
	float id=spirit.y;
	float ready=spirit.z;
	float fired=spirit.w;
	float f=mist(p*vec2(3.46,4.12)+vec2(t*.34,t*.56));
	float v=mist(p*5.86+f+vec2(-t*.296,t*.373));
	float j=r+(f-.5)*.29;
	float bed=1.-smoothstep(.182,.857,j);
	float flame=.16+.76*smoothstep(.36,.796,v);
	vec3 tint=glow.rgb;
	vec3 c=vec3(.015,.004,.025)+tint*flame*.116;
	float alpha=bed*.94;
	float energy=.0;
	float hair=.0;
	if(id<.5){
		// Sword wake, torn vertically.
		vec2 q=p+vec2(.052*f,.18*v);
		float w=abs(fract(q.x*6.1+.5)-.5);
		float mark=line(w,.047)*smoothstep(-.51,.33,q.y)*(1.-smoothstep(.451,.89,q.y));
		hair=mark*(.15+.42*f);
		energy=exp2(-abs(w)*7.37)*flame*bed;
	}else if(id<1.5){
		float red=r-.46-.134*sin(a*3.+t*1.47)-.136*(v-.54);
		hair=line(red,.009)*smoothstep(.26,.67,f)+line(red+.074,.004)*v;
		energy=exp2(-abs(red)*8.)*v+flame*bed*.73;
		tint=vec3(.97,.009,.024);
	}else if(id<2.5){
		tint=vec3(.313,.266,.969);
		float angle=a+.36*t;
		float w=sin(angle*7.+.1)+.47*sin(19.*angle+t*2.);
		float arc=r-.398-.052*w+.173*(v-.31);
		hair=line(arc,.008)*flame+line(arc-.04,.004)*v;
		energy=.89*bed*v+exp2(-12.*abs(arc))*.64;
	}else if(id<3.5){
		// A broken moon nestled in the fox tails.
		float lens=length(p-vec2(.0,-.072));
		float lit=length(p-vec2(.115,-.139));
		float moon=(1.-smoothstep(.492,.50,lens))*smoothstep(.422,.435,lit);
		hair=.6*line(lens-.511,.0037);
		energy=moon*(.19+.62*v)+exp2(-abs(lens-.482)*17.)*.34;
	}else if(id<4.5){
		float d=abs(fract((a+t*.314)*1.27324+.5)-.5);
		float k=abs(r-.476);
		hair=line(1.14*k+.51*d-.118,.009)*v;
		energy=exp2(-k*8.)*flame;
	}else{
		float w=length(p*vec2(.817,1.716));
		for(int i=0;i<3;i++){
			float x=fract(t*.572+float(i)/3.);
			float h=w-.23-.57*x;
			hair+=line(h,.006)*(1.-x);
			energy+=exp2(-abs(h)*41.)*.293;
		}
	}
	float disk=line(j-(.29+.43*(1.-fired)),.012)*fired;
	float kindle=.74+.72*ready+.78*fired;
	float shine=hair*.831+energy*.79+disk;
	c+=tint*shine*kindle+vec3(1.23,1.08,.774)*hair*(.366+.4*ready);
	c+=tint*bed*glow.w*.54;
	ALBEDO=c;
	ALPHA=clamp(max(alpha,shine*.92),.0,1.)*(1.-smoothstep(.74,.991,r));
}
