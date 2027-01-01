shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_opaque;

#include "res://rift/stages/lens.gdshaderinc"
#include "res://rift/stages/canal.gdshaderinc"
#include "res://rift/stages/botany.gdshaderinc"

uniform vec4 lens;
uniform vec4 night; // seconds, lane, altitude, exposure
instance uniform vec4 place; // river-front corner X, longitudinal centre, sign, scale
instance uniform vec4 pier; // base elevation, breeze, pressure, type
instance uniform vec4 style; // cosine and sine of yaw, roof tone, window intensity
varying vec2 field;
varying vec3 point;
varying vec3 surface;
varying vec3 eye;
varying vec3 dye;
varying vec2 label;
varying float level;

void vertex(){
	vec3 p=VERTEX;
	float mark=round(UV2.x);
	if(pier.w==12.)p.y*=.77;
	point=p;
	if(pier.w==12.)point.y+=.1230366;
	if(mark>=34.)p=tip_wind(p,UV,night.x,UV2.y,pier.yz,false);
	if(mark==8.){
		// Only leaves and willow strands have wind weights. Wood, roots
		// and stones are rigid, even as a gust runs down a bank.
		float u=COLOR.a;
		float wave=1.83*night.x+7.87*UV2.y-1.26*u;
		p.x+=u*(.027*sin(wave)+.106*pier.y);
		p.z+=u*(.017*cos(wave*.74)+.079*pier.z);
		p.y+=u*.012*(.5+.5*cos(wave)+pier.z);
	}
	if((mark==3.||mark==9.) && pier.w!=4.){
		// One motion for hanger, cap, paper and tassel. The bail remains
		// pinned to the timber beam at UV2.y in model coordinates.
		float f=COLOR.a*8.31+2.9*night.x;
		float angle=.041*sin(f)+pier.y*.33;
		float d=UV2.y-p.y;
		p.x+=sin(angle)*d;
		p.y+=(1.-cos(angle))*d;
		p.z+=.116*pier.z*d;
	}
	if(pier.w==5.){
		float tilt=.034*sin(night.x*2.72+place.x)+pier.y*.146;
		p.xy=mat2(vec2(cos(tilt),sin(tilt)),vec2(-sin(tilt),cos(tilt)))*p.xy;
		p.y+=.013*sin(night.x*3.51+place.x)+pier.z*.038;
	}
	mat2 rot=mat2(vec2(style.x,-style.y),vec2(style.y,style.x));
	vec3 v=p*(100.*place.w);
	v.xz=rot*v.xz;
	float x=place.x+place.z*v.x;
	float row=place.y+v.z*.70710678;
	float h=pier.x+v.y*.70710678;
	vec3 ray=sight(vec3(x,row,h),lens);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*lane_point(ray,night.y,street_depth(h));
	field=ray.xz;
	level=h;
	// View and face normal in local space (including mirrored houses).
	vec3 observer=vec3(0.,lens.xy)/max(.001,141.421356*lens.z*lens.w);
	eye=observer-vec3(x*.01,h*.01414213562,row*.01414213562);
	eye.x*=place.z;
	eye.xz=transpose(rot)*eye.xz;
	surface=NORMAL;
	dye=COLOR.rgb;
	label=UV2;
}

float lead(float u,float width){
	float aa=clamp(fwidth(u)*.58,.018,.326);
	return 1.-smoothstep(max(.0,width-aa),width+aa,abs(fract(u+.5)-.5));
}

void fragment(){
	float x=field.x/field.y;
	if(abs(x)>400.||level<-.05)discard;
	float kind=round(label.x);
	float form=pier.w==12.?4.:pier.w;
	vec3 eye_n=normalize(eye);
	vec3 n=normalize(surface);
	if(dot(n,eye_n)<0.)n=-n;
	float top=max(0.,n.y);
	float grazing=1.-abs(dot(eye_n,n));
	float moon=max(.0,dot(n,vec3(-.36,.892,.27)));
	// Move outside the surface for sky visibility. Direct lantern light
	// is sampled closer so it can reach finely carved rails and columns.
	vec4 light=bank_light(point+n*.056,form);
	float sky=light.r;
	float direct=light.g;
	float spill=light.b*(.77+.26*style.w)*(.973+.027*sin(3.29*night.x+style.w*7.));
	vec2 plane=point.xz+point.y*vec2(.91,.822);
	float wash=brush(plane*vec2(9.,17.));
	float fibre=brush(plane*vec2(37.,74.)+wash*.71);
	float grit=grain_id(floor(plane*154.));
	float fleck=.49*wash+.31*fibre+.20*grit;
	float edge=grazing*grazing;
	vec3 base=pow(max(dye,vec3(0.)),vec3(2.18));
	vec3 blue=vec3(.36,.488,.78)*(.29+.82*sky)*(.69+.32*top);
	blue+=vec3(.345,.449,.649)*(.18+.82*direct)*moon;
	vec3 c=base*blue;
	vec3 ink_light=vec3(.0);
	float ember=.0;
	float bounce=1.;
	if(kind==20.){
		// The pagoda lamp's paper sits behind physical mullions.
		ember=.96;
		c=vec3(2.05,.832,.286)*(.87+.07*sin(5.*night.x+point.x));
	}else if(kind==1.){
		// Overlapping ceramic pan tiles. Break the specular line at each
		// lap, and integrate it over the pixel as the eave recedes.
		float tile=floor(UV.x+.5);
		float h=UV.y*11.5+.19*grain_id(vec2(tile,1.));
		vec2 index=vec2(tile,floor(h));
		float q=fract(UV.x+.5)-.5;
		float shift=grain_id(index);
		float cap=exp2(-q*q*23.);
		float seam=lead(h,.032);
		float course=fract(h);
		float lod=1.-smoothstep(.24,.84,fwidth(UV.x));
		float lap=exp2(-course*19.);
		float split=lead(UV.x+.5,.026);
		float stroke=lead(UV.x+.082+.053*(shift-.5),.029);
		float pool=brush(plane*vec2(4.3,3.1)+style.z*8.1);
		c*=style.z*(.51+.66*shift+.33*pool);
		c*=1.+lod*(.37*cap-.32*seam-.28*split-.22*sin(6.283185*q));
		c*=.77+.31*sky;
		float glint=(stroke*(.15+.79*shift)+.59*lap*cap+.096*lap)*(.35+.65*pool);
		c+=vec3(.063,.104,.19)*glint*(.42+.7*moon)*(.24+.76*direct)*lod;
		c+=vec3(.014,.025,.041)*cap*(.37+.63*sky)*lod;
		c+=vec3(.033,.057,.091)*pow(clamp(1.-UV.y,.0,1.),19.)*fleck;
		c*=.69+.34*smoothstep(.0,.178,UV.y);
		bounce=.41;
	}else if(kind==2.){
		vec2 q=UV-.5;
		float z=style.w*label.y*(1.13+.042*cos(night.x*2.73+point.z*9.));
		float lattice=max(lead(UV.x*12.,.033),lead(UV.y*6.,.022));
		float frame=max(lead(UV.x*4.,.043),lead(UV.y*2.,.029));
		float dist=min(.5-abs(q.x),.5-abs(q.y));
		float trim=1.-smoothstep(.017,.032,dist);
		float wood=clamp(max(max(lattice*.72,frame),trim),0.,1.);
		float glow=exp2(-dot(q+vec2(.043,.106),q+vec2(.043,.106))*6.14);
		float pane=grain_id(floor(UV*vec2(4.,2.))+style.z*5.);
		ember=clamp(z*(.22+1.3*glow),.0,1.);
		vec3 silk=vec3(.015,.012,.028)+vec3(1.67,.715,.343)*z*(.31+1.24*glow)*(.65+.35*pane);
		vec3 rail=vec3(.018,.012,.02)+vec3(.183,.045,.009)*ember;
		c=mix(silk,rail,wood);
	}else if(kind==3.){
		float v=UV.y;
		float end=abs(v-.5);
		float flame=exp2(-12.*(v-.508)*(v-.508))*pow(max(.0,dot(n,eye_n)),.71);
		float ribs=1.-.23*lead(UV.x*16.,.028)-.092*lead(v*15.,.044);
		float border=smoothstep(.31,.484,end);
		float spark=.957+.043*cos(4.13*night.x+point.z*3.71);
		c=mix(vec3(1.15,.083,.033)+vec3(1.52,.657,.157)*flame,vec3(.568,.031,.014),border);
		c=mix(c,vec3(1.32,.518,.132),.79*lead((end-.391)*2.,.015));
		c*=spark*ribs;
		ember=1.;
	}else if(kind==4.||kind==12.){
		// Ashlar, worn at the arris. Radial voussoirs have their own UVs.
		vec2 wall=top>.76?point.xz:vec2(point.x+point.z,point.y);
		vec2 blocks=wall*(top>.76?vec2(5.7,2.95):vec2(3.7,9.5));
		blocks.x+=.5*mod(floor(blocks.y),2.);
		if(kind==12.)blocks=UV;
		vec2 b=fract(blocks);
		float rim=min(min(b.x,b.y),min(1.-b.x,1.-b.y));
		float cut=smoothstep(.002,.057,rim);
		float crest=exp2(-94.*abs(rim-.054));
		c*=.66+.26*grain_id(floor(blocks))+.42*fleck;
		c*=.72+.28*cut;
		c+=vec3(.032,.044,.068)*(.23+.77*direct)*crest;
		c=mix(c,c*vec3(.68,.908,.677),.73*(1.-smoothstep(.02,.221,point.y))*wash);
		bounce=1.1;
	}else if(kind==6.){
		float cane=lead(UV.x*37.,.064);
		float reed=lead(UV.y*52.,.036);
		c*=1.-.31*cane-.29*reed;
		c+=vec3(.028,.037,.052)*top*(.28+.72*fibre)*sky;
	}else if(kind==7.){
		float stone=brush(vec2(point.z+point.x*.71,point.y+.15*point.x)*vec2(11.,27.)+wash);
		float moss=smoothstep(.38,.74,wash+.11*fibre)*top;
		c*=.48+.72*stone+.29*grit;
		c=mix(c,c*vec3(.59,1.07,.77),moss);
		c+=vec3(.014,.023,.039)*edge*sky;
		bounce=.52;
	}else if(kind==8.||kind==15.||kind==16.){
		float vein=1.-smoothstep(.008,.063,abs(UV.x-UV.y));
		c*=.53+.55*sky+.42*label.y;
		c+=vec3(.013,.029,.047)*(.17+.72*label.y)*(.12+.88*direct);
		c+=vec3(.008,.016,.026)*vein*sky;
		if(kind==16.)c+=base*vec3(.381,.33,.39);
		if(kind==8.&&form==8.&&dye.r>dye.g*1.16){
			vec3 tone=mix(vec3(.98,.36,.38),vec3(1.,.9,.98),smoothstep(.67,1.21,style.w));
			c=(c+base*vec3(.369,.284,.237))*.83*tone;
		}
		bounce=.53;
	}else if(kind>=34.){
		vec4 tex=brush_tip(kind,UV);
		if(tex.a<.337)discard;
		vec3 night_tint=kind==36.?mix(vec3(.853,.192,.19),vec3(.86,.71,.911),smoothstep(.56,1.29,style.w)):vec3(.376,.658,.981);
		c=tex.rgb*night_tint*(.13+.63*sky+.47*moon*direct)*(.71+.43*label.y);
		c+=vec3(.005,.009,.019)*edge;
		bounce=.253;
	}else if(kind==17.){
		c*=.62+.34*wash+.22*fibre;
		c*=.52+.48*smoothstep(.25,.92,point.y);
	}else if(kind==11.){
		c*=.681+.42*fleck;
		c+=vec3(.031,.051,.092)*sky*(edge+.34*moon);
		bounce=.57;
	}else{
		// Hairline checks in dark lacquer. No shared screen-space noise.
		vec2 plank=vec2(point.z+point.x,point.y);
		if(abs(n.y)>.67)plank=point.xz;
		float grain=brush(plank*vec2(87.,7.)+wash);
		c*=.746+.507*grain;
		c+=vec3(.012,.016,.026)*edge*sky;
		if(kind==10.)bounce=.62;
	}
	if(kind!=2.&&kind!=3.&&kind!=20.){
		ink_light=vec3(1.,.298,.087)*(vec3(.126)+base*2.61);
		c+=ink_light*spill*(.52+.76*spill)*bounce;
		c+=vec3(.004,.007,.017)*(.51+.49*sky);
		c*=.56+.44*smoothstep(.0,.166,point.y);
	}
	c*=.812+.354*fleck;
	float distant=smoothstep(.06,.51,field.y-1.);
	float rear=smoothstep(241.,461.,abs(place.x));
	float air=.016+.088*night.z+.219*distant+.204*rear;
	c*=1.-.153*rear;
	c=mix(c,vec3(.072,.113,.232),air*(1.-.59*ember));
	c*=1.051-.092*night.z;
	c*=.78+.21*smoothstep(23.,164.,abs(x));
	// Ease the highlight shoulder through fades so lanterns never pop.
	c/=1.+c*.416*(1.-smoothstep(.75,.88,night.w));
	ALBEDO=c*night.w;
}
