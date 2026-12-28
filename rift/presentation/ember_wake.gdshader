shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, depth_test_disabled, fog_disabled;
#include "res://rift/presentation/flame_ink.gdshaderinc"

// Four pairs of positions sampled backwards along the actual path, in
// the view plane. A single shared ribbon follows the hand-off at the seam.
instance uniform float burnout=0.;
instance uniform vec4 trail0;
instance uniform vec4 trail1;
instance uniform vec4 trail2;
instance uniform vec4 trail3;
instance uniform vec3 inheritance;
instance uniform vec4 plume; // radius, clock, tint family, rally count
instance uniform vec2 breath; // airspeed, ignition

varying float back;
varying float across;

vec2 sample_path(int i){
	if(i<=0)return vec2(0.);
	if(i==1)return trail0.xy;
	if(i==2)return trail0.zw;
	if(i==3)return trail1.xy;
	if(i==4)return trail1.zw;
	if(i==5)return trail2.xy;
	if(i==6)return trail2.zw;
	if(i==7)return trail3.xy;
	return trail3.zw;
}
void vertex() {
	float at=UV.y*8.;
	int i=min(7,int(at));
	float k=at-float(i);
	vec2 a=sample_path(i-1);
	vec2 b=sample_path(i);
	vec2 c=sample_path(i+1);
	vec2 d=sample_path(i+2);
	// Cubic interpolation gives the plume the same bank as the ball.
	vec2 q=mix(b,c,k)+.5*k*(1.-k)*((1.-k)*(2.*b-a-c)+k*(2.*c-b-d));
	vec2 flow=mix(c-a,d-b,k);
	vec2 n=vec2(-flow.y,flow.x)/max(.0001,length(flow));
	// Narrow the sheet at a tight bend, where both edges could otherwise
	// double back and stack up bright triangles.
	float curve=clamp(length(flow)/max(.01,length(c-a)+length(d-b)),.27,1.);
	float width=1.96+.32*breath.x+.097*plume.w;
	float size=plume.x*width;
	across=(1.-2.*UV.x)*width;
	back=length(q)/max(.001,plume.x);
	VERTEX=vec3(q+n*(2.*UV.x-1.)*size*curve,-.01);
}
void fragment(){
	float t=plume.y+.148*burnout;
	float age=UV.y;
	float speed=breath.x;
	float intensity=plume.w/3.;
	float side=across/(1.+.32*burnout);
	Kiln ink=flame_ink(plume.z,plume.w);
	if(plume.z>3.5){
		// The fourth break already belongs to the striking character.
		ink=Kiln(.065*inheritance,.49*inheritance,.83*inheritance,
			1.27*inheritance+vec3(.071),1.31*inheritance+vec3(.392));
	}
	// Heat climbs the ribbon faster than its smoke. Distance from the head
	// is measured in collision radii, never a fixed number of pixels.
	float s=t*(6.4+intensity*.67);
	float u=age*8.;
	float w=sin(1.49*u-s)+.47*sin(2.45*u-s*1.55+1.31);
	float x=side-(.091+.193*age)*w;
	vec2 field=vec2(1.51*x+.26*sin(s*.46),.846*u-s*.78);
	float billow=eddy(field);
	float curl=eddy(field*vec2(2.12,1.91)+vec2(1.88*billow,-s*.251));
	float ash=eddy(vec2(x*8.61-1.22*curl,u*3.24-s*2.03));
	float drift=.54*billow+.27*curl+.116*ash;
	float warp=x-drift;
	float aa=clamp(.62*fwidth(side),.012,.084);
	float ragged=.412*billow+.27*curl+.132*ash;
	float thermal=.76-.803*age-.056*age*age;
	// Alternating gaps tear the plume into wisps. The middle of the
	// ribbon also burns away, leaving isolated fragments in its last third.
	float cleft=.5+.5*cos(7.51*warp+1.483*u-.86*s+2.4*billow);
	float band=thermal-abs(warp)*.905+ragged;
	band-=cleft*(.142+.282*age);
	band-=.345*age*smoothstep(.36,.78,age);
	float spine=.344-.438*age-abs(warp+.16*sin(1.37*u-.93*s))+.76*ragged;
	float sparkside=abs(x-.29*drift)-(.76+.107*intensity+.12*w-.48*age);
	float rake=.139-abs(sparkside)-.238*age+.71*ragged;
	float f=max(max(band,spine-.093),rake)-.358*burnout;
	float cover=smoothstep(-.012-aa*.98,.067+aa,f)*(1.-smoothstep(.48,.96,age));
	float heat=min(.47*band+.149*ragged-.138*age, .054+f);
	heat=max(heat,spine*.96-.15*age);
	vec3 colour=glaze(ink,heat);
	float charred=smoothstep(.34,.78,age);
	colour=mix(colour,ink.edge*.54,charred*.56);
	float soot=1.-smoothstep(.08,1.54,abs(x+.39*drift)-.89*ragged+age*.17);
	float smoke=soot*(.43+.7*billow+.19*curl)*(.53+.47*charred);
	float veil=smoothstep(-.09,.06,ragged+.079-.124*age);
	smoke*=.63+.34*veil;

	// Live cinders shear away from the stream, then lag and cool in the air.
	float glints=.0;
	for(int i=0;i<11;i++){
		float j=float(i);
		float life=fract(.618*j+t*(1.04+.513*fract(.712*j)));
		float dir=mod(j,2.)*2.-1.;
		float fall=.95+life*(5.89+1.24*fract(j*.843));
		float offset=.28+.81*fract(j*.457)+.52*sin(life*2.52+j);
		vec2 a=vec2(side*dir-offset-.10*sin(j*1.68+life*6.),u-fall);
		a.x-=a.y*.103*cos(life*2.52+j);
		a.y*=.201+.211*fract(.77*j);
		float tip=(.024+.044*fract(.23*j))*sin(PI*life);
		glints+=(1.-smoothstep(tip-aa,tip+aa,length(a)))*sin(life*PI);
	}
	float alpha=cover+(1.-cover)*smoke;
	float plume_light=smoothstep(-.274,.0,f)*.114*(1.-age);
	vec3 ash_tint=mix(ink.coal*.38,vec3(.037,.032,.045),charred);
	vec3 light=colour*cover+ash_tint*smoke*(1.-cover);
	light+=glints*ink.bright*.87+ink.edge*plume_light;
	alpha=clamp(alpha+.835*glints+plume_light*.21,.0,1.);
	float edge_fade=1.-smoothstep(.811,.997,abs(2.*UV.x-1.));
	float taper=1.-smoothstep(.48,.998,age);
	float begin=smoothstep(.27+3.18*burnout,1.8+3.89*burnout,back)*(1.-smoothstep(.05,1.,burnout));
	ALBEDO=light/max(.015,alpha);
	ALPHA=alpha*edge_fade*begin*breath.y*taper*(.87+.107*speed);
}
