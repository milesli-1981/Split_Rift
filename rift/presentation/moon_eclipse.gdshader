shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://rift/presentation/moon_motion.gdshaderinc"
uniform sampler2D pelt : source_color, filter_linear_mipmap, repeat_disable;

void vertex(){
	float k=round(UV.x);
	float seed=UV.y;
	float t=moon.x;
	vec3 v=VERTEX;
	strand=vec3(k,seed,1.);
	dye=COLOR.rgb;
	rest=VERTEX;
	if(k==22.){
		v.x-=.047*sin(t*1.87+seed*58.8)+(.08+.46*seed)*pose.x+.31*pose.y+.14*beat.z*pose.x;
		v.y+=.078*cos(t*1.73+seed*69.4)+.118*moon.y;
		v.z+=.127*sin(1.4*t+seed*19.);
	}
	VERTEX=v;
}
void fragment(){
	bool mote=strand.x>21.5;
	float k=UV2.x;
	float y=UV2.y;
	float t=moon.x;
	float stone=noise21(rest.xy*38.)*.29+noise21(rest.xy*17.)*.44+noise21(rest.xy*83.)*.27;
	// Pick up the broken ivory wash on the original crescent. The moon
	// itself stays still; only the cloud in front and the loose flecks move.
	float angle=(y-.5)*3.71;
	float span=max(.0,sin(3.14159*y));
	vec2 point=vec2(995.6,143.75)+121.4*vec2(cos(angle),sin(angle));
	point-=vec2(26.*pow(span,1.34),11.*sin(angle)*span)*k;
	vec3 marble=texture(pelt,point/vec2(1536.,1024.)).rgb;
	float frost=smoothstep(.15,.76,marble.r);
	float cuts=smoothstep(.0,.31,.921-k+.84*(stone-.49)+.21*(frost-.44));
	float phase=clamp((.03+.69*beat.z)*pose.x+(.23+.27*beat.y+.89*beat.z)*pose.y+.56*beat.z*pose.z,.0,1.);
	float shine=1.-smoothstep(.19,.93,k+.79*phase);
	vec3 silver=mix(vec3(.345,.517,.69),vec3(1.01,.85,.64),stone+.17);
	vec3 shade=mix(silver,marble, .67*frost+.15)*(.59+.46*stone+.23*shine);
	shade+=vec3(.47,.433,.364)*(1.-smoothstep(.0,.096,k))+.13*pose.x;
	float vapor=1.-smoothstep(.0,.79,phase*1.42-k*.28-(1.-y)*.42);
	vapor*=smoothstep(.18,.55,t);
	float alpha=.91*cuts*(.103+.897*vapor);
	if(mote){
		alpha=.215+.572*pow(abs(cos(2.83*t+strand.y*29.)),5.);
		shade=vec3(1.05,.854,.638)*(.87+.48*beat.z*pose.x);
	}
	ALBEDO=shade;
	ALPHA=alpha;
}
