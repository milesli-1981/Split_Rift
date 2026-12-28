shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
// One folded red petal, an entire spider lily, or a red lantern seed.
instance uniform vec4 stem=vec4(0.);
float stroke(float d,float w){float a=.004+.52*min(.18,fwidth(d));return 1.-smoothstep(w-a,w+a,abs(d));}
float orb(vec2 p,float r){return stroke(length(p),r);}
mat2 rotate(float a){return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));}

void fragment(){
	float t=stem.x;
	float k=stem.y;
	bool flower=stem.z>.5;
	float calm=1.-.38*stem.w;
	vec2 p=(UV-vec2(.5,.284))*vec2(3.6,6.32);
	float r=length(p);
	vec3 dark=vec3(.049,.001,.007);
	vec3 red=vec3(.896,.004,.029);
	vec3 rose=vec3(1.26,.137,.124);
	vec3 gold=vec3(1.41,.758,.262);
	vec3 col=vec3(.076,.002,.009);
	float shine=exp2(-3.1*r);
	float alpha=shine;
	// A thread bends after the petal. Its tip drops out before the next one.
	float h=clamp(p.y*.236,.0,1.);
	float tail=p.x-h*(.43*sin(7.2*h-t*4.8+k)+.31*sin(4.*h-t*3.+k));
	float taper=smoothstep(-.16,.39,p.y)*(1.-smoothstep(.16,.98,h));
	float thread=stroke(tail,.014+.008*(1.-h))+.37*stroke(tail-.47*h,.013);
	float haze=exp2(-abs(tail)*6.);
	col+=taper*(red*(thread+haze*.33)+rose*thread*.35);
	alpha=max(alpha,taper*(.31*haze+thread*.88));
	if(flower){
		// Recurved petals, curled stamens and pale anthers.
		float edge=.0;
		float pollen=.0;
		float knot=.0;
		vec2 uv=rotate(.824*t+k)*p;
		for(int i=0;i<8;i++){
			float s=float(i);
			vec2 q=rotate(.785398*s)*uv;
			float y=q.y;
			float u=y+.17*sin(t*2.36+s);
			float x=q.x-.641*y+.63*y*y+.37*y*y*y;
			float f=smoothstep(-.15,.12,y)*(1.-smoothstep(.646,.86,y));
			float w=.023+.152*max(.0,sin(y*4.07));
			float petal=stroke(x,w)*f;
			knot=max(knot,petal*(.447+.368*sin(s*7.+t)+.35*y));
			edge=max(edge,stroke(x-w*.75,.036)*f);
			vec2 pt=rotate(.307)*q;
			float v=pt.y;
			float curl=.376*v-.39*v*v+.051*sin(3.8*v+t*3.13+s);
			float tip=1.08+.21*sin(t*2.36+s);
			pollen+=stroke(pt.x-curl,.011)*smoothstep(.29,.77,v)*(1.-smoothstep(tip-.065,tip,v));
			pollen+=orb(vec2(pt.x-curl,(v-tip)*.72),.048);
		}
		float rim=exp2(-abs(r-.59)*5.6);
		col+=red*(knot+rim*.25)+rose*.74*edge+gold*pollen;
		col+=vec3(.957,.033,.026)*(.196+.182*cos(5.*t))*rim;
		alpha=max(alpha,max(edge+pollen,knot*2.+.56*rim));
	}else{
		vec2 q=rotate(.62*sin(13.*t+k))*p;
		q.x+=.37*q.y*q.y+.063*sin(16.*t+k);
		float u=(q.y+.93)*.647;
		float width=.057+.492*max(.0,sin(u*PI))*(.56+.44*abs(cos(t*7.21+k)));
		float shape=(1.-smoothstep(.86,.956,u))*smoothstep(-.013,.156,u+.146*abs(q.x));
		float notch=smoothstep(-.023,.075,u-.17+.54*abs(q.x));
		float fold=stroke(q.x,width)*shape*notch;
		float spine=stroke(q.x+.157*sin(4.77*u),.044)*shape;
		float rim=stroke(q.x+width*.766,.052)*shape;
		col=mix(col,dark+red*(.45+.54*(1.-u)),fold);
		col+=(spine*rose*.34+gold*rim*.43)*notch;
		alpha=max(alpha,fold+rim);
	}
	col+=red*shine*.47+gold*exp2(-9.*r)*.89;
	ALBEDO=col*calm;
	ALPHA=clamp(alpha,.0,1.)*smoothstep(.0,.036,UV.y)*(1.-smoothstep(.932,1.,UV.y));
}
