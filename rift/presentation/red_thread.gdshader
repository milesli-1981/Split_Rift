shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
// Single petals for regular shots and the lantern volley.
instance uniform vec3 stem=vec3(0.);
float stroke(float d,float w){float a=.004+.52*min(.18,fwidth(d));return 1.-smoothstep(w-a,w+a,abs(d));}
mat2 rotate(float a){return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));}

void fragment(){
	float t=stem.x;
	float k=stem.y;
	float calm=1.-.38*stem.z;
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
	col+=red*shine*.47+gold*exp2(-9.*r)*.89;
	ALBEDO=col*calm;
	ALPHA=clamp(alpha,.0,1.)*smoothstep(.0,.036,UV.y)*(1.-smoothstep(.932,1.,UV.y));
}
