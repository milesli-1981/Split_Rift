shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,fog_disabled;
#include "res://rift/presentation/mourning.gdshaderinc"
instance uniform float bank=1.0;

// Two uneven flames. The warm, pear-shaped heart stays near the paper,
// the cooler tips are swept up and back, shedding smaller tongues of fire.
void fragment(){
	float t=candle.x*1.21+1.34*bank;
	float swell=clamp(.84*candle.y+.69*candle.w,.0,1.);
	vec2 p=vec2((UV.x-.5)*bank,1.-UV.y);
	float height=.57+.07*sin(4.17*t)+.034*bank+.237*swell;
	float h=(p.y-.105-.046*sin(3.74*t))/height;
	float flow=guest.x*bank;
	float stem=p.x+.062-.078*flow-.026*sin(4.19*t);
	float curl=sin(6.28*h-2.729*t)*.116+sin(4.28*h+3.28*t)*.052;
	stem-=h*(.13*flow+curl)+.055*sin(4.89*h);
	vec2 air=vec2(6.21*stem,3.37*h-2.47*t);
	float n=stains(air)*.56+stains(air*2.26)*.31+stains(air*4.7)*.13-.5;
	float v=h+.24*n;
	float stem1=stem+(.053+.274*h)*n;
	float width=.108+.048*swell;
	float tail=(1.-smoothstep(.18,1.02,v))*smoothstep(-.031,.147,v);
	float skirt=smoothstep(.0,.171,v)*(1.-smoothstep(.22,.648,v));
	float body=exp2(-pow(abs(stem1)/(.014+width*tail),2.))*tail;
	float root=exp2(-pow(abs(stem+.049*n)/(.008+.071*skirt),2.))*skirt;
	float fork=stem1-.13+.078*sin(7.71*v-2.98*t);
	float tongue=exp2(-pow(abs(fork)/(.009+.044*tail),2.))*tail;
	float glow=exp2(-pow(abs(stem1)*4.41,2.)-pow(abs(h-.29)*2.96,2.));
	float edge=smoothstep(.0,.131,min(min(UV.x,1.-UV.x),min(p.y,1.-p.y)));
	float heat=(.329+.747*swell)*(.833+.14*sin(5.63*t)+.086*sin(10.27*t)+.202*bank*flow);
	vec3 teal=vec3(.062,.542,.407)*(.383*glow+body+.42*tongue);
	vec3 ivory=vec3(.743,.911,.578)*root*(.88+.3*n);
	ALBEDO=(teal+ivory)*heat;
	ALPHA=edge*lantern_light.y*lantern_light.z;
}
