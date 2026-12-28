shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
instance uniform vec4 current=vec4(0.);
instance uniform vec3 air:source_color=vec3(.061,.111,.152);
instance uniform vec3 weather=vec3(0.);
instance uniform vec3 knots=vec3(0.);
instance uniform vec4 lens=vec4(1.,1.,1.,.0);
instance uniform vec3 socket=vec3(.0);
#include "res://rift/stages/lens.gdshaderinc"
varying vec2 bounds;
varying vec3 ink;
varying vec2 ribbon;
varying flat float mark;
void vertex(){
	float t=current.x;
	float id=current.y;
	vec3 p=VERTEX;
	float k=round(UV2.x);
	if(id==.0 && k==9.){
		float u=clamp(abs(p.z)/.88,.0,1.);
		float flap=.146+.78*sin(4.613*t-1.11*u+.38*p.x);
		float w=p.z;
		p.z=w*cos(flap);
		p.y+=abs(w)*sin(flap);
		p.x-=.057*u*u*(1.-cos(flap));
	}
	if(id==1.&&k==2.){
		float h=max(.0,-p.y-.18);
		p.x+=h*h*(.35*sin(3.*t+p.y*6.)+1.08*weather.x+weather.y*.51*sin(t*9.+p.y*5.));
	}
	if((id==2.||id==4.) && (k==10.||k==14.)){
		// A rigid hinge per shoot. UV is the base of the shoot in object
		// space. The petiole gets a second, faster, smaller rotation.
		float phase=4.3*UV.x+6.1*UV.y;
		float turn=.017*sin(t*2.6+phase)+.058*weather.x+.019*weather.y*cos(t*6.1+phase);
		if(k==10.){
			vec2 stem=vec2(UV2.y,(COLOR.a-.5)*4.);
			float roll=(.083+.22*weather.y)*sin(t*4.82+stem.x*13.1-stem.y*18.64);
			p.xy=stem+mat2(vec2(cos(roll),sin(roll)),vec2(-sin(roll),cos(roll)))*(p.xy-stem);
		}
		vec2 d=p.xy-UV;
		p.xy=UV+mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)))*d;
	}
	if(id==3.&&k>=11.){
		float u=UV2.y;
		float pull=knots[int(k)-11];
		float flutter=sin(5.78*t-u*6.11+k*1.73);
		float lift=sin(2.7*t+u*3.1+k);
		p.x+=u*(.152*flutter+.068*lift+.62*pull);
		p.y+=u*u*(.137+.39*abs(pull)+.062*lift);
		p.z+=u*((.13+.24*abs(pull))*flutter+.37*weather.y);
	}
	vec3 rel=(MODEL_MATRIX*vec4(p,1.)).xyz;
	vec3 world=socket+rel.xzy*vec3(100.,70.710678,70.710678);
	vec3 ray=sight(world,lens);
	float layer=street_depth(world.z)+(id==3.||id==5.?.03:0.);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*lane_point(ray,weather.z,layer);
	bounds=vec2(.01*ray.x,ray.z);
	ink=COLOR.rgb;
	mark=k;
	ribbon=UV;
	VERTEX=p;
}
void fragment(){
	if(abs(bounds.x)>3.999*bounds.y)discard;
	float board=bounds.x/bounds.y+4.;
	float id=current.y;
	float t=current.x;
	vec3 n=normalize(NORMAL);
	if(n.z<.0)n=-n;
	float sun=dot(n,normalize(vec3(-.377,.732,.56)));
	vec3 c=pow(max(ink,vec3(.0)),vec3(2.12))*(.63+.38*sun);
	if(id==.0)c*=.849;
	if(id==1. && mark==3.){
		vec2 h=ribbon*vec2(2.3,1.96);
		float heat=exp2(-dot(h,h)*1.94);
		float spark=.927+.021*cos(t*8.3)+.061*sin(4.3*t);
		float ribs=.93+.066*sin(96.*ribbon.y);
		float border=smoothstep(.27,.394,abs(ribbon.y));
		c=mix(vec3(.52,.027,.018)+vec3(1.69,.49,.187)*heat,vec3(.71,.073,.034),border)*spark*ribs;
	}
	if(id==3.){
		// Glancing furnace light on the lower halves of the iron rings.
		float heat=.81+.19*sin(t*4.7+board*3.3);
		float rim=pow(max(.0,1.-abs(n.z)),2.)*max(.0,-n.y+.21);
		c*=vec3(1.16,.951,1.18);
		c+=vec3(.371,.093,.027)*rim*heat*(mark<10.?.67:.29);
	}
	if(id==5.){
		float rift=.77+.17*sin(3.5*t+board*1.55);
		c*=vec3(.91,.752,.87);
		c+=vec3(.12,.031,.018)*max(-n.y,0.)*rift;
		if(mark>19.)c+=vec3(1.8,.5,.075)*rift*(mark==20.?1.:.245);
	}
	if(id==4.||id==2.){
		if(mark==10.){
			c*=id==4.?vec3(.81,.69,.76):vec3(.87,.94,.91);
			c+=vec3(.012,.021,.034)*pow(max(.0,1.-abs(n.z)),2.);
		}else if(mark==0.){
			float grain=sin(ribbon.x*58.+2.4*sin(ribbon.y*17.));
			c*=.68+.13*grain;
			c+=vec3(.02,.033,.059)*max(0.,n.y-.22);
		}
	}
	c=mix(c,air,current.z);
	ALBEDO=c*current.w;
}
