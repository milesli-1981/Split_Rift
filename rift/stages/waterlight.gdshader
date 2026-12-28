shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

#include "res://rift/stages/lens.gdshaderinc"
#include "res://rift/stages/valley.gdshaderinc"
#include "res://rift/stages/canal.gdshaderinc"

uniform vec4 lens;
uniform vec4 night;
uniform vec4 travel;
uniform sampler2D banks : filter_linear, repeat_enable;
varying vec2 shot;
varying vec2 offset;
varying vec2 ground;
varying vec2 slope;
varying flat float kind;

void vertex(){
	// A virtual eye below the canal. All reflected light comes from
	// probes in the same object space as the house, boat or arch.
	vec4 p=INSTANCE_CUSTOM;
	kind=round(p.z);
	float sine=(p.z-kind)/.45;
	float cosine=sqrt(max(0.,1.-sine*sine));
	float dir=kind==4.?1.:sign(p.x);
	offset=VERTEX.xy*vec2(4.61,5.84)+vec2(.156,.88);
	if(kind==4.)offset=VERTEX.xy*vec2(4.33,3.43)+vec2(0.,.53);
	mat2 yaw=mat2(vec2(cosine,-sine),vec2(sine,cosine));
	vec2 site=yaw*offset;
	float x=p.x+site.x*dir*100.*p.w;
	float row=p.y+site.y*70.710678*p.w;
	vec3 ray=sight(vec3(x,row,.0),lens);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*lane_point(ray,night.y,-7.44);
	shot=ray.xz;
	ground=vec2(x,row);
	vec2 observer=lens.xy/max(.001,141.421356*lens.z*lens.w);
	slope=transpose(yaw)*vec2(dir*x*.01,row*.01414213562-observer.y)/observer.x;
}

void fragment(){
	if(abs(shot.x/shot.y)>400.)discard;
	vec2 world=ground-vec2(bank_center(ground.y,vec4(travel.x,0.,0.,travel.y),vec4(0.,0.,travel.zw)),travel.x);
	vec3 edge=shores(banks,world.y);
	float r=min(world.x-edge.x,edge.y-world.x);
	float wet=smoothstep(.0,6.,r);
	vec2 borders=min(UV,vec2(1.)-UV);
	float fade=smoothstep(.0,.092,min(borders.x,borders.y));
	float t=night.x;
	vec4 plan=water_plan(offset,kind);
	float contact=clamp(.67*plan.r+.38*plan.g+.16*plan.b,0.,.92);
	float cover=plan.b;
	float lamp=.0;
	float strip=.0;
	float light=.0;
	float wake=.0;
	if(wet>.001){
		// Reflect along the actual pitch and yaw. Ripple jitter is in
		// water coordinates. It stays continuous under passing buildings.
		float a=brush(world*vec2(.076,.377)+vec2(.58*t,-.76*t));
		float b=brush(world*vec2(.108,.849)+vec2(-.673*t,1.193*t)+.84*a);
		float wave=.49*a+.51*b;
		strip=smoothstep(.38,.79,wave);
		vec2 ripple=vec2(a-.5,b-.5);
		vec2 look=slope+ripple*vec2(.226,.34);
		vec2 base=offset+ripple*vec2(.076,.053);
		// Sample the reflected radiance, not the colour of the ground.
		// The arch is genuinely open. Blind walls stay dark.
		for(int k=0;k<13;k++){
			float h=.067+float(k)*.142;
			vec2 pos=base+h*look;
			vec4 sample_light=bank_light(vec3(pos.x,h,pos.y),kind);
			float floor_mask=1.-smoothstep(1.99,2.17,abs(pos.y));
			lamp+=sample_light.a*floor_mask*(1.-.24*h);
			light=max(light,sample_light.b*floor_mask*(1.-.24*h));
			cover=max(cover,(1.-sample_light.r)*floor_mask);
		}
		wake=(1.-plan.a)*plan.r*strip;
	}
	float power=(.47*min(lamp,1.69)+.38*light*light)*wet*(.027+1.38*strip*strip);
	float a=clamp(contact+cover*(.15+.41*wet)+power+wet*light*.18,.0,.906)*fade;
	if(a<.003)discard;
	vec3 glow=mix(vec3(.54,.102,.046),vec3(1.12,.484,.193),strip);
	// A small wash of light on wet paving and silver at the waterline.
	vec3 c=vec3(.006,.011,.031)*(.84+.32*wet);
	c+=glow*power/max(.16,a);
	c+=vec3(.077,.149,.213)*wake;
	if(wet<1.){
		float spill=bank_light(vec3(offset.x,.106,offset.y),kind).b;
		c+=vec3(.342,.092,.041)*spill*(1.-wet);
	}
	ALBEDO=c*night.w;
	ALPHA=a;
}
