shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://rift/presentation/prime_light.gdshaderinc"
uniform vec3 shoulder;
uniform vec3 elbow;
uniform vec3 wrist;
uniform vec3 drag;
uniform float hand=1.;
uniform float take_up=0.;
varying vec3 place;
varying vec3 silk_normal;
varying float weave;
varying float type_id;

vec3 section(float u,float v,float inside,float rim){
	float a=TAU*u;
	float h=smoothstep(.32,.64,v);
	vec3 cuff_at=wrist-normalize(wrist-elbow)*take_up;
	vec3 fore=cuff_at-elbow;
	vec3 upper=elbow-shoulder;
	vec3 e=normalize(mix(upper,fore,h));
	// A meridian in the elbow's plane stays continuous when the forearm
	// passes through the vertical. Gravity only pulls on the loose hem.
	vec3 axis=normalize(cross(upper,fore));
	vec3 across=normalize(cross(axis,e));
	vec3 out_=across*cos(a)+axis*sin(a);
	vec3 centre=mix(shoulder+upper*2.*v,cuff_at-fore*2.*(1.-v),h);
	float opening=smoothstep(.0,.183,v);
	float fullness=smoothstep(.1,.82,v);
	float radius=(67.+5.*sin(v*PI)-17.*fullness);
	float angle=a+.11*sin(v*4.31+hand)+v*.217;
	float folds=sin(angle*6.+2.3*v)+.63*sin(11.*angle-5.*v)+.23*sin(18.*angle+5.*v);
	folds+=.628*sin(angle*3.-v*6.4);
	float creases=(sin(56.*v+sin(a*2.)*3.)+sin(37.*v-.51*cos(5.*angle)))*bell(v-.45,.27);
	radius+=5.99*folds+2.26*creases;
	radius-=inside*4.55;
	float cuff=.933+.067*sin(a*5.+1.);
	vec3 loose=vec3(.0,-1.04,0.)+drag*.008;
	loose-=e*dot(e,loose)*.839;
	float weight=pow(clamp(.5+.5*dot(normalize(loose),out_),0.,1.),1.4);
	float hem=weight*(68.+56.*smoothstep(.19,.92,v));
	centre+=sin(v*PI)*drag*.325+drag*weight*fullness*.37;
	vec3 sag=(hem*.98+11.*sin(2.*angle))*loose;
	centre+=e*folds*mix(5.,2.,v);
	return centre+opening*(sag*cuff+out_*radius+e*weight*15.*v)-e*(1.-opening)*39.;
}

void vertex(){
	type_id=round(UV2.x*24.);
	float inside=type_id==2.?UV2.y*4.:type_id;
	float u=UV.x;
	float v=UV.y;
	place=section(u,v,inside,type_id);
	vec3 dx=section(u+.003,v,inside,type_id)-place;
	vec3 dy=section(u,v+.004,inside,type_id)-place;
	silk_normal=normalize(cross(dx,dy)+vec3(0.,.000005,0.));
	weave=sin(6.*TAU*u+v*5.+sin(v*4.31+hand));
	VERTEX=place;
}

void fragment(){
	float u=UV.x;
	float v=UV.y;
	vec3 n=normalize(silk_normal);
	float alcove=.39+.61*smoothstep(.01,.29,v);
	float folds=.85+.138*weave+.13*ink(UV*vec2(61.,34.))+.084*ink(UV*vec2(313.,89.));
	float stripe=1.-smoothstep(.184,.206,v)+smoothstep(.808,.823,v);
	float bands=bell(v-.174,.009)+bell(v-.214,.004)+bell(v-.811,.007)+bell(v-.848,.005)+bell(v-.986,.011);
	float embroidery=abs(fract(19.*u+.36*cos(43.*v+4.*sin(18.*u)))-.5);
	float thread=bell(embroidery-.13,.043)*bell(v-.913,.056);
	vec3 bronze=vec3(.086,.04,.019);
	vec3 flax=vec3(.476,.288,.145);
	vec3 key=vec3(1.488,.731,.149);
	vec3 color=mix(flax,bronze,min(stripe,1.))*folds*alcove;
	if(type_id==1.)color=vec3(.131,.044,.021)*smoothstep(.73,1.,v);
	if(type_id==2.)bands=1.;
	color=gild(color,n,VIEW,place,.166+.128*stripe,.439);
	ALBEDO=color+key*(.009+bands*.717+thread*.24)*(.683+.28*folds);
}
