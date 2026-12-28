shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://rift/presentation/prime_light.gdshaderinc"
uniform vec3 tail;
uniform vec3 temple;
uniform vec3 knot;
uniform vec3 gale;
uniform float mode=0.;
varying vec3 place;
varying float id;
varying float sheen;

vec3 path(float f,float k){
	float t=grip.w;
	float a=mod(k*2.384,TAU);
	float seed=fract(k*.6287+.346);
	float len=.65+seed*.56;
	float lag=t-f*.219;
	float sling=smoothstep(.65,1.015,lag)-.45*smoothstep(1.04,1.69,lag);
	float echo=sin(lag*5.+a+f*4.);
	float twist=sin(lag*4.-6.61*f+a*.39);
	if(mode>1.5){
		// Sword tassel, in the wake of the pommel.
		return tail+f*(gale+vec3(16.*echo,-108.+17.*twist,-21.+10.*echo))*len+
			vec3(13.*sin(a),5.*seed,14.*cos(a))*sin(PI*f)*.57;
	}
	if(k>=24.){
		// Two separate, fine locks lie over the shoulders.
		float s=mod(k,2.)<.5?1.:-1.;
		vec3 root=temple+vec3(s*39.-4.,14.*seed,-8.*s+18.);
		return root+vec3(s*(12.+8.*seed),-156.*len,55.)*f+
			vec3(13.*twist,-7.*echo,13.*sin(4.*f))*f+gale*f*f*.34;
	}
	bool sash=k>18.5;
	vec3 root=sash?knot:tail;
	vec3 end=vec3(242.-62.*sling,46.*seed-(sash?127.:79.)+45.*sling,-20.-72.*seed);
	float lift=sash?32.:61.;
	float y=lift*(cos(1.7*PI*f+lag*2.6+a*.21)*.6+echo*.42)+17.*sin(a)*f;
	vec3 start=vec3(-21.+cos(a)*34.,-94.+17.*sin(a),-62.);
	if(sash)start=vec3(24.,-16.,-31.);
	return root+start*(1.-pow(1.-f,3.))+end*len*f+
		vec3(18.*sin(4.*f+a),y-22.+52.*f,39.*twist)*smoothstep(0.,.71,f)+
		gale*pow(f,1.65);
}
void vertex(){
	id=floor(UV2.y*36.);
	float a=TAU*UV.x;
	float f=UV.y;
	vec3 p=path(f,id);
	vec3 axis=normalize(path(f+.003,id)-p);
	vec3 y=normalize(cross(axis,vec3(.043,.01,1.)));
	vec3 z=cross(axis,y);
	float thick=id<7.?16.9:(id==19. || id==21.?6.2:(id>23.?.80:1.26));
	if(mode>1.5)thick=id<3.?4.2:.83;
	float r=.1+thick*pow(max(.0,1.-f),.65)*(.84+.25*sin(id*8.));
	if(id<7.&&mode<1.)r*=1.+.47*sin(4.*f);
	vec3 n=cos(a)*y+sin(a)*z;
	place=p+r*n;
	sheen=sin(id+3.*a+5.*f);
	NORMAL=n;
	VERTEX=place;
}
void fragment(){
	vec3 n=normalize(NORMAL);
	vec3 color=id>18.5&&id<24.?vec3(.486,.214,.05):vec3(.064,.029,.018);
	if(mode>1.5)color=vec3(.021,.279,.208);
	vec3 glow=vec3(1.66,.751,.197);
	float trace=.005+(.031+.10*sheen)*smoothstep(.08,.53,UV.y);
	if(id>7.&&id<19.)trace+=.126;
	ALBEDO=gild(color,n,VIEW,place,.308,.427)+glow*max(.0,trace);
}
