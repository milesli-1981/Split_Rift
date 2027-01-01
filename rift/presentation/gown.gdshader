shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;

#include "res://rift/presentation/reflection.gdshaderinc"
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D stitchwork : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 accent : source_color;
uniform float power = 0.0;
uniform float impact = 0.0;
uniform float lightness = 1.0;
uniform float vanish = 0.0;
uniform float lids = 0.0;

// On the original diagonal UV island, carry the painted lashes down
// with the lids as the mesh closes over the separate eyeballs.
vec3 eyelids(vec3 pigment,vec2 uv,float amount){
	vec2 px=uv*1536.;
	vec2 u=vec2(.697,-.717);
	vec2 v=vec2(-u.y,u.x);
	vec2 mid=vec2(947.8,280.55);
	float side=sign(dot(px-mid,u));
	vec2 off=px-mid-u*side*16.41;
	vec2 eye=vec2(dot(off,u),dot(off,v));
	float x=eye.x/8.51;
	float y=eye.y-.67+1.84*x*x+.25*x*side;
	float reach=1.-smoothstep(.58,1.09,abs(x));
	float weight=reach*(1.-smoothstep(3.55,6.35,abs(y+.21)));
	if(weight>.0001){
		float fall=1.36-.89*x*x;
		float dy=(y-fall)/max(.118,1.-.93*amount)+fall;
		dy=clamp(dy,-5.7,5.4);
		vec3 open=textureLod(cloth,uv+v*(dy-y)/1536.,.0).rgb;
		vec3 top=textureLod(cloth,uv+v*(-5.45-y)/1536.,.0).rgb;
		vec3 low=textureLod(cloth,uv+v*(6.8-y)/1536.,.0).rgb;
		vec3 closed=mix(top,low,smoothstep(-5.,4.,y))*.91;
		float lash=(1.-smoothstep(.29,1.36,abs(y-fall)))*smoothstep(.01,.72,weight);
		closed=mix(closed,vec3(.042,.006,.015),lash*.91);
		vec3 paint=mix(open,closed,smoothstep(.53,.96,amount));
		pigment=mix(pigment,paint,weight*smoothstep(.0,.15,amount));
	}
	return pigment;
}
// Rest-pose attributes are bound to the vertices, not to the view.
// Red is local visibility, green the original fabric island. Blue and alpha
// hold the height and the angle across either face of the skirt.
varying vec3 world_normal;
varying vec3 model_pt;
varying float grain_weight;
varying float threads;
varying float pearl;
varying float shade;
varying vec3 highlight;
uniform vec3 uplight=vec3(.0);
uniform float casket_light=.0;
uniform float soul_light=.0;
uniform vec3 held_souls=vec3(0.);
uniform vec2 eye_target=vec2(.0);
uniform vec3 casket_source=vec3(.0);
uniform bool barefoot=false;
uniform float stumble=0.;
uniform float crouch=0.;
void vertex() {
	if(stumble>0.) {
		float part=floor(COLOR.g*16.+.5);
		if(part<1.5 && VERTEX.y<1.02) {
			float u=stumble;
			float free_edge=1.-smoothstep(.08,1.02,VERTEX.y);
			float lift=smoothstep(.035,.26,u);
			float drag=smoothstep(.61,.824,u);
			float fall=smoothstep(.69,.97,u);
			float theta=atan(VERTEX.z,VERTEX.x);
			float fold=sin(5.*theta+VERTEX.y*3.+u*4.)+.48*sin(9.*theta-5.*u);
			float loose=lift*free_edge;
			// The knees push the front panel out while the back pleats stack.
			float knee=1.-smoothstep(.05,.62,abs(VERTEX.y-.41));
			VERTEX.y+=crouch*free_edge*.246;
			VERTEX.xz+=vec2(.118,.28)*crouch*knee;
			VERTEX.z+=crouch*.029*sin(VERTEX.y*27.+theta)*free_edge;
			vec3 gravity=transpose(mat3(MODEL_MATRIX))*vec3(0.,-1.,0.);
			gravity=normalize(gravity);
			// Gather at the knees, then let the scalloped edge trail the hips.
			VERTEX.xz*=1.+loose*(.055*fold-.07+.128*drag);
			VERTEX.y+=loose*(.31+.039*fold+.062*cos(theta-5.*u)+.068*drag+.095*sin(3.14159*smoothstep(.246,.478,u)));
			VERTEX.x+=loose*free_edge*(.037*sin(13.*u)-.145*drag+.099*fall);
			VERTEX.z-=loose*free_edge*(.016+.066*drag);
			VERTEX+=gravity*(loose*free_edge*.257*drag);
		}
	}
	model_pt=VERTEX;
	world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float band(float x,float s){
	return exp2(-x*x/max(.000001,s*s));
}
// Variation along combed strands. Derivatives attenuate groups smaller
// than a pixel so the parting stays calm even in the overhead camera.
float comb(float t){
	float blur=fwidth(t);
	float a=fract(sin(floor(t)*41.817)*18162.625);
	float b=fract(sin((floor(t)+1.)*41.817)*18162.625);
	return (mix(a,b,smoothstep(.0,1.,fract(t)))-.5)*(1.-smoothstep(.32,.96,blur));
}
// Interlaced plum blossoms woven into the original silk. Fade to a
// continuous sheen at sub-pixel scale, especially in the 45 degree view.
float damask(vec2 st){
	vec2 fw=fwidth(st);
	float read=1.-smoothstep(.14,.47,max(fw.x,fw.y));
	st.y*=1.09;
	st.x+=.5*mod(floor(st.y),2.);
	vec2 cell=fract(st)-.5;
	float a=atan(cell.y,cell.x+.000001);
	float r=length(cell);
	float petal=cos(a*6.);
	float contour=r-.36-.055*petal;
	float fillet=r-.22-.047*petal;
	float dt=clamp(.018+.38*length(fw),.018,.21);
	float thread=band(contour,dt)+.77*band(fillet,dt*.72)+band(r-.069,dt*.72);
	return (thread-.34)*read;
}
// Perturb a surface in the current deformed frame. Handedness follows the
// actual screen derivatives, including both sides of each hanging cuff.
vec3 emboss(vec3 p,vec3 n,float h){
	vec3 dx=dFdx(p),dy=dFdy(p);
	vec3 r=cross(dy,n),s=cross(n,dx);
	float det=dot(dx,r);
	vec3 g=(r*dFdx(h)+s*dFdy(h))/max(.000000001,abs(det));
	return normalize(n-sign(det)*g*min(1.,.52/max(.001,length(g))));
}
float island(float kind,float label){
	return 1.-step(.42,abs(kind-label));
}
void fragment(){
	vec3 pigment=texture(cloth,UV).rgb;
	if(lids>.001)pigment=eyelids(pigment,UV,lids);
	vec3 crisp=texture(cloth,UV,-.74).rgb;
	float kind=floor(COLOR.g*16.+.5);
	float tall=COLOR.b*2.016;
	float arm=island(kind,11.);
	float shoe=island(kind,12.);
	float weave=island(kind,0.)+arm+shoe;
	float skirt=island(kind,1.);
	float face=island(kind,2.);
	float iris=island(kind,3.);
	float hair=island(kind,4.);
	float flower=island(kind,5.);
	float ornament=island(kind,6.);
	float lips=island(kind,7.);
	float hands=island(kind,8.);
	float veil=island(kind,9.);
	float skin=clamp(face+hands,0.,1.);
	// Replaced with individually articulated hairpins and brass links.
	if(flower+ornament>.5 || (barefoot && shoe>.5))discard;
	float sleeve=COLOR.b*arm;
	float ridge=COLOR.a;
	tall=mix(tall,UV2.y*2.,arm);
	tall=mix(tall,1.61,hands);
	tall=mix(tall,COLOR.b*.18,shoe);
	float fingertip=COLOR.b;
	float cuticle=smoothstep(.099,.414,.59-pigment.r)*smoothstep(.204,.538,fingertip);
	float dorsal=smoothstep(.48,.934,COLOR.a)*smoothstep(.282,.612,fingertip);
	float lacquer=max(smoothstep(.626,.806,fingertip),max(cuticle,dorsal))*hands;
	float seamless=weave+skirt;
	float satin=seamless+veil;
	float visible=clamp(COLOR.r,.13,1.);
	float occlusion=.24+.76*pow(visible,1.4);
	occlusion=mix(occlusion,.594+.406*visible,skin+iris+lips);
	// The front skirt carries a second UV set measured on the sculpt. It
	// reprojects only the woven red lily from the approved painted design.
	// Remove broad baked folds; preserve the filaments and the red hems.
	vec2 panel=vec2((UV2.x-.5)*(1.+.44*arm),UV2.y*2.);
	vec2 swatch=(vec2(599.,1289.)+panel*vec2(607.,-652.))/vec2(1199.,1312.);
	// Along the bottom fold the painted hem sits higher than the
	// sculpted hem. Remap its arc and stop before the shoes.
	swatch.y-=.037*(1.-smoothstep(.082,.528,panel.y));
	swatch.y=min(swatch.y,.9065);
	float left_edge=-.329+.166*panel.y;
	float loom=skirt*(1.-smoothstep(.327,.377,UV.x));
	loom*=smoothstep(left_edge,left_edge+.038,panel.x)*(1.-smoothstep(-left_edge-.069,-left_edge-.008,panel.x));
	loom*=smoothstep(.052,.093,panel.y)*(1.-smoothstep(.949,1.097,panel.y));
	// Use the same rest-space panel on the cropped sleeve folds. Their
	// dark seams perturb the normal under the moving light. The cloth
	// between the seams keeps the surface response of the whole coat.
	float span=abs(panel.x);
	float armhole=arm*smoothstep(.126,.157,span)*(1.-smoothstep(.304,.357,span));
	armhole*=smoothstep(1.524-.693*(span-.153),1.546-.693*(span-.153),panel.y);
	armhole*=1.-smoothstep(1.632,1.654,panel.y);
	float cuff=arm*smoothstep(.3,.34,span)*(1.-smoothstep(.514,.564,span));
	cuff*=smoothstep(.892,1.175,panel.y)*(1.-smoothstep(1.618,1.643,panel.y));
	float drop_in=panel.y-1.547;
	float grip=span-.145;
	float set_in=armhole*(band(drop_in-.53*grip+.011,.006)+.64*band(drop_in+.15*grip+.004,.008));
	float gather=arm*band(panel.y-1.619,.067)*band(span-.331,.059);
	float pull=span-.307+.061*sin((panel.y-1.61)*9.)*(span-.316)+.23*(panel.y-1.609);
	float pucker=gather*(band(pull-.015,.0052)-band(pull-.025,.008)+.7*band(pull-.041,.009));
	// Mirrored cuffs are independent. Keep the smoke pattern on her left.
	vec2 doublet=(vec2(599.5,1287.5)+panel*vec2(631.,-632.))/vec2(1199.,1312.);
	doublet.x+=(panel.x<.0?.004:-.004)*armhole;
	swatch=mix(swatch,doublet,arm);
	vec3 woven=texture(stitchwork,swatch,-.38).rgb;
	vec3 tone=textureLod(stitchwork,swatch,3.04).rgb;
	float compensate=clamp(pow(.171/max(.013,tone.r),.776),.473,4.11);
	woven*=mix(1.,compensate,.7);
	float pressed=clamp((textureLod(stitchwork,swatch,1.87).r*1.87-tone.r)*1.26,-.36,.86);
	float relief_detail=clamp(woven.r-.72*tone.r,-.27,.461);
	vec3 gleam=texture(stitchwork,swatch,-.89).rgb;
	pigment=mix(pigment,woven*vec3(1.098,.92,.879),loom);
	crisp=mix(crisp,gleam*mix(1.,compensate,.7),loom);
	vec3 cloth_fold=max(vec3(.003),texture(stitchwork,swatch,.98).rgb*mix(1.,compensate,.224));
	float fine_weave=clamp(.50+1.65*(woven.r-tone.r),.23,1.);
	pigment=mix(pigment,cloth_fold*vec3(.868,.91,1.),.763*armhole);
	crisp=mix(crisp,cloth_fold,armhole);
	pigment=mix(pigment,pigment*(.721+.583*fine_weave),cuff);
	float lining=smoothstep(.285,.635,pigment.g)*satin;
	// The gold thread follows the painted calligraphy and the spider lily.
	float gilded=smoothstep(.037,.186,pigment.g-pigment.b*.76)*smoothstep(.09,.37,pigment.r);
	float thread=gilded*seamless*(1.-lining)*(1.-.59*armhole)*(1.-.492*arm);
	float flower_silk=skirt*(1.-smoothstep(.48,.79,tall))*smoothstep(.271,.675,pigment.r)*(1.-smoothstep(.09,.23,pigment.g));
	flower_silk*=1.-.66*loom;
	float low=1.-smoothstep(1.286,1.423,tall);
	// Five satin stitches in each of the toe flowers.
	float toe=(COLOR.a-.5)*.12;
	float row=step(.042,tall);
	vec2 bud=vec2(fract(toe/.026+.5+.5*row)-.5,(tall-.032-.015*row)*44.);
	float petal=cos(5.*atan(bud.y,bud.x+.00001));
	float rosette=band(length(bud)-.144-.111*petal,.069)+.79*band(length(bud),.077);
	float toe_knot=shoe*rosette*(1.-smoothstep(.029,.041,abs(toe)))*(1.-smoothstep(.058,.087,tall));
	toe_knot*=1.-smoothstep(.008,.035,fwidth(toe)+fwidth(tall));
	float fold_w=skirt*low*smoothstep(.052,.136,tall);
	float turn=mix((COLOR.a-.5)*PI,PI,arm);
	float heading=turn*19.+.66*sin(turn*5.17)+.31*sin(tall*3.3+turn*2.31);
	float axis=heading+.23*sin(3.*heading+.7);
	float pleat=.72*cos(axis)+.18*cos(2.*axis-.55)+.10*cos(3.*axis+.41);
	float dx=abs(dFdx(heading))+abs(dFdy(heading));
	pleat*=1.-smoothstep(.49,2.42,dx);
	float fold=.5+.5*pleat;
	float delicate=damask(UV*59.+.028*sin(UV.yx*36.));
	float tiny=sin(dot(UV,vec2(1.,.97))*3857.)*(1.-smoothstep(.00045,.00159,length(fwidth(UV))));
	float relief=.72*pigment.r+.23*pigment.g;
	// Two crossed strands over the obi. Angle and height are measured
	// before skinning so the thread does not slip when she bows.
	float crossing=turn*5.46;
	float belt_w=seamless*(1.-sleeve)*(1.-smoothstep(1.23,1.53,abs(turn)));
	float waist=tall-1.411-.0022*cos(4.*turn);
	float belt=belt_w*(1.-smoothstep(.032,.041,abs(waist)));
	float cord1=band(waist+.0119*sin(crossing),.00375);
	float cord2=band(waist-.0119*sin(crossing),.00375);
	float string=belt*max(cord1,cord2);
	float fine=belt*(band(abs(waist)-.023,.00168)+.52*band(abs(waist)-.031,.0012));
	float knot_shade=belt*band(abs(waist)-.011,.012);
	// Pale double border woven through the cascading folds at the back.
	float drop=abs(COLOR.a-.5)*.58;
	float depth=tall-1.047-.222*pow(drop/.233,2.24);
	float selvedge=veil*(1.-smoothstep(1.37,1.52,tall));
	float filigree=selvedge*(.63*band(depth-.028,.0027)+.38*band(depth-.061,.0022)+.33*band(depth-.044-.009*cos(151.*drop),.0034));
	float raised=(.000385*delicate+.000046*tiny+.00112*relief)*(satin-lining);
	raised+=.00247*loom*relief_detail;
	raised+=armhole*.00536*pressed-.00186*set_in+.0041*pucker+.00069*cuff*fine_weave+.0016*toe_knot;
	raised+=.00246*thread+.00178*flower_silk+.00589*pleat*fold_w;
	raised+=veil*(.00017*sin(tall*37.+turn*28.)+.00006*delicate);
	raised+=.0049*string+.0014*fine+.0016*filigree;
	float scale=length(MODEL_MATRIX[1].xyz);
	float distance_read=1.-smoothstep(1.12,2.51,scale);
	vec3 n0=normalize(NORMAL);
	vec3 n=emboss(VERTEX,n0,raised*scale);
	NORMAL=n;
	vec3 world=normalize((INV_VIEW_MATRIX*vec4(n,0.)).xyz);
	float rim=pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),2.64);
	float sky=smoothstep(-.62,.81,world.y);
	float back=smoothstep(.0,.92,dot(n,normalize(vec3(-.71,.54,-.455))));
	float window=clamp(dot(n,normalize(vec3(.37,.48,.795))),.0,1.);
	float cool=smoothstep(-.08,.84,dot(n,normalize(vec3(-.69,.339,.643))));
	pigment+=clamp((crisp-pigment)*(.43+.32*skin),-.046,.058);
	vec3 c=max(vec3(.0007),pigment);
	// Crimson damask, wine shadows. The thinner veil receives a darker
	// lining, antique-gold thread and a narrow translucent edge.
	c*=mix(vec3(1.),vec3(1.547,1.311,1.176),seamless);
	c*=1.-.247*set_in+.123*pucker;
	c*=1.+cuff*.173+armhole*.047;
	c*=mix(vec3(1.),vec3(.688,.393,.377),veil);
	c*=1.+delicate*(.171*seamless+.098*veil)+(.034*tiny)*satin;
	c*=mix(1.,.59+.63*fold+.222*fold*fold,fold_w*(1.-.36*loom));
	c*=mix(1.,.46+.89*ridge,sleeve);
	c*=mix(vec3(1.),vec3(.629,.672,.719),lining);
	c=mix(c,c*vec3(1.25,1.29,1.04)+vec3(.133,.055,.009),thread);
	c+=vec3(.135,.016,.004)*flower_silk;
	c*=1.-.411*knot_shade;
	c*=1.-.283*shoe;
	c=mix(c,vec3(.861,.388,.232),clamp(toe_knot,.0,1.));
	c=mix(c,vec3(.339,.009,.013)*(1.+.19*cos(crossing*3.)),string);
	c=mix(c,vec3(.75,.191,.024),.325*fine+.495*filigree);
	thread+=.32*fine+.51*filigree;
	c=mix(c,c*vec3(1.128,1.296,1.328),skin);
	c=mix(c,vec3(.422,.0064,.0081)*(.86+.42*window),lacquer);
	c=mix(c,c*vec3(.86,.92,1.054)*.27,hair);
	c=mix(c,c*vec3(.81,.46,.27),flower);
	c=mix(c,c*vec3(1.16,.89,.574),ornament);
	c=mix(c,c*vec3(1.24,.124,.167),lips);
	c*=mix(1.,lightness,.65);
	// Preserve the original eyeshadow and eyelid shape. The lid closes
	// over the glint, even when seeking backwards at a different frame rate.
	vec2 eye_u=vec2(.697,-.717);
	vec2 eye_v=vec2(-eye_u.y,eye_u.x);
	vec2 px=UV*1536.-vec2(947.8,280.55);
	vec2 seat=vec2(abs(dot(px,eye_u))-16.41,dot(px,eye_v));
	vec2 near=vec2(seat.x+1.18,seat.y-.286);
	float wet=band(length(near*vec2(1.,1.31)),2.45)*(1.-smoothstep(.0,.72,lids))*face;
	float spot=band(length((near-vec2(sign(dot(px,eye_u))*(-.69),-.786))*vec2(1.,1.17)),.56);
	// Red at the eyelid and lip stays local. Keep the bridge of the
	// nose and cheekbone pale and allow shadow to fall under the chin.
	vec2 face_uv=vec2(dot(px,eye_u),dot(px,eye_v));
	float ox=abs(face_uv.x+.23);
	float oy=face_uv.y;
	float rouge=face*band(ox-16.2,11.17)*band(oy+.217*(ox-16.2),5.27);
	float lidline=rouge*band(oy+2.12+.162*(ox-16.2),.957)*band(ox-17.4,8.89)*(1.-lids);
	float undereye=face*band(ox-16.56,7.39)*band(oy-3.72+.113*(ox-16.56),1.68);
	float hollow=face*band(ox-3.02,1.36)*band(oy-14.41,.931);
	float pearl_line=face*band(ox,.934)*band(oy-6.23,6.19);
	float pallor=face*(.36*band(ox,21.)*band(oy+8.,15.)+.33*band(ox-12.46,5.75)*band(oy-10.3,6.));
	float red_lip=face*band(ox,7.96)*band(oy-23.7,4.83)*smoothstep(.063,.174,c.r-1.45*c.g);
	float lip_ink=clamp(lips+red_lip*1.74,.0,1.);
	// Painted brows, a narrow lacquer lip and the warm reflection
	// under the lower lid stay in the rig's original island.
	float brow=face*band(ox-17.4,8.2)*band(oy+10.85+.139*(ox-16.)-.016*(ox-16.)*(ox-16.),.929);
	float hairline=face*band(ox,24.)*smoothstep(14.4,24.,-oy);
	float tear=face*band(ox-18.4,6.16)*band(oy-4.26+.209*(ox-16.1),.632);
	float cheek=face*band(ox-13.41,8.23)*band(oy-10.74+.245*(ox-14.),4.26);
	float side_nose=face*band(ox-3.5,1.96)*band(oy-11.71,2.396);
	float philtrum=face*band(ox,2.04)*band(oy-17.21,2.75);
	float china_chin=face*band(ox,5.11)*band(oy-31.77,2.91);
	float throat=face*band(ox,19.)*smoothstep(34.9,37.4,oy)*(1.-smoothstep(38.,45.7,oy));
	c*=1.+pallor*vec3(.27,.452,.448);
	c*=1.-rouge*vec3(.078,.391,.362);
	c*=1.-.646*lidline-.31*undereye-.584*hollow;
	c*=1.-.496*brow-.478*hairline-.293*throat-.234*philtrum;
	c*=1.-side_nose*vec3(.081,.46,.435);
	c*=1.+face*vec3(.035,.027,.033)+cheek*vec3(.124,.203,.263);
	c=mix(c,c*vec3(.91,.156,.247),lip_ink);
	float porcelain=skin*(.87+.13*window);
	// A cool toplight, occluded warm bounce and the actual directional
	// shadows from the canopy all have different ranges.
	vec3 fill=mix(vec3(.094,.062,.095),vec3(.201,.254,.387),sky);
	fill+=vec3(.326,.253,.279)*window*window;
	fill+=vec3(.102,.126,.205)*cool;
	fill+=vec3(.221,.17,.132)*porcelain;
	vec3 col=c*fill*occlusion;
	col+=vec3(.078,.105,.165)*rim*(.47+.89*cool)*sky;
	col+=vec3(.741,.337,.131)*rim*back*(.12+.39*thread+.126*veil+.44*ornament);
	col+=c*vec3(.354,.194,.094)*(thread+.68*flower_silk)*(.48+.52*window);
	// Curved, parted locks. Follow the comb direction over the forehead.
	vec2 top=COLOR.ba;
	float mid=top.x-.5+.0049*sin(12.7*top.y);
	float xx=abs(mid);
	float arch=top.y+2.23*xx*xx-.71*xx+.036*sin(13.*mid+top.y*1.81)+.0083*sin(29.*mid+top.y*8.21);
	float wx=xx*3.71+arch*.3;
	float clumps=comb(arch*18.14+wx);
	float fibre=comb(arch*138.+1.31*sin(wx*2.1))+.68*comb(arch*261.+.51*sin(21.*arch));
	float streaks=comb(arch*49.81-wx*2.317);
	float sheen=clamp(.599+.21*clumps+.28*streaks+.793*fibre,.122,1.41);
	float arc=n.y-.337-.157*sin(xx*11.+.67)+.034*streaks+.049*clumps;
	float gloss=band(arc,.144)+.21*band(arc+.169,.236);
	float part=band(mid,.0029)*smoothstep(.28,.52,top.y);
	float path=sin(arch*38.+2.7*mid+.67*sin(arch*15.));
	float tuft=band(arc+.042+.17*path+.093*sin(mid*14.7),.118);
	float lustre=(.88+.46*path+.82*streaks+.68*fibre)*tuft;
	col*=1.-hair*.582;
	col+=hair*(vec3(.023,.025,.031)*gloss*(.73+.64*window)+vec3(.004,.004,.007))*sheen*visible;
	col+=hair*vec3(.009,.007,.009)*band(arc-.045,.062)*pow(sheen,2.2);
	col+=vec3(.016,.011,.016)*hair*part;
	col+=hair*vec3(.022,.017,.021)*max(.0,lustre)*visible;
	col*=1.-hair*band(mid,.0091)*.23;
	col+=vec3(.068,.006,.004)*wet+vec3(.43,.38,.31)*spot*wet;
	if(iris>.5){
		vec2 coord=(COLOR.ba-.5)*vec2(50.,52.);
		coord+=vec2(.0,1.712)-eye_target;
		float r=length(coord);
		float limbus=1.-smoothstep(7.73,8.93,r);
		float light=band(length(coord-vec2(-2.78,1.65)),.956);
		float lower=smoothstep(-.15,4.76,-coord.y);
		vec3 paint=vec3(.031,.006,.009);
		paint+=vec3(.239,.042,.014)*band(r-5.386,1.668)*(.16+.84*lower);
		paint=mix(paint,vec3(.011,.004,.008),1.-smoothstep(3.42,4.16,r));
		vec3 white=vec3(.346,.218,.222)*(.51+.387*lower)*(1.-.56*smoothstep(6.,17.,r));
		paint+=vec3(.156,.016,.008)*band(r-5.09,.358)*lower;
		paint+=vec3(.086,.033,.023)*band(r-5.6,1.38)*(.5+.5*cos(atan(coord.y,coord.x+.001)*19.4))*lower;
		col=mix(white,paint,limbus)+light*vec3(.921,.814,.696);
		col+=vec3(.234,.098,.031)*band(length(coord-vec2(2.122,-3.849)),.647);
		col*=1.-smoothstep(.59,.983,lids);
		c*=.051;
	}
	// At gameplay distance the micro-embroidery mips away. Retain the
	// broad silk lobes, cool skylight and heat on the edge of the hem.
	float silver=pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),1.61);
	float pool=pow(max(.0,dot(n,normalize(vec3(-.479,.63,.645)))),5.);
	float slash=pow(max(.0,dot(n,normalize(vec3(.476,.41,.777)))),11.);
	float lip=clamp(silver*(.29+.79*cool)*(.62+.55*sky),.0,1.);
	vec3 glimmer=vec3( .112,.142,.208)*lip;
	glimmer+=vec3(.132,.021,.009)*pool*visible+vec3(.068,.038,.032)*slash;
	glimmer+=c*(.224*veil+.071*seamless+.172*sleeve)*visible;
	glimmer+=vec3(.564,.219,.064)*(thread*.81+filigree*.727);
	col+=glimmer*distance_read*satin*occlusion;
	// A grazing warm light still reads on the covered shoulder and
	// the raised side of a silk fold while she turns under the canopy.
	float upper=smoothstep(.093,.824,world.y);
	float catch_light=pow(max(.0,dot(n,normalize(vec3(-.258,.732,.628)))),8.);
	col+=seamless*(1.-.67*lining)*visible*c*vec3(.315,.316,.184)*(.31+upper+.53*catch_light);
	col+=seamless*visible*vec3(.067,.032,.024)*(upper*.55+catch_light*.72+arm*.29*sky);
	col+=veil*c*visible*vec3(.356,.442,.294)*(.26+.68*upper+.7*catch_light);
	col+=c*vec3(.239,.172,.062)*thread;
	col+=toe_knot*vec3(.246,.098,.024);
	col+=vec3(.055,.027,.023)*skin*pow(window,11.);
	col+=hands*vec3(.04,.026,.031)*(1.-lacquer);
	col+=lacquer*(vec3(.22,.0004,.003)+vec3(.53,.297,.21)*pow(window,26.));
	col+=vec3(.043,.0,.0)*lip_ink;
	col+=face*vec3(.309,.108,.078)*lip_ink*band(oy-25.8,.515)*band(ox-.53,1.41);
	col+=vec3(.192,.218,.247)*pearl_line;
	col+=vec3(.172,.093,.076)*tear*(1.-.473*lids);
	col+=vec3(.127,.104,.109)*china_chin+vec3(.047,.057,.062)*cheek;
	col+=face*vec3(.113,.036,.014)*band(ox-13.11,5.02)*band(oy+4.384,.682)*(1.-lids);
	col+=face*vec3(.123,.058,.045)*band(ox-2.766,1.8)*band(oy-12.3,.73);
	col+=face*vec3(.126,.079,.056)*band(ox,1.28)*band(oy-15.2,1.94);
	col+=face*vec3(.14,.117,.119)*band(ox,1.47)*band(oy-11.612,.812);
	col+=vec3(.037,.002,.002)*rouge;
	col+=vec3(.057,.009,.004)*undereye*band(ox-15.67,3.2);
	// Light passing through the hem falls off fast in deep pleats.
	col+=veil*(vec3(.106,.017,.003)*rim+.048*c*sky)*visible;
	col+=vec3(.162,.046,.009)*filigree+vec3(.05,.003,.003)*string;
	float cloud=1.-smoothstep(.047,.742,tall);
	col+=uplight*cloud*cloud*(.041+c*.58)*(.61-.4*world.y);
	// One reflected flame, travelling with the opening in the box.
	vec3 place=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 wick=(casket_source-place)/max(.001,scale);
	float fire=clamp((dot(normalize(wick+vec3(.001)),world)+.22)*.817,.0,1.);
	col+=vec3(.374,.089,.018)*(.19+fire)*casket_light/(1.+6.9*dot(wick,wick));
	col+=vec3(.014,.204,.249)*(.19+fire)*soul_light/(1.+8.2*dot(wick,wick));
	if(lamp_a.w>.001)col+=reflected_light(place,n,thread)*(.71-.27*skin)*(1.-vanish);
	col+=accent*power*(rim*.387+.016)*(1.-skin*.61);
	// Blue reflection follows the folds and the two lines of veil trim.
	float charge=held_souls.x+.43*held_souls.y+.91*held_souls.z;
	col+=vec3(.015,.41,.49)*charge*(.39*rim+.32*filigree+.11*thread)*(1.-skin);
	col=mix(col,vec3(1.,.52,.34),impact*.71);
	if(vanish>.001){
		vec2 p=floor(UV*94.);
		float grain=fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));
		float wash=.51+.17*sin(UV.x*19.71+sin(13.*UV.y))+.13*sin(UV.y*31.+UV.x)+.35*(grain-.5);
		float border=wash-vanish*1.06;
		if(border<0.)discard;
		col=mix(col,accent*1.3+vec3(.43,.30,.19),1.-smoothstep(.0,.12,border));
	}
	grain_weight=clamp(satin-.89*lining,.0,1.);
	threads=clamp(thread*.84+ornament+.61*flower,.0,1.);
	pearl=skin;
	shade=occlusion;
	highlight=mix(vec3(.682,.667,.774),vec3(1.,.39,.246),satin);
	highlight=mix(highlight,vec3(1.52,.845,.321),threads);
	highlight*=1.-.66*hair;
	ALBEDO=c*occlusion*max(.0,1.-impact*.73);
	EMISSION=col;
	ROUGHNESS=.68-.27*threads-.17*satin;
}

void light(){
	float incidence=dot(NORMAL,LIGHT);
	float facing=clamp(.097+incidence,.0,1.);
	float direct=mix(facing,smoothstep(-.314,.92,incidence),pearl*.56);
	vec3 key=LIGHT_COLOR*(ATTENUATION/PI);
	DIFFUSE_LIGHT+=key*direct*(.813-.069*pearl);
	vec3 h=normalize(LIGHT+VIEW);
	float ndh=max(.0,dot(h,NORMAL));
	float satin=pow(ndh,20.)*.062+pow(ndh,71.)*.056;
	float metal=pow(ndh,46.)*.264+pow(ndh,142.)*.39;
	float polished=mix(.031*pow(ndh,17.),satin,grain_weight);
	polished=mix(polished,metal,threads);
	SPECULAR_LIGHT+=key*polished*highlight*shade*facing;
}
