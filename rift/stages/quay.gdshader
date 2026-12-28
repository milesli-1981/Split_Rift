shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_opaque;
#include "res://rift/stages/lens.gdshaderinc"
#include "res://rift/stages/valley.gdshaderinc"

uniform vec4 lens;
uniform vec4 night;
uniform vec4 travel;
uniform sampler2D banks : filter_linear, repeat_enable;
uniform sampler2D cuts : filter_linear, repeat_enable;
varying vec2 shot;
varying vec3 wall;
varying float reach;

void vertex(){
	float row=VERTEX.z;
	float d=travel.x-row;
	float dir=UV.x;
	vec3 shore=shores(banks,-d);
	float axis=bank_center(row,vec4(travel.x,0.,0.,travel.y),vec4(0.,0.,travel.zw));
	vec2 pair=textureLod(cuts,vec2(.5,d/(2.*float(textureSize(cuts,0).y))),.0).rg;
	reach=shore.z*(dir<0.?pair.x:pair.y);
	float rise=(11.+3.*sin(.00975331*d+dir*2.1)+2.2*cos(.01694*d+dir))*reach;
	float x=axis+(dir<0.?shore.x:shore.y)+dir*VERTEX.x;
	float h=VERTEX.y*rise;
	vec3 ray=sight(vec3(x,row,h),lens);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*lane_point(ray,night.y,street_depth(h));
	shot=ray.xz;
	wall=vec3(VERTEX.x,h,d);
}
float grain(vec2 p){
	vec3 t=fract(p.xyx*.1031);
	t+=dot(t,t.yzx+33.33);
	return fract((t.x+t.y)*t.z);
}
void fragment(){
	if(abs(shot.x/shot.y)>400.||reach<.036)discard;
	float cap=step(5.986,UV.y)*(1.-step(7.01,UV.y));
	float moulding=smoothstep(2.87,3.1,UV.y)*(1.-smoothstep(7.84,8.14,UV.y));
	vec2 uv=vec2(wall.z/20.4,mix(wall.y*.218,(wall.x+1.9)/12.1,cap));
	uv.x+=floor(uv.y)*.5;
	float g=grain(floor(uv));
	float hair=grain(floor(uv*vec2(42.,12.)));
	float seam=abs(fract(uv.x)-.5);
	float line=smoothstep(.419,.49,seam);
	float edge=1.-smoothstep(.0,.07,abs(fract(uv.y)-.5)-.4);
	float scar=grain(floor(uv*vec2(8.,4.)));
	vec3 c=vec3(.037,.048,.083)*(.59+.48*g+.26*scar+.26*hair);
	c*=.516+.42*edge+.49*moulding+.41*cap;
	c*=1.-line*.57;
	c*=.51+.49*smoothstep(.2,5.,wall.y);
	c+=vec3(.035,.051,.078)*(1.-smoothstep(.047,.24,abs(UV.y-5.61)))*(.4+.5*scar);
	float haze=.036+.102*night.z+.228*smoothstep(.06,.51,shot.y-1.);
	ALBEDO=mix(c,vec3(.072,.113,.232),haze)*night.w;
}
