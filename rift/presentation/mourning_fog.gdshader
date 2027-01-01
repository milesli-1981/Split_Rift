shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
#include "res://rift/presentation/mourning.gdshaderinc"
instance uniform float departure=-1.0;

void fragment(){
	float t=candle.x;
	float press=candle.y;
	float flare=candle.w*lantern_light.z;
	float old=guest.x;
	float low=lantern_light.z;
	vec2 p=(UV-.5)*vec2(3.58,-3.07)-vec2(.0,.071);
	float border=1.-smoothstep(.36,.499,max(abs(UV.x-.5),abs(UV.y-.5)));
	vec2 q=p-vec2(.27*old,.039);
	vec2 air=p*vec2(2.4,2.853)+vec2(-old*.47,-t*.564);
	vec2 w=vec2(stains(air+.42*sin(air.yx)),stains(air*1.42+vec2(-.5*t,.0)))-.5;
	air+=w*.85;
	float fog=stains(air)*.525+stains(air*2.18)*.336+stains(air*4.52)*.139;
	float r=length(q*vec2(.753,1.07)-w*.322);
	float pool=1.-smoothstep(.635,1.48+.11*press,r+.48*(fog-.56));
	float bed=1.-smoothstep(.421,1.89,r-.1*press);
	float shaft=exp2(-pow(abs(p.x-.115*old),2.)*4.81-abs(p.y)*1.81);
	vec3 mist=mix(vec3(.004,.002,.011),vec3(.007,.037,.056),fog*.78);
	float salt=1.-smoothstep(.036,.264,abs(fog-.595));
	mist+=vec3(.011,.037,.049)*salt*bed;
	// The shadow across the smoke is never a projectile or another lamp.
	float leave=max(.0,departure);
	vec2 veil=p-vec2(1.117*old,.076+.086*cos(2.76*t)+leave*leave*.94);
	veil.x+=w.x*(.145+leave*.339)+.051*sin(7.3*veil.y+3.16*t);
	veil=turn(-.17*old)*veil;
	vec2 sample_at=veil*vec2(.658,-.579)/(.87+.11*press)+.5;
	if(departure>=.0){
		sample_at=(sample_at-.5)/(1.-.39*exp2(-leave*9.)+.19*leave)+.5;
		sample_at.x+=.031*sin(sample_at.y*16.+t*4.1)*(.27+leave);
	}
	vec4 ghost=widow(sample_at);
	ghost.a*=1.-smoothstep(.709,.99,sample_at.y+.21*(fog-.52));
	float breath=exp2(-dot(veil,veil)*2.6);
	float show=smoothstep(.061,.71,abs(old))*(1.-.4*press);
	// When broken, only the guest remains. Let smoke eat the image
	// from below, with no opaque disc where a target used to be.
	if(departure>=.0){
		float gauze=stains(air*vec2(4.1,2.18))*.67+stains(air*vec2(7.3,5.71))*.33;
		float disintegrate=veil.y*.53+1.6*fog+.66*gauze+.811-leave*3.54;
		float edge=smoothstep(.0,.61,disintegrate);
		vec3 veil_ink=vec3(.004,.002,.011)+ghost.r*vec3(.178,.003,.009)+ghost.g*vec3(.368,.081,.014);
		veil_ink*=.22+.74*gauze+.27*fog;
		vec3 smoke=mist+vec3(.084,.58,.501)*breath*(.54+.53*salt);
		mist=mix(smoke,veil_ink,ghost.a*edge*(.58+.41*smoothstep(.22,.66,fog)));
		mist+=vec3(.299,.009,.002)*(1.-edge)*ghost.a*smoothstep(-.16,.216,disintegrate);
		float residual=(.51*pool+.6*breath+ghost.a*.6*edge);
		ALBEDO=mist;
		ALPHA=border*lantern_light.y*min(.95,residual);
	}else{
		// In the reduced preset keep the ink. Only the backlight, flame
		// and drifting particles need to be quieter on a small screen.
		mist+=vec3(.084,.367,.329)*breath*show*(.493+salt)*(.66+.34*low);
		float shade=ghost.a*show*smoothstep(.106,.477,fog);
		mist=mix(mist,vec3(.002,.001,.006)+ghost.r*vec3(.133,.003,.01),shade*.987);
		// Cold backwash peels off the edges of the shade as it spits the petals.
		float ashes=smoothstep(.45,.813,fog)*bed;
		float sweep=exp2(-pow(abs(r-.534-(1.-flare)*.48)*4.63,2.));
		float smoulder=shaft*(.47+.253*sin(5.06*t)+.64*flare);
		mist+=vec3(.027,.361,.305)*ashes*(.207+.59*press+1.24*sweep*flare);
		mist+=vec3(.43,.011,.004)*smoulder*(1.-.93*press);
		float a=(.189*bed+.85*pool+.32*show*breath+.27*ashes)*(.62+.38*low);
		ALBEDO=mist;
		ALPHA=border*lantern_light.y*min(.963,a);
	}
}
