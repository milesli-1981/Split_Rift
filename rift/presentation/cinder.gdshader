shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, depth_test_disabled, fog_disabled;
#include "res://rift/presentation/flame_ink.gdshaderinc"

// All motion is addressed by duel age. A seek, a pause and a pooled
// projectile displaying the same state must produce the same flame.
instance uniform float burnout=0.;
instance uniform vec4 flow;   // seeded seconds, ignition, bend, hit
instance uniform vec4 fuel;   // family, sender, reduced effects, crossing
instance uniform vec3 temper; // returns, speed, amount burned away

// A single wind-swept barb with a broad root and a hooked, fraying end.
// It joins the fire at the leading edge, then peels away on one side.
float petal(vec2 p, float phase, float plume, float noise, float flare) {
	float v=clamp((p.y+.69)/plume,0.,1.);
	float bend=.34+.609*sin(v*2.82)+.23*v+.241*v*sin(5.37*v-.65*phase);
	float width=(.205+.135*sin(v*PI))*(1.-v*v)+.075*noise;
	float edge=p.x-bend-flare*v-.126*noise;
	float lip=width-abs(edge);
	lip=min(lip,(p.y+.73)*.78-.06*noise);
	return min(lip,(1.-v)*.83-.061+.08*noise);
}

void fragment() {
	// The origin is the combat centre. Back is positive in flight space.
	vec2 xy=vec2((UV.x-.5)*5.6,(.5-UV.y)*8.6+1.6);
	float aa=clamp(fwidth(xy.x)*.71,.009,.078);
	float rank=temper.x;
	float rush=temper.y;
	float hit=flow.w;
	bool low=fuel.z>.5;
	Kiln ink=flame_ink(fuel.x,rank);
	float ignition=flow.y;
	float stretch=(.71+.29*ignition)*(.96+.165*rush+.105*fuel.w);
	stretch*=1.-.27*abs(flow.z);
	if(low)stretch*=.78;
	float y=min(.0,xy.y)+max(.0,xy.y)/max(.46,stretch);
	float u=max(.0,y);
	float drag=smoothstep(-.68,1.61,y);
	float t=flow.x+.157*burnout;
	float s=t*(7.26+rank*.31);
	float x=xy.x/(1.+.51*burnout)-clamp(flow.z,-.91,.91)*smoothstep(.0,3.47,u);
	float whip=sin(y*2.04-s)+.51*sin(3.11*y-s*1.46+.57);
	float lean=drag*(.127+.041*u)*whip;
	x-=lean;

	// Advect three scales of broken brush strokes. Turbulence increases
	// behind the collision centre and is elongated in the slipstream.
	vec2 sample_at=vec2(x*1.67+.36*sin(.51*s),y*.933-s*.726);
	float swell=eddy(sample_at);
	float ripple=eddy(sample_at*vec2(2.39,1.67)+vec2(swell*1.79,-.19*s));
	float grit=eddy(vec2(x*9.737-1.17*ripple,y*3.251-s*1.968));
	float noise=swell+.53*ripple+.22*grit;
	float axis=x-(.145+.415*drag)*noise;
	float asym=.17*sin(s*.649)+.081*sin(y*4.25-s);
	float flicker=.79*noise+.34*ripple+.18*grit;
	float crosswind=.052*sin(x*7.89-s*.57)+.052*ripple;

	// Build the leading lip from overlapping jets. Keeping the centre
	// filled and the lip near -1 makes the true hit radius legible.
	float lead=y+1.019-.67*x*x-.133*abs(x)+crosswind;
	float shoulder=1.-abs(axis)-.112*u+.084*noise;
	float root=min(lead,shoulder);
	float join_lip=max(.0,.31-abs(lead-shoulder));
	root-=.795*join_lip*join_lip;
	float fork=abs(axis+.13*asym-.19*sin(y*2.77-s*.68));
	float body=min(root,.96-.208*u-.73*fork+.21*noise);
	body+=flicker*(.084+.345*drag);
	float rake=sin(6.2*axis+.86*y+.46*swell-s*.37);
	body-=(.067+.135*drag)*rake*smoothstep(.21,1.33,u);
	body-=.446*smoothstep(1.78,4.04,u);
	float flare=.041*rank+.31*hit;
	float wing=.126*rank+.26*rush;
	float left=petal(vec2(-x,y),s,2.47+wing+.548*sin(.636*s),noise,flare);
	float right=petal(vec2(x,y),s+2.13,2.79+wing+.617*sin(.594*s+2.13),-noise,flare);
	float sides=max(left,right);
	// Tongues climb out of the leading lip. Negative space separates each
	// tip from its neighbour well before the tail itself burns out.
	float split=smoothstep(.03,1.2,y)*(.5+.5*cos(7.6*x+2.4*y+.26*s+3.7*swell));
	sides+=.126*flicker-.080*split;
	float tongue=.39-.076*u-abs(axis-.24*sin(y*1.48-.7*s))+.235*flicker;
	tongue=min(tongue,.34*(4.15+.52*whip-y));
	tongue=min(tongue,.38+y*.53);
	float shape=max(body,max(sides,tongue));
	// A dry brush breaks each crest into fine fragments, but the flame
	// cannot erode all the way through the live part of the projectile.
	float cuts=sin(17.92*axis+4.5*noise-s*.81+cos(4.1*x-s*.37));
	float striae=(.072*cuts+.13*grit+.056*noise)*smoothstep(-.33,1.46,y);
	shape+=striae;
	shape=max(shape,min(.87-.84*abs(x)-.195*u,lead-.11)-smoothstep(.17,1.57,u));
	float soot=smoothstep(-.15,.19,shape);
	float solid=smoothstep(-aa,aa,shape);
	float fade=1.-smoothstep(2.35,4.98,u);
	float fire=solid*fade;

	// Unequal inner tongues rather than a spherical highlight. The darkest
	// cuts ride through the plume while the tips turn from white to amber.
	float curl=(.085+.155*drag)*sin(3.63*y-s*.69+3.43*noise);
	float keel=axis-.084-asym*.67-curl;
	float inner=.89-abs(keel)*1.56-.234*u;
	inner=min(inner,.827+1.05*y-.17*keel+.207*noise);
	float vein=.488-abs(keel+.388+.163*sin(2.57*y-s*.77))*.99-.122*u;
	vein=min(vein,.518+.71*y);
	float heat=max(inner,vein)+.332*flicker+.105*noise+.54*striae;
	float swirl=abs(keel+.29*sin(s*.417-2.13*y)+.41*ripple);
	heat+=(.124+.056*cuts)*(1.-smoothstep(.037,.161,swirl))*(1.-smoothstep(.0,2.23,u));
	heat-=smoothstep(.17,.86,y)*(.199*split+.07);
	heat=max(heat,.34*body+.176*noise);
	heat=max(heat,.96*sides+.106*noise-.062*u);
	heat=min(heat,.129+1.37*shape+(.074+.024*rank)*ripple);
	// A damaged cone opens a hot fault, without a halo around the tip.
	float shear=abs(axis+.218*y+.13*noise-.02);
	float wound=(1.-smoothstep(.04,.134,shear))*smoothstep(-.88,-.42,y)*(1.-smoothstep(.55,1.98,y));
	heat+=temper.z*(.28*wound+.024)+(.086+.35*wound)*hit;
	vec3 col=glaze(ink,heat);
	// Narrow, broken streaks along the inside of the folded tongues.
	float strands=1.-smoothstep(.019,.087+aa,abs(sides-.117-.053*cuts));
	float roll=smoothstep(.03,.334,.173+flicker-.119*cos(y*4.-s));
	col+=ink.bright*strands*roll*.71*smoothstep(-.38,.57,y)*(1.-smoothstep(1.52,2.34,y));
	float fringe=smoothstep(-.44,.065,shape)*(.53+.47*fade);
	float smoke=(1.-smoothstep(-.03,.3,shape))*soot;
	float smoke_alpha=smoke*(.32+.22*noise)*fade;

	// Small, bright ash slivers fly away from the two shoulders on
	// different arcs. They do not enlarge the hurt box.
	float sparks=.0;
	if(!low) {
		for (int i=0;i<10;i++) {
			float j=float(i);
			float k=fract(.618*j+t*(1.57+.77*fract(.277*j)));
			float side=mod(j,2.)*2.-1.;
			float speed=.61+.48*fract(j*.851);
			float height=-.52+4.87*speed*k;
			float offset=.61+.43*fract(.37*j)+(.54+.77*fract(.67*j))*sin(2.1*k);
			vec2 pt=vec2(side*xy.x-offset-.13*sin(4.7*k+j*3.741),y-height);
			pt.x-=(.391-.67*k)*pt.y;
			pt.y*=.219+.22*fract(j*.383);
			float width=(.016+.041*fract(j*.77))*sin(PI*k);
			sparks+=(1.-smoothstep(width-aa,width+aa,length(pt)))*sin(PI*k);
		}
	}

	// Light spills along the moving brush. Keep some contrast on snow,
	// and attenuate the fast edge flashes for the reduced-effects mode.
	float ember=exp2(-1.36*x*x-1.26*min(y,.0)*min(y,.0)-.68*u);
	float haze=exp2(-.963*x*x-.765*(y-.198)*(y-.198));
	float lift=(low?.49:1.)*(.83+.12*rush+.18*hit);
	float glow=lift*(.39*haze+.209*ember+.21*fringe*fade);
	float alpha=fire*(1.-.113*fuel.w)+smoke_alpha;
	vec3 light=col*fire+ink.coal*smoke_alpha+.98*ink.bright*sparks;
	light+=mix(ink.edge,ink.fire,.31)*glow*(1.-.83*solid);
	alpha=min(1.,alpha+sparks*.85+glow*.143);
	if(burnout>.0){
		// Instant cut through the hot centre, then the outer filaments
		// lift, separate and cool. No second glowing projectile remains.
		float gap=.73+burnout*2.85;
		float cut=smoothstep(gap-.27,gap+.19,abs(x)+y*.65+.72*noise);
		alpha*=.62*cut*(1.-smoothstep(.0,.83,burnout));
		light*=.68*cut*(1.-smoothstep(.0,.83,burnout));
	}
	float gate=(1.-smoothstep(2.31,2.797,abs(xy.x)))*(1.-smoothstep(5.16,5.86,xy.y));
	ALBEDO=light/max(alpha,.012);
	ALPHA=alpha*gate;
}
