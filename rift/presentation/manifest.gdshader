shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled;
#include "res://rift/presentation/immortal.gdshaderinc"
uniform int role=1;
instance uniform float part=0.;
varying vec2 screen;
varying float power;
varying float shade;
varying float phase;

void vertex(){
	float t=verse.x;
	float i=part;
	float x=UV.x;
	float y=UV.y;
	float s=y*2.-1.;
	float k=1.-2.*mod(i,2.);
	vec3 p=vec3(0.);
	power=1.;
	shade=1.;
	phase=t;
	if(role==1){
		// The shock is the edge of the train, crossing the same frame as
		// the sweep. No second umbrella covers the actors on the field.
		float wave=smoothstep(.726,1.242,t);
		float angle=TAU*x+.61*wave;
		float curl=sin(9.*angle+4.17*y);
		vec2 d=vec2(cos(angle),sin(angle));
		float r=67.+476.*wave+(y-.5)*(51.-21.*wave)+curl*6.3;
		vec2 hub=mix(verse.yz,vec2(400.,462.),smoothstep(.48,.755,t));
		p=vec3(hub+r*d*vec2(1.,.94),.0);
		power=arc_time(t,.729,.783,.814,1.229);
		shade=.62+.24*cos(angle+1.9)+.11*curl;
		phase=wave*.39;
	}else if(role==2){
		// Four successive bolts strike through a tilted thunder seal.
		float down=smoothstep(.325,.515,t);
		float echo=smoothstep(.516,1.162,t);
		vec2 q=(UV-.5)*(156.+94.*down+164.*echo);
		float a=.52-.602*down+.21*echo;
		q=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*q;
		float pitch=.17+.76*down-.24*echo;
		p=vec3(409.+q.x,184.+344.*down-78.*echo+q.y*cos(pitch),q.y*sin(pitch));
		power=arc_time(t,.119,.339,.683,1.124);
		phase=echo;
	}else if(role==3){
		// Two paws in opposite directions, three curved cuts per paw.
		float j=mod(i,3.)-1.;
		float side=i<3.?1.:-1.;
		float dt=t-(i<3.?.398:.733)-.019*j;
		float u=clamp(dt/.28,0.,1.);
		float v=x*(1.-(1.-u)*(1.-u));
		float wide=(14.+23.*sin(PI*v))*sin(PI*x);
		p=vec3(399.+side*(279.-(540.+25.*j)*v-131.*sin(PI*v)+j*66.+s*wide),
			227.+(449.+33.*j)*v+39.*sin(PI*v)+j*24.+s*wide*.51,83.*sin(PI*v));
		power=arc_time(dt,0.,.063,.214,.64);
		phase=v;
	}else if(role==4){
		// Molten tongues have a heavy leading drop and a trailing thread.
		float j=fract(i*.618);
		float dt=t-.558-.106*fract(i*.371);
		float u=clamp(dt*(1.45+.51*j),0.,1.);
		float v=u*(.08+.92*x);
		float a=i*2.4+.59*v;
		float r=(414.+159.*j)*v*(2.-v);
		float wide=s*(8.+31.*j)*sin(PI*x)*(.46+x);
		p=vec3(400.+cos(a)*r-sin(a)*wide,422.+sin(a)*r*.73-186.*v+281.*v*v+cos(a)*wide,202.*v*j);
		power=arc_time(u,.0,.161,.48,1.);
		phase=j;
	}else{
		// Staggered breaking waves. The lip pitches towards the viewer.
		float dt=t-.354-.245*i;
		float u=clamp(dt/.936,.0,1.);
		float a=x*6.6-3.79*u+i*1.23;
		float h=sin(a)*45.+13.*sin(a*2.64+u*7.)+79.*(x-.5);
		float lip=sin(PI*(.188+.812*y));
		p=vec3(800.*x-24.*sin(y*PI)*cos(a),698.-542.*u+h+183.*y-36.*lip,118.*lip);
		power=arc_time(u,.0,.235,.596,1.);
		phase=u;
	}
	screen=p.xy;
	VERTEX=vec3((p.x-400.)*.01,(450.-p.y)*.01,p.z*.006);
}

float boxline(vec2 p,float r,float w){
	return wisp(max(abs(p.x),abs(p.y))-r,w);
}
// Compact seal-script rain radical over a field.
float thunder_mark(vec2 p){
	vec2 q=abs(p);
	float a=step(q.x,.26)*step(abs(p.y+.303),.017);
	a+=step(q.x,.325)*step(abs(p.y+.222),.016);
	a+=step(abs(q.x-.309),.016)*step(abs(p.y+.158),.072);
	a+=step(q.x,.017)*step(abs(p.y+.163),.147);
	a+=step(abs(q.x-.155),.068)*step(abs(abs(p.y+.112)-.045),.014);
	vec2 v=abs(p-vec2(0.,.174));
	a+=step(v.x,.26)*step(min(abs(v.y-.138),v.y),.015);
	a+=step(v.y,.15)*step(min(abs(v.x-.245),v.x),.016);
	return min(1.,a);
}
void fragment(){
	if(power<.002||screen.x<2.||screen.x>798.||screen.y<92.||screen.y>885.)discard;
	float t=verse.x;
	float x=UV.x;
	float y=UV.y;
	float s=abs(2.*y-1.);
	vec3 gold=vec3(1.72,.79,.16);
	vec3 frost=vec3(1.57,1.61,1.52);
	vec3 col=vec3(0.);
	float alpha=power;
	float n=cloud_ink(screen*.047+vec2(-2.,6.)*t);
	if(role==1){
		float rib=wisp(abs(fract(x*20.+.5)-.5),.025);
		float flower=sin(x*TAU*20.)*sin(46.*y);
		float petals=abs(fract(x*10.)-.5);
		float petal=wisp(length(vec2(petals,y-.694))-.095-.026*cos(atan(y-.694,petals+.0001)*5.),.009);
		float lace=wisp(y-.863-.033*flower,.009)+wisp(y-.968,.009);
		float brass=lace*.45+rib*.27+wisp(y,.042)+.55*petal+.39*wisp(y-.607,.006);
		vec3 silk=mix(vec3(.091,.001,.006),vec3(.83,.012,.019),.32+.57*y+.11*n);
		col=silk*shade+gold*brass*(.42+.87*wisp(t-.786,.072));
		alpha*=pow(max(.0,sin(y*PI)),.743)*(.42+.38*n)*(1.-.44*verse.w);
	}else if(role==2){
		vec2 q=UV-.5;
		float frame=boxline(q,.373,.006)+boxline(q,.412,.008)+boxline(q,.45,.004);
		float ink=thunder_mark(q);
		float glow=wisp(max(abs(q.x),abs(q.y))-.396,.089);
		col=vec3(.066,.014,.143)+gold*(.79*ink+.42*frame)+vec3(.153,.061,.508)*glow;
		col+=frost*(ink+glow)*(.29*wisp(t-.52,.054)+.17*wisp(t-.786,.041));
		alpha*=clamp(ink+frame+glow+.546*(1.-step(.399,max(abs(q.x),abs(q.y)))),0.,1.);
	}else if(role==3){
		float claw=wisp(s,.103)+wisp(s-.33,.032)*n;
		col=vec3(.004,.039,.023)+vec3(.36,.86,.21)*wisp(s-.53,.19)*n+frost*claw*1.66;
		alpha*=(1.-smoothstep(.461,1.,s))*smoothstep(.0,.17,x);
	}else if(role==4){
		float core=wisp(s,.175+.26*n);
		col=mix(vec3(1.27,.067,.001),vec3(2.,1.49,.389),core*x)+gold*core;
		alpha*=smoothstep(.0,.54,x)*(1.-smoothstep(.34,.98,s));
	}else{
		float foam=mist(vec2(x*31.+phase*3.,y*7.3+phase*3.));
		float edge=y-.29+.33*(foam-.5)+.075*n;
		float spray=wisp(edge,.024)*(.38+.82*n)+wisp(edge-.109,.017)*n;
		float silk=wisp(edge-.29-.08*sin(21.*x),.013)*foam;
		col=mix(vec3(.006,.093,.186),vec3(.012,.46,.52),foam)+frost*(spray+silk+.17*wisp(edge,.138));
		alpha*=smoothstep(-.123,.014,edge)*(1.-smoothstep(.087,.696,edge))*.941;
	}
	float pilot=smoothstep(27.,127.,length(screen-seal_at.xy));
	float margin=smoothstep(2.,43.,min(screen.x,800.-screen.x));
	ALBEDO=col;
	ALPHA=clamp(alpha*margin*(.21+.79*pilot)*(1.-.57*verse.w),0.,1.);
}
