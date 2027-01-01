shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D cutout : source_color, filter_linear_mipmap, repeat_disable;
// The two batches have separate, immutable launch offsets. No rider bones.
instance uniform vec4 pins=vec4(0.);
uniform float bundle_scale=1.;
instance uniform vec2 limits=vec2(-1.6,1.6);
instance uniform float restrained=0.;
instance uniform vec2 room=vec2(1.77,-1.4);
// Offset from the current pilot, seconds since the toss, 1 pickup / 2..4 bells.
instance uniform vec4 gust=vec4(0.);
instance uniform vec4 previous=vec4(0.);
instance uniform vec2 breeze=vec2(0.);
varying float shade;
varying float strength;

vec2 turn(vec2 q,float theta){
	float s=sin(theta),c=cos(theta);
	return vec2(c*q.x-s*q.y,s*q.x+c*q.y);
}

void vertex(){
	float i=float(INSTANCE_ID);
	vec2 palm=mod(i,2.)<.5?pins.xy:pins.zw;
	vec4 batch=mod(i,2.)<.5?gust:previous;
	float wind_phase=mod(i,2.)<.5?breeze.x:breeze.y;
	float id=floor(i*.5);
	float group=batch.w;
	float t=batch.z;
	float seed=fract(.618034*id+.241*group+.053);
	float grain=fract(.3731*id+.173*group+.195);
	float salt=fract(.819*id+.577*group+.316);
	float phi=6.283185*grain;
	float light_wind=1.-.35*restrained;
	float tumbling=fract(id*id*.1733+group*.3772+.25);
	float size=.073+.073*seed;
	float alpha=1.;
	float spread=1.;
	float roll=0.;
	float flip=0.;
	float tilt=0.;
	float motif=step(.72,salt);
	vec3 at=vec3(0.);
	// A bundle lifts nearly intact. Individual leaves then peel off the
	// sides, catch air, and descend at different terminal speeds.
	float pickup=1.-step(1.5,group);
	float count=mix(18.+group,14.,pickup);
	if(group<.5 || id>=count)alpha=0.;
	vec2 origin=batch.xy;
	float sign_x=palm.x<0.?-1.:1.;
	float height=min(1.125+.050*group-.195*pickup,room.x-origin.y-.18);
	float lag=.006*mod(id,3.)+.006*grain;
	float age=max(0.,t-lag);
	float open=mix(bundle_scale,1.,smoothstep(.0,.168,age));
	float apex=.291-.051*pickup;
	float u=clamp(age/apex,0.,1.);
	float rise=u*(1.3+u*(.4-.7*u));
	float air=max(.0,age-apex+.116-.159*salt);
	float fan=1.-exp(-4.5*air);
	spread=smoothstep(.0,.185,air);
	float loose=sin(air*(5.1+grain*3.5)+phi);
	float waver=sin(air*(7.6+salt*3.7)+seed*6.283185);
	float crosswind=sin(group*2.03+.47+wind_phase);
	vec2 root=origin+palm;
	root.y=mix(root.y,origin.y+height,rise);
	root.x+=sign_x*rise*(-.147+.078*crosswind);
	// Most of the handful travels together in a crosswind. A few
	// lighter sheets pick up the opposite eddy and trail behind.
	float range=(seed-.5)*2.39+.16*cos(phi+wind_phase);
	float flutter=light_wind*(.167*loose+.064*waver);
	float slide=(.081+.26*air)*crosswind;
	float dx=sign_x*((range+slide+flutter)*fan-.413*fan);
	float descent=max(.0,air-.032);
	float drop=(1.13+1.24*grain)*descent*descent/(descent+.39);
	float loft=(.98*(tumbling-.42)+.187*waver*light_wind+.086*loose)*fan;
	vec2 here=root+vec2(dx,loft-drop);
	here+=vec2((grain-.5)*.088,(seed-.5)*.133)*(1.-spread)*open*open;
	// If the stack is already near the top, let it open sideways.
	here.x+=sign_x*max(0.,1.21-height)*fan*(seed-.5);
	if(here.y>room.x-.17)here.y=room.x-.17*exp((room.x-.17-here.y)/.17);
	alpha*=smoothstep(room.y-.04,room.y+.22,here.y);
	float gap=min(here.x-limits.x,limits.y-here.x);
	alpha*=smoothstep(-.41,.11,gap);
	if(here.x<limits.x+.24)here.x=limits.x+.24*exp((here.x-limits.x-.24)/.24);
	if(here.x>limits.y-.24)here.x=limits.y-.24*exp((limits.y-.24-here.x)/.24);
	// Keep the central hurt marker and the eyes clear.
	float clear=length(vec2(here.x,(here.y-.18)*.72));
	alpha*=mix(1.,smoothstep(.185,.406,clear),spread);
	at=vec3(here,1.96+(.71*salt-.37+.12*loose)*fan);
	float end=1.32+.52*seed-.12*pickup;
	alpha*=(1.-smoothstep(end-.32,end,t));
	alpha*=mix(.48,.605+.268*tumbling,spread);
	// Most sheets are out-of-round pierced discs. Only a few retain a
	// human silhouette, with broad sleeves and no face or ornament.
	if(id==3. || id==8. || id==14.)motif=2.+step(.50,grain);
	// Smaller, cooler flecks sit farther downwind.
	if(id>=16. || (pickup>.5 && id>=11.)){
		size*=.77;
		at.z-=.56*spread;
		alpha*=.83;
	}
	if(motif>1.5)size=.154+.025*salt;
	size*=(.94+.085*spread)*open;
	roll=mix(.24*sign_x-.45*age,3.45*(grain-.5)+(seed-.5)*4.8*air+.32*loose,spread);
	if(motif>1.5)roll=mix(roll,.9*loose+.59*waver,.80*spread);
	float pitch=1.19+.14*grain+.061*rise;
	float wobble=sin(air*5.53+wind_phase+2.7*phi);
	float falling=1.43+2.76*(seed-.5)+wobble*.62;
	falling+=(grain>.49?1.:-1.)*(2.63+2.9*salt)*light_wind*air;
	flip=mix(pitch,falling,spread);
	tilt=mix(.16*sign_x,(.73+.53*grain)*sin(4.9*air+phi)+.26*waver,spread);
	if(motif>1.5){
		flip=mix(flip,.87*sin(4.2*air+phi),spread*.87);
		tilt*=.73;
		alpha*=1.09;
	}
	// A thin, two-sided sheet. Bend the subdivided paper across the old
	// fold and tumble it in 3D. Edge views lose area instead of flashing.
	vec3 q=VERTEX;
	float curl=(.39+.242*sin(t*8.+phi))*spread;
	q.z=curl*(abs(q.x)-.20)+.15*q.y*q.y+.10*q.x*q.y;
	q.yz=turn(q.yz,flip);
	q.xz=turn(q.xz,tilt);
	q.xy=turn(q.xy,roll);
	VERTEX=at+size*q;
	float incidence=cos(flip)*cos(tilt);
	float crease=clamp((UV.x-.5)*5.,-1.,1.)*curl*sin(tilt+.36);
	shade=.563+.301*abs(incidence)+.089*incidence+.63*crease+.077*salt;
	strength=alpha*(1.-.052*restrained);
	UV.x=(UV.x+motif)*.25;
}
void fragment(){
	vec4 paper=texture(cutout,UV);
	// Thin stock picks up the blue of the river on its shaded side.
	float fold=1.-smoothstep(.009,.067,abs(fract(UV.x*4.)-.5));
	ALBEDO=paper.rgb*mix(vec3(.63,.80,.99),vec3(1.),clamp(shade,0.,1.))*max(.26,shade-.097*fold);
	ALPHA=paper.a*strength;
}
