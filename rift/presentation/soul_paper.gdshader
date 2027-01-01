shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://rift/presentation/lantern.gdshaderinc"
#include "res://rift/presentation/reflection.gdshaderinc"
#include "res://rift/presentation/lantern_play.gdshaderinc"
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D cutting : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 accent : source_color;
uniform float power=0.0;
uniform float impact=0.0;
uniform float lightness=1.0;
uniform float vanish=0.0;
uniform vec3 held_souls=vec3(0.);
// Seconds from the pose clock, charge, wake of the chest, share of light left.
// No TIME. A paused battle, a replay and a scrubbed study share the same state.
instance uniform vec4 ritual=vec4(0.,0.,0.,1.);
varying vec3 local;
varying vec3 world_normal;
void vertex() {
	local=VERTEX;
	world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	grain_axis=paper_axis(MODELVIEW_MATRIX);
}
float edge_ink(float u,float center,float width) {
	float aa=clamp(fwidth(u),.0006,.048);
	return 1.-smoothstep(width*.28,width+aa*.5,abs(u-center));
}
void fragment() {
	vec3 n=normalize(world_normal)*(FRONT_FACING?1.:-1.);
	vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
	float rim=pow(clamp(1.0-abs(dot(NORMAL,VIEW)),0.,1.),3.0);
	float t=ritual.x;
	float charge=ritual.y;
	float knock=ritual.z;
	float ember=ritual.w;
	float breathing=sin(t*2.31+.63*sin(1.41*t));
	float spirit=clamp(.12+.05*breathing+charge*.72+.46*knock,0.,1.3);
	vec3 azure=vec3(.032,.48,.51);
	vec3 bronze=vec3(.345,.133,.036);
	vec3 base=vec3(.0);
	vec3 light_inlay=vec3(.0);
	float mat=floor(UV2.x+.5);
	lustre=.32;
	specular_tint=vec3(.69,.377,.223);
	if (mat<.5){
		base=texture(cloth,UV).rgb;
		lustre=.31+gilt(base)*.67;
		specular_tint=mix(vec3(.61,.49,.40),vec3(2.04,1.58,.64),gilt(base));
	} else if(mat<1.5) {
		float u=UV.x;
		float r=UV.y;
		float a=u*6.2831853;
		// Carry the original oil-paper fibre and peony print across the gores.
		vec2 at=mix(vec2(223.,469.),vec2(197.+46.*fract(u*9.),399.),r)/514.;
		vec2 dx=vec2(46.*9.*r/514.,0.);
		vec2 dy=vec2((197.+46.*fract(u*9.)-223.)/514.,-70./514.);
		vec3 silk=textureGrad(cloth,at,dx*dFdx(u)+dy*dFdx(r),dx*dFdy(u)+dy*dFdy(r)).rgb;
		float lacquer=smoothstep(.027,.19,silk.g-silk.b*.56);
		vec3 folding=paper_folds(UV);
		float rib=folding.x;
		float wear=.46+.31*sin(a*37.+sin(r*56.))+.23*cos(a*13.-r*11.);
		float pool=smoothstep(.116,.42,r)*(1.-smoothstep(.66,.971,r));
		float drape=.66+.13*pool+.086*wear+folding.y-.113*folding.z;
		float stain=.5+.25*cos(a*4.+.5*sin(a*19.)+r*7.)+.25*sin(a*9.+r*.76);
		drape*=mix(.77,1.03,stain)*(.74+.26*smoothstep(.14,.359,r));
		// The rim is a narrow wine-red binding. The old ornaments are
		// printed with ageing pigment, with no self-lit band at the edge.
		vec3 motif=texture(cutting,vec2(u*4.,r)).rgb;
		float petal=motif.b*(.27+.68*wear);
		float binding=smoothstep(.848,.996,r);
		float cuff=motif.r*smoothstep(.784,.854,r)*(.28+.68*wear);
		float stitch=edge_ink(r,.928,.006)*smoothstep(.32,.65,cos(a*72.));
		float leaf=edge_ink(r,.188,.006)+edge_ink(r,.964,.004)+stitch;
		base=mix(vec3(.386,.005,.015),silk*vec3(.72,.132,.26),.337)*drape;
		base*=1.-.66*binding;
		base+=vec3(.124,.013,.006)*lacquer;
		base=mix(base,vec3(.084,.003,.011),.35*cuff);
		base=mix(base,vec3(.484,.154,.03),min(.82,(petal+leaf)*.69));
		base*=1.-.46*rib;
		// Cast from below the sheet. Bamboo crossing the little theatre
		// interrupts the light; the fold highlights pass over the figures.
		vec2 disc=paper_plane(UV);
		vec4 company=paper_theatre(disc,play.x);
		float festival=smoothstep(.215,.949,play.z)*ember;
		float theatre_light=smoothstep(.0,.66,play.z)*ember*(.67+.242*min(1.,charge+knock))*(1.-.24*play.w);
		float projection=min(1.,company.r*1.09)*festival;
		float transmission=(1.-.72*rib)*(1.+folding.y*.83-.24*folding.z)*(.86+.14*wear);
		float wave=1.-smoothstep(.018,.175,abs(r-(.025+charge*.89+.03*breathing)));
		float wash=theatre_light*transmission;
		float spirit_ink=clamp(.98*projection+.98*company.g*festival+.98*company.b*festival,.0,1.);
		base=mix(base,vec3(.012,.004,.014),spirit_ink);
		light_inlay+=vec3(.076,.004,.009)*pool*spirit*(.42+.31*wave)*transmission;
		light_inlay+=vec3(.042,.005,.011)*charge*wave*transmission;
		light_inlay+=vec3(.007,.116,.139)*company.a*wash;
		light_inlay+=vec3(.004,.075,.083)*lantern_runner(disc,play.x)*wash;
		light_inlay*=1.-.946*spirit_ink;
		light_inlay+=vec3(.068,.512,.515)*company.g*wash*smoothstep(.21,.81,play.z);
		light_inlay+=vec3(.231,.935,.988)*company.b*wash;
		lustre=.022+.09*lacquer+.106*min(1.,petal+leaf);
		specular_tint=vec3(.158,.079,.04);
	} else if(mat<2.5) {
		// Split cane, deep oxblood lacquer on the underside.
		base=vec3(.156,.035,.010)*(.83+.17*sin(UV.x*18.84955));
		base+=vec3(.048,.016,.001)*UV.y;
	} else if(mat<3.5 || mat>5.5) {
		float patina=.37+.42*sin(local.x*307.+local.y*71.)*sin(local.z*347.+local.y*175.);
		base=mix(bronze,vec3(.146,.043,.008),patina)*(.53+.5*UV2.y);
		base+=vec3(.181,.117,.042)*smoothstep(5.,6.,mat);
		float cold=1.-smoothstep(.016,.041,length(local-vec3(0.,.348,0.)));
		// Engraved bronze catches narrow warm reflections between blue
		// shadows. Keep the oxide in the recesses of each petal.
		vec3 ray=reflect(-eye,n);
		float gilt_edge=smoothstep(.76,.997,UV2.y);
		float groove=.056*sin(780.*local.y+38.*ray.x)*sin(516.*local.z);
		float strip=pow(clamp(1.-abs(ray.y-.28+groove),0.,1.),14.);
		float sheen=pow(max(.0,dot(ray,normalize(vec3(-.54,.69,.36)))),7.);
		float under=pow(1.-clamp(abs(ray.y+.37),.0,1.),17.);
		float crown=smoothstep(.286,.311,local.y);
		base*=mix(.832,.178+.374*gilt_edge,crown);
		light_inlay+=azure*cold*.159*ember;
		light_inlay+=vec3(.388,.212,.110)*(.47*strip+sheen*.83+.14*gilt_edge)*(.9-.47*patina);
		light_inlay+=vec3(.092,.147,.145)*under;
		light_inlay+=mix(vec3(.146,.067,.027),vec3(.051,.099,.107),crown)*pow(rim,.4);
		lustre=.813;
		specular_tint=vec3(.916,.554,.278);
	} else if(mat<4.5) {
		base=vec3(.006,.117,.099);
		float core=pow(1.-rim,.73)*(.87+.13*sin(5.7*t+UV.y*9.4));
		light_inlay+=(azure*(.263+spirit*.39)+vec3(.053,.196,.21)*core)*ember;
		lustre=.48;
		specular_tint=vec3(.18,.59,.63);
	} else {
		base=vec3(.184,.011,.004);
	}
	base*=lightness;
	vec3 col=indirect(base,n,eye,rim,.0)+base*vec3(.126,.065,.046)+light_inlay;
	if (mat>2.5 && mat<3.5)col=col*.669+light_inlay*.331;
	col+=accent*power*(rim*.41+.045);
	// A cool binding lights up at the highest affordable tier. The
	// pigment lives on the carried canopy, never on the launched ward.
	if(held_souls.y>.5 && mat>.5 && mat<1.5){
		float trim=smoothstep(.875,.969,UV.y)+.56*(1.-smoothstep(.072,.133,UV.y));
		float ribs=pow(max(.0,cos(6.2831853*9.*UV.x)),7.)*.28;
		col+=vec3(.035,.75,.88)*(trim+ribs)*(.71+.39*held_souls.z);
	}
	if(mat>3.5 && mat<4.5)col+=vec3(.057,.83,.93)*held_souls.y;
	col=mix(col,vec3(1.,.57,.38),impact*.76);
	if (vanish>0.001) {
		// Re-form from the red grip outwards, spreading across the ribs.
		// Work in object space so the edge follows both the fold and spin.
		vec3 q = local - vec3(0.,-.020,0.);
		float radial = length(q.xz);
		float angle = atan(q.z,q.x+.00001);
		float arc = sin(12.*angle+4.5*radial);
		float wave = sin(5.*angle+7.*q.y+arc*.55);
		float vein = sin(24.*angle-12.*radial+wave*1.6);
		float spread = 1.64*length(q)+1.41*radial;
		float crest = (.039*arc+.061*wave+.018*vein)*smoothstep(.012,.119,radial);
		float border = mix(1.092,-.056,vanish)-spread+crest;
		if (border<0.) discard;
		float edge = 1.-smoothstep(.0,.039,border);
		col += vec3(.008,.107,.138)*(1.-smoothstep(.0,.123,border));
		col = mix(col,vec3(.125,.561,.637),edge*.87);
	}
	if (lamp_a.w>.001) {
		vec3 place=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		col+=reflected_light(place,NORMAL,.0)*(1.-vanish);
	}
	ALBEDO=base*max(.0,1.-impact*.73);
	EMISSION=col;
	ROUGHNESS=.73-.3*lustre;
}
