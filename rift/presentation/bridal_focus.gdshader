shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled,shadows_disabled;
instance uniform vec4 wick=vec4(0.);

// Opaque, ink-coloured edge at the foot so the count reads on white mist.
// Two flame tongues and a small floating cinder share one breath.
float flame(vec2 q,float h,float w,float phase){
	float v=clamp(-q.y/h,0.,1.);
	float bend=sin(phase+v*6.9)*.082+cos(phase*.73+v*9.)*.034;
	float tip=v*v;
	float x=q.x+bend*(.16+1.48*tip);
	float r=w*sqrt(max(0.,4.*v*(1.-v)))*(1.24-1.18*v);
	return max(abs(x)-r,max(-h-q.y,q.y));
}

void fragment(){
	float phase=wick.x*(3.74-1.65*wick.z);
	float impact=wick.y*(1.-.54*wick.z);
	vec2 p=UV-.5;
	p.x*=wick.w<.5?-1.:1.;
	float bend=.022*sin(phase*.84+wick.w);
	float h=.586+bend+.024*impact;
	float head=flame(vec2(p.x,p.y-.211),h,.203,phase);
	float curl=flame(vec2(p.x-.126+.25*p.y,p.y-.144),.374-bend,.071,phase+1.94);
	float body=min(head,curl);
	float aa=max(.008,fwidth(body)*.69);
	float mask=1.-smoothstep(-aa,aa,body);
	float border=1.-smoothstep(.009,.043+aa,body);
	float core=1.-smoothstep(-.008,.028,flame(vec2(p.x+.008,p.y-.184),.302,.093,phase+.12));
	float fog=exp2(-dot(p*vec2(1.1,1.),p*vec2(1.1,1.))*19.);
	vec3 colour=vec3(.014,.29,.36);
	colour=mix(colour,vec3(.006,.042,.083),border);
	vec3 blue=mix(vec3(.042,.193,.48),vec3(.047,.77,.79),smoothstep(-.3,.06,p.y));
	colour=mix(colour,blue*(.86+.22*impact),mask);
	colour=mix(colour,vec3(.71,1.32,1.27),core);
	float lift=fract(wick.x*1.14);
	float speck=(1.-smoothstep(.012,.043,length(p-vec2(-.213+.042*sin(phase),-.043-.32*lift))))*sin(3.14159*lift);
	colour+=vec3(.53,.96,.97)*speck;
	ALBEDO=colour;
	ALPHA=max(max(.72*border,.98*mask),max(fog*(.52+.33*impact),speck));
}
