shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D landscape : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D caldera : source_color, repeat_disable, filter_linear_mipmap;
uniform vec2 basalt_size=vec2(.00074404762,.875);
uniform vec4 links[4];
#include "res://rift/stages/ridge_light.gdshaderinc"
// One shape per survey entry and a separate position for each pilot.
const int RIDGES=12;
uniform vec4 ridge_shapes[RIDGES];
uniform vec4 ridge_feet[RIDGES*2];
float basalt_contact(vec3 ground,int lane){
	float occlusion=0.;
	for(int i=0;i<RIDGES;i++){
		vec4 site=ridge_feet[lane*RIDGES+i];
		if(site.w<=.0||abs(ground.y-site.y)>174.*site.w)continue;
		vec4 shape=ridge_shapes[i];
		vec3 p=(ground-site.xyz).xzy*vec3(.01,.01414213562,.01414213562)/site.w;
		p.x*=shape.z;
		p.xz=mat2(vec2(shape.x,shape.y),vec2(-shape.y,shape.x))*p.xz;
		float r2=dot(p.xz,p.xz);
		if(r2>5.76)continue;
		vec4 data=ridge_light(p+vec3(.0,.062,.0),shape.w);
		float openness=.69*data.r+.31*ridge_day(data,shape);
		occlusion=max(occlusion,(1.-openness)*(1.-smoothstep(2.24,5.76,r2)));
	}
	return occlusion;
}
uniform float clock=0.0;
uniform int scene_id=0;
uniform float menu=0.;
uniform float dim=0.;
// Two perspective terrain strips rendered below the fixed combat camera.
// The XY data in pilots and all telegraphs stay in screen coordinates.
uniform vec4 view_a=vec4(0.,0.,1.,0.);
uniform vec4 view_b=vec4(0.,0.,1.,0.);
uniform vec4 bend_a=vec4(0.);
uniform vec4 bend_b=vec4(0.);
uniform vec4 foot_a=vec4(0.);
uniform vec4 foot_b=vec4(0.);
uniform vec2 start_at=vec2(0.);
uniform vec2 surface_pressure=vec2(0.);
// Six low-flying fireballs per lane. The source is reflected through
// the water plane in Battle. Use the moving surface to break up the glints.
uniform ivec2 river_count=ivec2(0);
uniform vec4 river_flames[12];
const vec3 EMBER_HUE[5]=vec3[5](vec3(1.,.168,.009),vec3(.69,.082,1.),
	vec3(.049,.91,.345),vec3(1.,.531,.041),vec3(.059,.84,1.));
uniform vec4 pilots=vec4(.5,.789,.5,.789);
uniform vec2 chill=vec2(0.);
uniform vec2 anvil=vec2(0.);
uniform vec3 storm_a=vec3(0.);
uniform vec3 storm_b=vec3(0.);
uniform vec2 pulse=vec2(0.);
uniform vec3 shade:source_color;
uniform vec3 sky:source_color;

float hash(vec2 p){
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float fb(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
float mist(vec2 p){return fb(p)*.51+fb(p*2.04+1.7)*.27+fb(p*4.23+3.)*.15+fb(p*8.59)*.07;}

// Sample one continuous strip per lane. The two ends meet behind moving banks of
// cloud. Screen-space derivatives stay small across that wrap and the divider.
vec3 scene(vec2 q,vec2 dx,vec2 dy,bool gap){
	vec3 c;
	if(gap)c=textureGrad(caldera,q,dx,dy).rgb;
	else c=textureGrad(landscape,q,dx,dy).rgb;
	if(scene_id==1){
		float lantern=smoothstep(.07,.46,c.r-.65*c.b);
		float fire=.11*sin(clock*3.84+q.x*65.)+.07*sin(clock*7.27+q.y*87.);
		c+=c*lantern*(.45+fire);
	}else if(scene_id==3){
		// The original plates include buildings seen at a single pitch.
		// Reuse bare rock and fissures from the same material instead.
		// Raised shrines and cliff silhouettes belong to the actual pass.
		float left=1.-smoothstep(gap?.208:.286,gap?.299:.373,q.x);
		float right=smoothstep(gap?.658:.626,gap?.773:.718,q.x);
		float scorch=.034*(fb(q*vec2(21.,36.))-.5);
		float v=q.y+scorch;
		float l=left*smoothstep(.116,.166,v)*(1.-smoothstep(.447,.504,v));
		float r=right*smoothstep(.299,.37,v)*(1.-smoothstep(.707,.771,v));
		if(l+r>.001){
			vec2 stone=vec2(q.x,q.y+(l>r?.394:-.293));
			if(gap && l>r)stone.y+=.071;
			if(gap && r>=l)stone.y=.684+.68*(q.y-.417);
			vec3 replacement=gap?textureGrad(caldera,stone,dx,dy).rgb:textureGrad(landscape,stone,dx,dy).rgb;
			c=mix(c,replacement,clamp(l+r,0.,1.));
		}
		// Glints propagate through molten cracks only. Stone joints and roof
		// ridges remain stationary in the ground plane, even on a hot pass.
		float hot=smoothstep(.162,.71,c.r-c.b*1.35);
		float glow=.31+.24*sin(q.y*36.-clock*2.21+q.x*29.)+.118*sin(q.x*55.+clock*3.14+q.y*75.);
		c+=hot*max(.0,glow)*vec3(c.r,c.g+.088,c.b+.012);
		c*=vec3(.996,.958,1.042);
	}
	return c;
}
// Sample these shadows in metres on the terrain, before perspective.
float link_shadow(vec4 span,vec2 point,float elevation){
	if(span.w<.01)return 0.;
	float x=(point.x-span.x)/cos(span.z);
	float dz=point.y-span.y+.70710678*x*sin(span.z);
	float lift=max(0.,span.w+.0002192031*x*x-elevation);
	float y=dz-.26*lift;
	float cable=exp2(-.025*y*y)*.67;
	vec2 d=vec2((abs(x)-266.)*.0195,(dz-13.)*.0225);
	return min(1.,cable+exp2(-dot(d,d)*1.49));
}
#include "res://rift/stages/valley.gdshaderinc"
#include "res://rift/stages/lens.gdshaderinc"
uniform sampler2D banks : filter_linear, repeat_enable;

varying vec3 image_ray;
varying vec2 ground_xh;
varying flat float lane_id;

void vertex(){
	lane_id=UV2.x;
	image_ray=vec3(0.,0.,1.);
	ground_xh=vec2(0.);
	if(menu>.5){
		POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	}else{
		vec4 v=mix(view_a,view_b,lane_id);
		vec4 b=mix(bend_a,bend_b,lane_id);
		float row=VERTEX.z*70.710678;
		float height=VERTEX.y*70.710678;
		float pitch=sqrt(2.-b.y*b.y);
		image_ray=sight(vec3(VERTEX.x*100.,row,height),vec4(b.y,pitch,v.z,b.x));
		POSITION=PROJECTION_MATRIX*VIEW_MATRIX*lane_point(image_ray,lane_id,-8.);
		ground_xh=vec2(VERTEX.x*100.,height);
	}
}

void fragment(){
	vec2 field=(UV-.5)*vec2(1.009375,1.01431)+.5;
	float side=menu>.5?step(.5,field.x):lane_id;
	vec2 p=menu>.5?vec2(2.*field.x-side,field.y):(vec2(400.,510.)+image_ray.xy/image_ray.z)/vec2(800.,900.);
	if(menu<.5 && (p.x<0.||p.x>1.))discard;
	float t=clock;
	float day=float(scene_id==0);
	float garden=float(scene_id==2);
	float dusk=float(scene_id==1);
	float fire=float(scene_id==3);
	float flank=abs(2.*p.x-1.);
	vec4 view=mix(view_a,view_b,side);
	vec4 bend=mix(bend_a,bend_b,side);
	vec4 foot=mix(foot_a,foot_b,side);
	vec2 valley=vec2(UV.x-bank_center(UV.y,view,bend),UV.y-view.x);
	if(menu>.5)valley=p*vec2(800.,900.)-vec2(400.,510.);
	float stride=scene_id==3?basalt_size.x:.00096;
	vec2 q=vec2(.5+valley.x/896.,(valley.y+510.+mix(start_at.x,start_at.y,side))*stride);
	vec3 edge=vec3(-100.,160.,1.);
	bool far_sky=menu<.5&&(scene_id==0||scene_id==2);
	float wash_margin=.0;
	vec2 cloud_floor=vec2(.0);
	if(far_sky){
		// Look through the passes into a real stratum below the cliff feet.
		// Keep only cloud and forest-floor pigment. No roof, tree trunk or
		// perspective-painted spire may remain on this horizontal surface.
		vec4 lens=vec4(bend.y,sqrt(2.-bend.y*bend.y),view.z,bend.x);
		vec2 delta=image_ray.xy/image_ray.z;
		vec2 deep=below_plane(delta,mix(-337.,-225.,garden),lens);
		deep.y-=view.x;
		cloud_floor=below_plane(delta,mix(-95.,-58.,garden),lens);
		cloud_floor.y-=view.x;
		float density=mix(.00036,.000317,garden);
		q=vec2(.5,.568)+deep*vec2(1.,1.095)*density;
		float extent=mix(.222,.129,garden);
		wash_margin=smoothstep(extent*.66,extent,abs(q.x-.5));
	}
	bool canal=scene_id==1 && menu<.5;
	if(canal){
		edge=shores(banks,valley.y);
		// No perspective-painted silhouettes on the floor. In town
		// these coordinates only drive the small-scale atmospheric noise.
		q.x=.5+valley.x/1040.;
	}
	vec2 wind=vec2(.036*t+side*3.,-t*.011);
	float fog=mist(q*vec2(2.7,6.1)+wind);
	float veil=mist(vec2(q.x,q.y-.00046*view.x)*vec2(4.75,11.1)-vec2(.04,.031)*t);
	// Use the overlap at each end only. There is no constant double exposure.
	// The causeway alternates with an open rift. Choose by world distance,
	// so the ground does not swim, even when the two tiles share the screen.
	float span=scene_id==3?basalt_size.y:.816;
	bool gap=scene_id==3 && mod(floor(q.y/span),2.)>.5;
	float y=mod(q.y,span);
	float u=1.-abs(1.-abs(q.x));
	// Narrow margins beyond each bank are screened by raised mist.
	float margin=smoothstep(.427,.603,abs(q.x-.5));
	vec2 gx=dFdx(q),gy=dFdy(q);
	if(abs(gx.x)>.02 || abs(gx.y)>.02)gx=vec2(.001,.0);
	if(abs(gy.y)>.02 || abs(gy.x)>.02)gy=vec2(.0,.001);
	// Pressure alters the reflections beneath the flying sword. Match
	// the wet test used by the spray and taper to nothing near the banks.
	float pressure=mix(surface_pressure.x,surface_pressure.y,side);
	vec2 toe=p*vec2(800.,900.)-foot.xy;
	vec2 glint=vec2(.0);
	float gloss=.0;
	if(dusk*pressure>.006){
		vec2 radial=toe*vec2(1.,1.78);
		float radius=length(radial);
		float ripple=(sin(radius*.238-t*13.1)+.44*sin(radius*.413-t*7.36+1.4*veil));
		float froth=pressure*(1.-smoothstep(16.,95.,radius))*in_river(edge,valley.x);
		glint=radial/(radius+1.)*ripple*froth*vec2(.0034,.0061);
		gloss=pow(max(.0,ripple),2.)*froth*.048;
	}
	vec3 c=vec3(0.);
	if(!canal)c=scene(vec2(u,y)+glint,gx,gy,gap);
	c+=vec3(.49,.85,.97)*gloss;
	float cloud_seam=0.;
	if(!canal && y<1.-span){
		float line=(y-.092)*9.4+.84*(fog-.5)+.35*(veil-.5);
		if(scene_id==3){
			float crags=fb(vec2(u*9.6,.99))+.36*fb(vec2(41.*u,2.3));
			line=(y/(1.-span)-.5)*1.83+.53*(crags-.68);
		}
		c=mix(scene(vec2(u,y+span),gx,gy,scene_id==3 && !gap),c,smoothstep(-.39,.39,line));
		cloud_seam=exp(-line*line*9.);
	}
	if(far_sky){
		// Ground mist has its own depth, directly below the near needles.
		// The distant colour recedes into that mist before any painted
		// silhouettes could re-enter even at the widest angle of view.
		float bank_mist=mist(cloud_floor*vec2(.0037,.0051)+vec2(.015*t,-.007*t));
		float folds=mist(cloud_floor*vec2(.0091,.008)+.72*bank_mist);
		vec3 deep_tint=mix(vec3(.177,.412,.639),vec3(.019,.111,.105),garden);
		vec3 cloud_tint=mix(vec3(.697,.837,.95),vec3(.197,.389,.296),garden);
		float cover=smoothstep(.33,.8,.73*bank_mist+.27*folds);
		vec3 bed=mix(deep_tint,cloud_tint,cover);
		c=mix(c,bed,max(wash_margin,.093+.37*cover+.22*smoothstep(.5,1.,flank)));
		c+=.069*folds*cloud_tint;
	}
	if(canal){
		float mid=.5*(edge.x+edge.y);
		float x=valley.x-mid;
		float r=abs(x)-.5*(edge.y-edge.x);
		vec2 water=vec2(valley.x,valley.y)+glint*vec2(1320.,866.);
		float swell=fb(water*vec2(.012,.061)+vec2(-.25*t,.11*t));
		float mote=fb(water*vec2(.052,.318)+vec2(.45*t,.71*t)+1.7*swell);
		float curl=fb(water*vec2(.115,.679)+vec2(-.44*t,1.12*t));
		float band=fb(water*vec2(.008,.02)+vec2(.0,.05*t));
		float width=9.+20.*band;
		float line=water.x-mid+26.*sin(q.y*10.2)+39.*(swell-.5)+16.*(mote-.5);
		float mirror=exp2(-line*line/(width*width));
		float spark=smoothstep(.49,.87,.51*mote+.34*curl+.15*swell);
		vec3 river=mix(vec3(.019,.032,.078),vec3(.083,.149,.288),.5*swell+.13*mote+.37*band);
		river+=vec3(.34,.49,.84)*mirror*(spark*.92+.098*swell)*(.14+.97*band);
		river+=vec3(.151,.362,.691)*gloss;
		int lane=int(side);
		if(r<.0 && river_count[lane]>0){
			vec2 screen=p*vec2(800.,900.);
			vec2 jitter=vec2(37.*(mote-.5)+21.*(swell-.5),14.*(curl-.5));
			vec3 reflection=vec3(.0);
			for(int i=0;i<river_count[lane];i++){
				vec4 source=river_flames[lane*6+i];
				vec2 delta=(screen-source.xy+jitter)/vec2(36.,67.);
				float sq=dot(delta,delta);
				if(sq>6.5)continue;
				float glimmer=.81*spark+.19*mote;
				float shards=smoothstep(.35,.83,glimmer);
				float shine=exp2(-sq)*(.046+.765*shards+.184*glimmer);
				reflection+=EMBER_HUE[int(source.z)]*shine*source.w;
			}
			river+=reflection/(1.+1.13*reflection);
		}
		river*=1.-.66*smoothstep(-71.,9.,r);
		river+=vec3(.028,.051,.081)*spark*exp2(-.0069*r*r);
		// A continuous towpath behind the retaining wall, in survey
		// coordinates. Slabs follow the bend, never the camera.
		vec2 joint=vec2(r*.066,valley.y*.042);
		joint.y+=.5*mod(floor(joint.x),2.);
		vec2 cut=abs(fract(joint)-.5);
		float stone=hash(floor(joint));
		float crack=smoothstep(.442,.488,max(cut.x,cut.y));
		float wet=fb(vec2(valley.x*.042,.061*valley.y));
		vec3 path=mix(vec3(.023,.029,.051),vec3(.077,.088,.138),.27*stone+.56*wet+.17*curl);
		path*=1.-.39*crack;
		path*=.65+.31*smoothstep(4.,22.,r);
		path*=.97-.45*smoothstep(47.,123.,r);
		c=mix(river,path,smoothstep(-1.,1.,r));
	}
	float abyss=gap?smoothstep(.117,.213,y)*(1.-smoothstep(.738,.849,y))*(1.-smoothstep(.164,.384,abs(u-.5))):0.;
	float light=dot(c,vec3(.244,.647,.109));
	float bank=smoothstep(.44,.82,.63*fog+.37*veil+.22*cloud_seam);
	// Preserve highlights on roof tiles and lanterns. Cool, less contrasty
	// shadows in the play area separate the action from the paintings.
	vec3 air=vec3(.285,.502,.67)*day+vec3(.139,.187,.342)*dusk+vec3(.29,.534,.373)*garden+vec3(.282,.103,.114)*fire;
	c=mix(c,air,.026+bank*(.163+.08*day+.063*flank)+cloud_seam*.087+margin*(.28+.39*fog));
	// Different depths move through the frame at different speeds.
	float near_mist=smoothstep(.54,.86,veil+.081*fog);
	c=mix(c,air,near_mist*(.08+.19*day+.112*flank));
	// Keep the open sky luminous and let the banks carry more colour.
	// Grade the landscape before player shadows and spell lighting.
	c=mix(c,c*vec3(.68,.87,1.),day*(.38-.29*flank));
	c*=mix(.86,1.,flank)+.12*garden+.17*dusk+.075*day;
	c*=vec3(1.)+garden*vec3(.025,.09,.0)+dusk*vec3(.0,.075,.10);
	c/=1.+c*(day*.57+.14);
	c*=1.-.22*smoothstep(.86,1.11,p.y)-.12*(1.-smoothstep(.0,.18,p.y));
	float rays=pow(fb(vec2(10.*(p.x+.42*p.y)+.2*t,1.))*.70+fb(vec2(59.*(p.x+.41*p.y)+.24*t,0.))*.3,4.);
	c+=(day+garden)*vec3(.27,.211,.13)*rays*(1.-.62*p.y);
	c+=max(.0,light-.14)*dusk*.156*vec3(1.,.77,.42);
	vec2 distance_to_hero=(p-mix(pilots.xy,pilots.zw,side))*vec2(4.6,4.35);
	float wake=exp2(-dot(distance_to_hero,distance_to_hero)*1.69);
	c*=1.-wake*(.27+.13*day);
	// The cast shadow separates, diffuses and falls behind on a climb.
	toe.x-=toe.y*.22;
	vec2 ellipse=toe/mix(vec2(39.,19.),vec2(70.,45.),foot.z);
	float contact=exp2(-dot(ellipse,ellipse)*1.43);
	c*=1.-contact*foot.w*(.69-.59*foot.z)*(1.-.88*abyss);
	if(scene_id==3){
		int pair=2*int(side);
		vec2 floor_point=vec2(ground_xh.x,UV.y);
		float chain=link_shadow(links[pair],floor_point,ground_xh.y)+link_shadow(links[pair+1],floor_point,ground_xh.y);
		c*=1.-.46*chain*(1.-abyss);
		if(menu<.5){
			// The light field intersects the curved floor directly. The
			// contact darkens solid stone while lava remains self-lit.
			float cover=basalt_contact(vec3(ground_xh.x,UV.y,ground_xh.y),int(side));
			float molten=smoothstep(.095,.47,c.r-c.b*1.28);
			c*=1.-.79*cover*(1.-.89*molten);
		}
		// A recessed ash layer moves more slowly below the broken stone.
		float ash=fb(vec2(q.x*6.1+clock*.077,(valley.y+.53*view.x)*.0087));
		c=mix(c,vec3(.164,.074,.101),abyss*.37*smoothstep(.21,.78,ash));
		float ember=smoothstep(.127,.62,c.r-1.64*c.b);
		c+=vec3(.164,.039,.003)*ember*(.63+.37*ash);
	}
	c*=1.-mix(pulse.x,pulse.y,side)*(.72+.22*flank);
	float cold=mix(chill.x,chill.y,side);
	if(cold>.0) {
		float ash=mist(vec2(p.x*4.57+t*.103,p.y*3.1+t*.218)+fog*.53);
		float density=.21+.72*smoothstep(.17,.786,ash);
		float warmth=smoothstep(.13,.54,c.r-c.b);
		float ink=dot(c,vec3(.32,.6,.08));
		vec3 faded=mix(c*vec3(.19,.31,.617),vec3(.36,.579,.798)*ink,.65);
		faded+=vec3(.213,.023,.031)*warmth;
		c=mix(c,faded,cold*(.48+.45*density));
		float stream=smoothstep(.37,.71,ash+.03*sin(p.x*18.+p.y*7.+t));
		c+=vec3(.081,.136,.183)*cold*stream*veil;
		c*=1.-.52*cold*smoothstep(.61,1.28,length((p-.5)*vec2(1.87,1.71)));
		c+=cold*vec3(.091,.002,.011)*wake*(.18+.761*ash);
	}
	float overcast=mix(anvil.x,anvil.y,side);
	float cloud=mist(p*vec2(5.4,11.)+vec2(t*.211+.37*veil,t*-.103));
	float storm_front=(1.-smoothstep(.01,.63,p.y-.436*cloud+.26*veil))*overcast;
	c=mix(c,c*vec3(.14,.09,.246)+vec3(.053,.028,.16)*pow(cloud,2.),.89*storm_front);
	vec3 storm=mix(storm_a,storm_b,side);
	vec2 delta=(p-storm.xy)*vec2(1.,1.125);
	float fork=delta.x*delta.x+delta.y*delta.y*mix(.34,1.,smoothstep(-.18,.12,delta.y));
	float fill=exp2(-fork*14.)*(.04+.77*fog)*storm.z;
	c+=fill*(c*vec3(1.14,1.34,2.26)+vec3(.098,.093,.324)*(.06+veil*veil+.35*storm_front));
	if(menu>.5){
		vec2 full=vec2(UV.x,.14+.64*UV.y+.039*sin(t*.18));
		c=texture(landscape,full).rgb;
		c=mix(c,shade,.43+.14*veil);
		c*=.92-.35*smoothstep(.4,.98,UV.y);
	}
	ALBEDO=c*(1.-dim);
}
