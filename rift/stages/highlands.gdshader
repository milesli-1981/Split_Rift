shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_prepass_alpha;
#include "res://rift/stages/lens.gdshaderinc"
#include "res://rift/stages/pigment.gdshaderinc"
#include "res://rift/stages/botany.gdshaderinc"

#include "res://rift/stages/ridge_light.gdshaderinc"
uniform vec4 lens;
uniform vec4 path; // clock, side, elevation, exposure
uniform float scene;
instance uniform vec4 base; // centre and scale in the pass
instance uniform vec4 build; // orientation, bank, model
instance uniform vec2 gust;

varying vec3 ray;
varying vec3 pt;
varying vec3 norm;
varying vec3 eye;
varying vec3 rest_n;
varying vec3 ink;
varying vec2 tag;
varying float elevation;
varying float along;

void vertex(){
	vec3 p=VERTEX;
	float mark=round(UV2.x);
	if(mark>=34.)p=tip_wind(p,UV,path.x,UV2.y,gust,mark==35.);
	if(mark==8.){
		float u=COLOR.a;
		float w=1.712*path.x+UV2.y*7.-1.71*u;
		p.x+=u*(.026*sin(w)+.118*gust.x);
		p.z+=u*(.021*cos(.82*w)+.127*gust.y);
		p.y+=u*.022*(gust.y+.46*sin(w));
	}
	mat2 yaw=mat2(vec2(build.x,-build.y),vec2(build.y,build.x));
	vec3 site=p;
	site.xz=yaw*site.xz;
	site.x*=build.z;
	vec3 world=base.xyz+site.xzy*base.w*vec3(100.,70.710678,70.710678);
	elevation=world.z;
	along=world.x;
	ray=sight(world,lens);
	// Cliffs continue well below the normal flight deck into a bank of
	// cloud. Keep that part of the depth range ahead of the far painting.
	float below=min(world.z,.0);
	float z=street_depth(max(.0,world.z))+.98*below/(55.-below);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*lane_point(ray,path.y,z);
	eye=vec3(0.,lens.xy)/max(.001,141.421356*lens.z*lens.w)-world.xzy*vec3(.01,.01414213562,.01414213562);
	rest_n=NORMAL;
	norm=NORMAL;
	norm.xz=yaw*norm.xz;
	norm.x*=build.z;
	pt=VERTEX;
	ink=COLOR.rgb;
	tag=UV2;
}

void fragment(){
	float x=ray.x/ray.z;
	if(abs(x)>400.)discard;
	// Exposed basalt ends where it intersects the actual curved terrain.
	float dx=clamp(abs(along)-114.,.0,355.);
	float floor_y=(356.-sqrt(356.*356.-dx*dx))*.70710678;
	if(scene==3. && elevation<floor_y)discard;
	float id=round(tag.x);
	bool forest=scene==2.;
	bool fire=scene==3.;
	vec3 n=normalize(norm);
	float face=dot(n,eye)<0.?-1.:1.;
	n*=face;
	// Offset toward the exposed side, out of the voxel that contains
	// the surface. Use model space, so shadow edges stay fixed in flight.
	vec4 light_at=ridge_light(pt+rest_n*face*.076,build.w);
	float ambient=light_at.r;
	float sun_path=ridge_day(light_at,build);
	float daylight=.16+.84*sun_path;
	float top=max(n.y,.0);
	float sun=max(.0,dot(n,RIDGE_SUN))*daylight;
	float sky=(.48+.46*n.y)*(.23+.77*ambient);
	vec3 shade=forest?vec3(.289,.517,.492):vec3(.512,.688,.881);
	vec3 pigment=pow(max(ink,vec3(.0)),vec3(2.09));
	vec2 uv=pt.xz+pt.y*vec2(.723,.513);
	float pool=brush(uv*3.1);
	float wash=brush(uv*17.74+pool*.63);
	float tooth=brush(uv*62.13+wash*.83);
	float dry=.45*pool+.31*wash+.24*tooth;
	vec3 light=shade*(.26+.823*sky)+vec3(.97,.866,.549)*(.94*sun);
	vec3 c=pigment*light;
	float opacity=1.;
	if(id>=34.){
		vec4 dye=brush_tip(id,UV);
		if(dye.a<.319)discard;
		float backlit=.48+.52*top+.28*sun;
		vec3 tint=forest?vec3(.746,.957,.843):vec3(.934,.982,1.07);
		c=dye.rgb*tint*backlit*(.81+.511*tag.y);
		c+=vec3(.013,.027,.028)*dry;
		if(id==35.)c+=dye.rgb*vec3(.307,.164,.374);
	}else if(id==30.||id==31.){
		// Vertical strokes are anchored to rock. Soft blue grooves between
		// warm larger planes and chlorophyll on the upper faces only.
		vec2 wall=vec2(pt.x+pt.z*.628,pt.y);
		float bed=brush(pt.xz*vec2(7.4,13.7)+dry);
		float weather=brush(pt.xz*vec2(34.,30.)+2.417*bed);
		float ridge=brush(wall*vec2(8.,2.35)+.83*pool);
		float fissure=brush(wall*vec2(41.,4.6)+ridge*1.2);
		float lip=brush(wall*vec2(1.4,12.7)+.58*wash);
		float chips=.42*fissure+.252*lip+.328*ridge;
		chips=mix(chips,.59*bed+.41*weather,top*top);
		c*=.432+.764*chips+.346*tooth;
		c+=vec3(.062,.106,.129)*(.161+.63*ridge)*(.31+sky);
		float green=smoothstep(-1.62,.11,pt.y+.38*chips)*smoothstep(.451,.851,.63*pool+.371*bed+.24*top);
		green=max(green,.36*top);
		vec3 moss=mix(vec3(.029,.081,.062),vec3(.214,.328,.104),sun)*(.28+.56*chips+.48*weather+.21*tooth);
		c=mix(c,moss,.77*green);
		c+=vec3(.181,.134,.061)*sun*top*smoothstep(.41,.93,bed)*weather;
		if(forest)c*=vec3(.54,.884,.83);
		if(fire){
			c=pigment*vec3(.64,.531,.73)*(.42+.44*chips+.32*sky);
			float hot=smoothstep(.41,.764,ridge)*smoothstep(.0,1.24,-pt.y+wash);
			c+=vec3(.76,.097,.014)*hot*(.234+.435*pow(lip,4.));
		}
	}else if(id==8.){
		float vein=1.-smoothstep(.01,.062,abs(UV.x-UV.y));
		float exposure=.187+.813*smoothstep(-.28,1.83,pt.y+pool*.781);
		c*=vec3(.728,1.061,.81)*(.694+.617*tag.y)*(.663+.541*exposure);
		c+=vec3(.033,.059,.021)*top*dry;
		c+=vec3(.021,.031,.018)*vein;
		if(ink.b>ink.g*1.07)c+=pigment*vec3(.49,.305,.67);
	}else if(id==10.){
		c*=.54+.29*wash;
		c+=vec3(.052,.083,.029)*smoothstep(.49,.762,dry)*sky;
	}else if(id==32.||id==33.){
		float shaft=pt.y+path.x*(2.71+tag.y*.69);
		float f=brush(vec2(pt.z*41.,shaft*2.8));
		float mist=brush(vec2(pt.z*11.,shaft*1.1));
		float white=pow(f*.69+mist*.31,2.);
		c=mix(vec3(.061,.253,.28),vec3(.721,.94,.809),.11+.41*tag.y+.51*white);
		c+=vec3(.28,.462,.372)*white;
		if(id==32.){
			float bubbles=brush(vec2(pt.z*87.,shaft*8.4));
			float broken=smoothstep(.193,.764,.44*bubbles+.36*f+.2*mist);
			float filament=smoothstep(.02,.32,min(UV.x,1.-UV.x));
			c=mix(c,vec3(.69,.91,.924),broken*.466);
			opacity=(.11+.327*filament+.44*broken)*(.83+.17*tag.y);
			opacity*=1.-.72*smoothstep(.41,.971,UV.y);
		}
		if(id==33.)c=mix(vec3(.042,.131,.117),c,.443*dry);
	}else if(id==1.){
		float ridge=.5+.5*cos(UV.x*6.28318);
		float strip=1.-smoothstep(.215,.812,fwidth(UV.x));
		float row=floor(UV.x+.5);
		float segment=UV.y*11.4+.17*grain_id(vec2(row,2.));
		float shift=grain_id(vec2(row,floor(segment)));
		float lap=exp2(-fract(segment)*18.);
		float rain=brush(uv*6.17+.683);
		float flash=clamp(.61*shift+.53*rain,.0,1.);
		c*=.753+.424*shift+.411*ridge*strip-.079*lap;
		c+=vec3(.123,.167,.191)*(.13+sun)*strip*flash*(.42*lap+.63*pow(ridge,4.));
		c+=vec3(.029,.062,.094)*pow(clamp(1.-UV.y,.0,1.),17.)*dry*ambient;
	}else if(id==2.){
		float grid=smoothstep(.052,.123,abs(fract(6.*UV.x)-.5));
		c=mix(vec3(.482,.292,.124),vec3(.094,.061,.052),.778*grid);
	}else if(id==3.||id==20.){
		float spark=.48+.52*sin(UV.y*3.14159);
		c=vec3(1.64,.317,.064)*spark*(.913+.083*cos(path.x*5.+tag.y));
	}else if(id==4.||id==12.){
		vec2 block=top>.79?pt.xz*vec2(4.31,2.87):vec2((pt.x+pt.z)*3.746,pt.y*8.6);
		block.x+=.5*mod(floor(block.y),2.);
		c*=.64+.26*grain_id(floor(block))+.331*dry;
		vec2 joint=abs(fract(block)-.5);
		float rim=max(joint.x,joint.y);
		c*=1.-.412*smoothstep(.426,.5,rim);
		c+=vec3(.048,.061,.081)*exp2(-102.*abs(rim-.426))*ambient*(.22+.78*sun);
		if(!fire)c=mix(c,c*vec3(.588,.884,.503),smoothstep(.415,.861,wash+.21*pool));
	}
	if(fire&&id!=3.&&id!=20.){
		c*=vec3(.81,.473,.561);
		float heat=.673+.189*sin(path.x*3.21+pt.z*2.)+.138*sin(path.x*6.173-pt.x);
		c+=vec3(.29,.061,.013)*heat*(.34+.59*max(.0,-n.y)+.21*wash);
	}
	if(id!=3.&&id!=20.&&id!=32.){
		c*=.39+.61*ambient;
		if(fire)c+=vec3(.68,.173,.035)*light_at.b*(.38+.62*light_at.b);
	}
	c*=.73+.56*dry;
	float haze=smoothstep(.04,.63,ray.z-1.)*.26+.093*path.z;
	float shoulder=1.-smoothstep(-.9,.917,pt.y+.507*dry);
	haze+=.173*shoulder;
	float dissolve=min(pt.y*72.,elevation)+48.*(pool-.5)+28.*(wash-.5);
	haze+=.44*(1.-smoothstep(-224.,-62.,dissolve));
	vec3 fog=forest?vec3(.061,.206,.186):(fire?vec3(.172,.073,.084):vec3(.293,.513,.718));
	c=mix(c,fog,clamp(haze,.0,.95));
	c*=.72+.28*smoothstep(43.,211.,abs(x));
	if(fire)c*=.64+.36*smoothstep(0.,12.,elevation-floor_y);
	ALBEDO=c*path.w;
	ALPHA=fire?1.:opacity*smoothstep(-227.,-59.,dissolve);
}
