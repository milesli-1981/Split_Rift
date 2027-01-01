shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, fog_disabled;


instance uniform vec4 flight=vec4(0.,0.,1.,0.); // time, side-slip, visibility, calling
instance uniform vec4 ritual=vec4(0.); // stoop, lift, stack, restraint
varying vec3 rest;
varying float free_edge;

void vertex(){
	rest=VERTEX;
	float t=flight.x;
	float k=UV.y;
	free_edge=k;
	if(k>0.){
		float loose=k*k*(1.-.28*ritual.w);
		float phase=6.1*t-4.7*k+3.7*VERTEX.x;
		float hem=1.-step(.5,abs(UV.x-6.));
		VERTEX.x+=loose*(.061*sin(phase)-.158*flight.y)*(.43+.57*hem);
		VERTEX.y+=loose*(.018*cos(phase*1.38)+.087*abs(flight.y)*hem);
		VERTEX.z+=loose*(.049*cos(phase)+.061*hem*sin(3.68*t));
	}
}
float oval(vec2 q,vec2 a){
	float v=length(q/a);
	return 1.-smoothstep(.82,1.08,v);
}
vec3 paint_face(vec2 q){
	// A rice-paste mask. The two strokes at the corners of the eyes and
	// the vermilion brow mark remain legible as the head inclines.
	vec2 m=vec2(abs(q.x),q.y);
	vec3 face=vec3(.80,.811,.716);
	float rouge=oval(m-vec2(.66,-.39),vec2(.24,.169));
	face=mix(face,vec3(.779,.045,.064),.86*rouge);
	float signet=abs(q.x)*1.28+abs(q.y-.375)*.751;
	face=mix(face,vec3(.792,.016,.028),1.-smoothstep(.108,.143,signet));
	float dx=m.x-.437;
	float shut=.106+(.052+.012*sin(4.*flight.x))*ritual.y;
	float eye=oval(vec2(dx,m.y+.132-1.27*dx*dx-.162*dx),vec2(.299,shut));
	float brow=oval(vec2(dx,m.y-.118+.77*dx*dx-.08*dx),vec2(.189,.035));
	face=mix(face,vec3(.017,.008,.023),max(eye,brow));
	float smile=oval(vec2(q.x,q.y+.627-.98*q.x*q.x),vec2(.228,.055));
	float drop=oval(m-vec2(.518,-.313),vec2(.037,.129));
	return mix(face,vec3(.255,.012,.027),max(smile,drop));
}
void fragment(){
	float t=flight.x;
	float alpha=flight.z;
	float bright=flight.w;
	vec3 rgb=vec3(0.);
	float id=floor(UV.x+.5);
	vec3 n=normalize(NORMAL);
	float key=max(0.,dot(n,normalize(vec3(-.43,.68,.79))));
	float rim=pow(1.-clamp(abs(n.z),0.,1.),2.4);
	float glint=pow(max(.0,dot(n,normalize(vec3(-.34,.58,.89)))),18.);
	vec3 cold=vec3(.061,.349,.396)*(.66+.42*bright);
	vec3 base=vec3(.049,.217,.264);
	float shine=.036;
	if(id==1.){
		base=vec3(.009,.014,.042);
		shine=.092;
		rim*=.43;
	}else if(id==2.){
		base=vec3(.374,.014,.019);
		shine=.17;
		rim*=.31;
	}else if(id==3.){
		base=vec3(.672,.688,.572);
	}else if(id==4.){
		base=rest.z>.058 ? paint_face(rest.xy/.108) : vec3(.88,.78,.67);
		key=.53+.51*key;
		rim*=.39;
	}else if(id==5.){
		base=vec3(1.,.493,.082);
		shine=.95;
	}else if(id==6.){
		float k=free_edge;
		float wind=sin(rest.x*38.+14.*k+t*5.1);
		base=mix(vec3(.036,.204,.246),vec3(.078,.519,.534),smoothstep(.0,.74,k));
		alpha*=(1.-smoothstep(.23,.964,k+.046*wind))*(.923+.071*wind);
		rim+=k*.64;
	}else if(id==7.){
		base=mix(vec3(.041,.203,.252),vec3(.204,.476,.469),smoothstep(.01,.178,rest.y));
	}else if(id==8.){
		base=vec3(1.,.874,.596);
		if(length(rest.xz)<.026)base*=.15;
		key=.91;
		alpha*=ritual.z;
	}
	vec3 fill=vec3(.424,.571,.644)+vec3(.703,.541,.405)*key;
	rgb=base*fill+rim*cold+vec3(.59,.83,.86)*shine*glint;
	rgb+=max(0.,-n.y)*.154*bright*cold;
	if(alpha<.002)discard;
	ALBEDO=rgb;
	ALPHA=alpha;
}
