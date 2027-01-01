shader_type spatial;
render_mode unshaded, cull_back, depth_prepass_alpha, blend_mix, fog_disabled;
// Volutes are sculpted into the silhouette, including the uphill curls facing
// the battle camera. Red stores baked visibility, green the curvature of each fold.
uniform sampler2D billow : repeat_enable, filter_linear_mipmap;
uniform float haze : hint_range(0.,1.)=.78;
uniform vec3 soot : source_color;
uniform vec3 dye : source_color;
uniform vec3 silk : source_color;
uniform vec3 thread : source_color;
uniform float style=1.;
instance uniform vec4 phase; // actor clock, wind-up, strike, reduce effects
instance uniform vec4 escort=vec4(0.); // parasol position, shade and presence
instance uniform vec4 flow; // filtered horizontal wake, speed, steering
varying vec3 local;
varying vec3 norm;
varying float drift;

void vertex() {
	vec3 p=VERTEX;
	local=p;
	float t=phase.x;
	float side=abs(p.x);
	float edge=smoothstep(.47,1.08,length(p.xz*vec2(.97,1.23)));
	float curl=smoothstep(.73,1.22,side+.56*max(0.,p.y));
	float wake=clamp(.12-.81*p.z-.44*p.y+.2*side,0.,1.);
	float trail=edge*wake;
	float breath=sin(2.*t+3.2*p.x+1.63*p.z);
	float ripple=sin(3.*t+4.1*p.z-2.1*p.x);
	drift=breath*.54+ripple*.46;
	// A stable contact patch, then a bank of rolling cloud and a free tip.
	p.y+=edge*(.03*breath+.018*ripple)+curl*(.069*ripple+.054*phase.y);
	p.y+=NORMAL.y*edge*(.012*ripple+.024*phase.y);
	p.xz*=1.+edge*(.024*drift+.046*phase.y+.087*phase.z);
	p.x+=.06*curl*breath-.08*flow.w*trail;
	p.y-=.048*curl*smoothstep(.148,.48,p.y);
	p.x+=.052*sign(p.x)*curl*smoothstep(.152,.46,p.y);
	p.xz-=flow.xy*(trail*.51+.22*curl);
	p.z-=trail*(.15*flow.z+.14*phase.z);
	// Keep the base off the action buttons at every camera angle.
	vec2 radius=style<1.5?vec2(.79,.785):(style<4.?vec2(.646,.65):vec2(.722,.753));
	p.xz*=radius;
	p.y*=style<1.5?.724:.793;
	VERTEX=p;
	norm=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment(){
	vec3 n=normalize(norm);
	vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
	float fresnel=1.-clamp(dot(n,eye),.0,1.);
	float rim=fresnel*fresnel;
	float sun=dot(n,vec3(-.52,.831,.195));
	float height=smoothstep(-.34,.225,local.y);
	float open=COLOR.r;
	float crest=smoothstep(.49,.96,COLOR.g);
	float valley=1.-smoothstep(.07,.47,COLOR.g);
	float shade=(.264*valley+.66*(1.-open))*(1.-.21*haze);
	float light=clamp(.207+.297*height+.34*sun+.026*drift+.152*crest-shade,.0,1.);
	light=mix(light,.51+.305*sun+.094*height+.052*crest-shade,haze*.445);
	float glint=smoothstep(.18,.92,sun)*crest;
	float fold=smoothstep(.57,.86,COLOR.g)*smoothstep(-.3,.82,sun);
	float rimlight=rim*(.16+.67*height)*open;
	vec3 col=mix(soot,dye,smoothstep(.0,.53,light));
	col=mix(col,silk,smoothstep(.421,.994,light));
	// Light reflected off the lower roll, and a fine warm edge along the fold.
	col+=dye*.057*open*(1.-height);
	col+=silk*(.21*rimlight+.054*glint+.017*open);
	col+=thread*(.037*rimlight+.07*glint+.048*fold)*(.56+height*.44);
	float center=1.-smoothstep(.21,.714,length(local.xz*vec2(.95,1.32)));
	float shadow=center*smoothstep(-.15,.121,local.y);
	col*=1.-(.49-.17*haze)*shadow;
	// The raised lip of a roll scatters the warm light in a narrow band.
	float bounce=smoothstep(.29,.73,open)*smoothstep(.56,.99,COLOR.g);
	col+=thread*.047*bounce*max(.0,.74-fresnel)*height;
	col*=.63+.37*open;
	float pulse=(.084*phase.y+.24*phase.z)*(1.-.7*phase.w);
	col+=thread*(.024+rimlight*.48+glint*.23)*pulse;
	if(escort.w>.01){
		vec2 rim2=abs(local.xz-escort.xy);
		float canopy=max(max(rim2.x,rim2.y),.7071*(rim2.x+rim2.y));
		float eclipse=1.-smoothstep(.327,.598,canopy);
		float light=1.-smoothstep(.0,.067,abs(canopy-.464));
		col*=1.-eclipse*escort.w*(.28+.39*escort.z);
		col+=thread*light*escort.z*.084*height;
	}
	// The convex top of the roll catches light. Only its evaporating lower
	// half and outside tips pick up the thin, moving strata in the fringe.
	float t=phase.x;
	vec2 wave=vec2(sin(t),cos(t));
	vec2 uv=vec2(local.x+.32*local.z,local.y*1.46-.71*local.z);
	vec2 st=uv*vec2(.62,.84)+wave*.058;
	float roll=texture(billow,st).r-.5;
	float silk_noise=texture(billow,st*1.87+vec2(roll*.49,roll*.27)+wave.yx*.14).r-.5;
	float wisps=roll*.68+silk_noise*.47;
	float dist=length(local.xz*vec2(.91,1.13));
	float outer=smoothstep(.46,1.07,dist+.15*wisps);
	float root=1.-smoothstep(.21,.68,dist);
	float under=1.-smoothstep(-.36,.017,local.y+.12*wisps);
	float scroll=crest*smoothstep(-.27,.16,local.y+.081)*(.59+.41*open);
	float tip=smoothstep(.817,1.22,abs(local.x)+.087*wisps);
	float thin=outer*.417+.93*under+.647*rim+.054*valley+.576*tip;
	thin-=(.35*scroll+.298*valley)*(1.-tip)+.57*root+.895*wisps;
	thin=clamp(thin+.102*outer+.12*flow.z*under+.085*phase.z-.109*phase.y,.0,1.);
	float body=1.-haze*thin;
	body*=1.-smoothstep(.19,.835,tip+.352*wisps)*smoothstep(.0,.71,haze);
	float feather=1.-smoothstep(.46,1.,fresnel+.14*wisps);
	float core=root*smoothstep(-.12,.045,local.y);
	// Occlude the back of each carved roll wherever it meets the seat.
	// Let the thin lower folds catch the background through their edges.
	float bank=1.-smoothstep(.5,.939,dist-.056*wisps);
	bank*=smoothstep(-.16,-.014,local.y+.089*wisps);
	bank*=1.-smoothstep(.31,.917,fresnel);
	float density=mix(body*mix(1.,feather,haze),1.,max(core,bank));
	col=mix(col,mix(dye,silk,.58+.22*sun),haze*(.042+.203*thin+.043*wisps));
	col+=silk*haze*(.103*wisps+.077*rimlight);
	ALBEDO=col;
	ALPHA=mix(density,1.,smoothstep(.791,.937,density));
}
