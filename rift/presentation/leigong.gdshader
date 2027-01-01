shader_type spatial;
render_mode unshaded,cull_disabled;
instance uniform vec4 storm=vec4(0.);
varying vec3 dye;
varying float group;
varying vec3 local;

void vertex(){
	group=round(UV2.x);
	dye=COLOR.rgb;
	local=VERTEX;
	float flow=UV2.y;
	if(group==4.){
		float angle=storm.x*4.18+3.3*flow+.4*sign(VERTEX.x);
		VERTEX.y+=flow*(.054*sin(angle)+.103*storm.y-.082*storm.z);
		VERTEX.z+=flow*.112*cos(angle);
	}
	if(group==5.){
		VERTEX.y+=.024*sin(VERTEX.x*5.6+storm.x*2.7);
	}
}

void fragment(){
	vec3 n=normalize(NORMAL);
	if(n.z<0.)n=-n;
	float key=dot(n,normalize(vec3(-.62,.79,.71)));
	float fill=.44+.61*key;
	float rim=pow(max(.0,1.-n.z),2.28);
	float spec=pow(max(.0,dot(n,normalize(vec3(-.37,.54,.76)))),17.);
	vec3 metal=vec3(1.,.562,.165);
	vec3 cold=vec3(.27,.715,1.);
	vec3 paint=pow(max(vec3(.0),dye),vec3(2.12));
	// Broad areas keep brush streaks when seen up close. At game scale
	// the same surfaces read as large blocks of lacquer, patina and silk.
	float grain=sin(dot(local,vec3(115.,163.,32.))+.87*sin(local.y*93.4));
	float scratch=sin(dot(local,vec3(228.,-185.,126.))+1.93*grain);
	float tooth=.953+.052*grain+.036*scratch;
	vec3 c=paint*(max(.154,fill)+.067*storm.y)*tooth;
	float wash=storm.z;
	if(group==1.){
		float patina=.77+.194*sin(n.y*8.+local.x*2.)+.062*scratch;
		c=c*patina+metal*(spec*.98+.125*rim)+cold*(.092*max(.0,-key));
	}else if(group==2.){
		float edge=abs(UV.x-.5);
		float stroke=.771+.083*sin(edge*51.-19.*UV.y)+.072*sin(UV.y*163.+edge*46.);
		c*=stroke;
		c+=cold*(rim*.117+.186*wash+.037*storm.y)*UV.y;
	}else if(group==3.){
		c+=metal*(.22+.39*storm.y)+vec3(.33,.28,.156)*wash;
	}else if(group==4.){
		c+=vec3(.216,.026,.007)*rim;
	}else if(group==5.){
		c+=cold*rim*.132;
	}else if(group>=10.){
		float lit=smoothstep(.025,.241,storm.y-.342*abs(group-12.));
		float radius=length(UV);
		float ring=1.-smoothstep(.0,.11,abs(radius-fract(storm.x*3.)));
		float edge=1.-smoothstep(.012,.044,abs(radius-.828));
		c+=metal*(lit*(.144+.432*ring)+.21*wash+.45*edge)*(1.-.39*radius);
		c+=vec3(.19,.018,.0)*lit;
	}
	c+=vec3(.064,.099,.147)*rim*(.38+.51*storm.y)+.081*cold*wash;
	c=mix(c,vec3(1.,.78,.47),storm.w*.69);
	ALBEDO=c;
}
