shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
instance uniform vec2 stamp=vec2(0.);
float aa(float v,float w){float a=.001+.6*fwidth(v);return 1.-smoothstep(w-a,w+a,abs(v));}
void fragment(){
	float age=stamp.x;
	float turn=.32*sin(age*3.41);
	vec2 p=(UV-.5)*2.;
	float r=length(p);
	vec2 q=mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)))*p;
	q.x*=1.09+.091*sin(age*4.);
	float l=length(q);
	float cover=1.-smoothstep(.531,.572,l);
	float moon=stamp.y;
	float hot=.5+.5*sin(13.*l+q.x*5.+q.y*12.+age*3.7);
	vec3 shade;
	if(moon>.5) {
		float inner=length(q-vec2(.19,-.056));
		float crescent=smoothstep(.397,.449,inner);
		shade=mix(vec3(.009,.029,.116),vec3(.42,1.32,1.77),crescent);
		shade+=aa(l-.49,.014)*vec3(.139,.492,.85);
		shade+=vec3(.41,.69,.97)*smoothstep(.29,.57,l)*hot*.44;
	} else {
		// An old square-holed cash with a dark bronze side and a polished rim.
		vec2 x=abs(q);
		float hole=max(x.x,x.y);
		float angle=atan(q.y,q.x+.00001);
		float ramp=clamp(.61+sin(angle+1.3)+.51*hot,0.,1.);
		float raised=aa(l-.467,.043)+aa(hole-.148,.022);
		float side=max(x.x,x.y);
		float top=min(x.x,x.y);
		float seals=aa(side-.31,.011)*aa(top,.113)+aa(top-.076,.012)*aa(side-.33,.062);
		seals+=aa(side-.237,.015)*aa(top,.08)+aa(top,.018)*aa(side-.321,.075);
		shade=mix(vec3(.217,.046,.003),vec3(.672,.276,.017),ramp);
		shade=mix(shade,vec3(1.43,.738,.16),clamp((.54+.457*ramp)*raised+seals*.68,.0,1.));
		shade+=vec3(.68,.531,.216)*pow(hot,6.)*raised;
		shade*=.5+.5*(1.-smoothstep(.487,.543,l));
		cover*=smoothstep(.09,.14,hole);
	}
	float gleam=exp2(-14.*abs(l-.536));
	ALBEDO=shade*cover+mix(vec3(.929,.358,.019),vec3(.16,.62,1.),moon)*gleam*.59;
	ALPHA=clamp(cover+gleam,.0,1.);
}
