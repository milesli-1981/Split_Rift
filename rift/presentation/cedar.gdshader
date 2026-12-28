shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, diffuse_burley, specular_schlick_ggx;
instance uniform vec4 burial = vec4(0.0);
// Animation clock, blue intake, warm release and wind in the tied ends.
instance uniform vec4 vigil = vec4(0.);
// Only the three parts of the casket receive this light. Pins, strands
// and the procession also use cedar, but keep their own material response.
instance uniform float catch_fire=0.;
varying vec3 pattern;
varying float cut;
float random_wood(vec2 p){
	p=fract(p*vec2(.1031,.1039));
	p+=dot(p,p.yx+33.33);
	return fract((p.x+p.y)*p.x);
}
float field(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(random_wood(i),random_wood(i+vec2(1,0)),f.x),
	           mix(random_wood(i+vec2(0,1)),random_wood(i+vec2(1,1)),f.x),f.y);
}
void vertex() {
	pattern=VERTEX;
	cut=UV.x;
	if(burial.w>0.5){
		float v=clamp(VERTEX.y,0.,1.);
		VERTEX.xz+=sin(v*PI)*vec2(burial.z,burial.y);
	}else if(UV.x>=11.5){
		float float_up=smoothstep(.21,.94,vigil.y);
		VERTEX.z-=.141*(1.-float_up);
		VERTEX.x+=.009*sin(vigil.x*5.8-8.6*VERTEX.y)*float_up;
		VERTEX.y+=.021*cos(vigil.x*4.36)*float_up;
	}else if(abs(UV.x-9.)<.4 && UV.y>.0){
		float d=UV.y*UV.y;
		float phase=vigil.x*5.61-3.7*UV.y+sign(VERTEX.x)*.76;
		VERTEX.x+=d*(.061*sin(phase)+.135*vigil.w);
		VERTEX.z+=d*(.072*cos(phase)+.055*vigil.y);
		VERTEX.y-=.059*d;
	}
}
void fragment(){
	vec3 n=normalize(NORMAL);
	vec3 c=COLOR.rgb;
	float edge=pow(1.-clamp(abs(dot(n,VIEW)),.0,1.),3.);
	float glint=max(.0,dot(n,normalize(vec3(-.57,.71,.483))));
	float depth=clamp(n.z,.0,1.);
	float spark=burial.x;
	float mat=floor(cut+.5);
	vec3 blue=vec3(.067,1.107,1.026);
	ROUGHNESS=.56;
	METALLIC=.04;
	vec3 light=c*.17;
	if(abs(mat-2.)<.1){
		// Continuous grain across the lid and the end of the stock.
		float u=pattern.x+pattern.z*.67;
		vec2 mm=vec2(u,pattern.y-.075*pattern.z);
		float swirl=field(mm*vec2(7.,5.));
		float x=31.*u+swirl*.78+sin(pattern.y*9.1+u*17.)*.29;
		float g=field(vec2(x,pattern.y*2.21));
		float k=sin(x*4.83+g*11.)*.5+.5;
		float line=mix(.5,pow(k,5.),1.-smoothstep(.054,.28,fwidth(x)));
		float pore=field(vec2(x*9.,pattern.y*31.));
		c*=vec3(.68,.58,.46)*(.56+g*.69-line*.43+.26*pore);
		c*=vec3(.79,.73,.74);
		ROUGHNESS=.54+pore*.22;
		light=c*(.19+spark*.12)+vec3(.075,.025,.008)*edge;
	} else if(abs(mat-1.)<.1) {
		float age=field(pattern.xy*49.+11.*pattern.z);
		c*=.54+.44*age;
		ROUGHNESS=.32+.18*age;
		METALLIC=.67;
		light=c*(.14+.483*edge+.56*glint+.145*depth+spark*.16);
		light+=vec3(.761,.46,.158)*(pow(glint,12.)+.23*pow(depth,18.));
	} else if(abs(mat-4.)<.1) {
		float pulse=field(vec2(pattern.x*22.,pattern.y*5.-burial.y*4.));
		float rib=abs(pattern.x+.039*sin(13.*pattern.y+3.*pulse));
		// One narrow slit preserves the depth and wood lip.
		float niche=1.-smoothstep(.074,.153,abs(pattern.x)+.014*pulse);
		float edge_y=smoothstep(-.437,-.308,pattern.y)*(1.-smoothstep(.331,.492,pattern.y));
		vec3 breath=vec3(.492,.052,.014)*(.27+niche)+vec3(1.47,.836,.423)*exp(-rib*39.);
		light=breath*spark*(pulse*1.377+.105)*(.13+.87*niche*edge_y);
		float v=pattern.y;
		float curl=.063*sin(11.*v+vigil.x*4.1+.62*sin(22.*v-vigil.x*3.5));
		float vein=exp(-72.*abs(pattern.x+curl));
		float echo=exp(-41.*abs(pattern.x-.075*sin(v*14.-vigil.x*2.21+.417)));
		light+=blue*vigil.y*(.031+.126*pulse+.42*vein+.235*echo)*niche*edge_y;
	} else if(abs(mat-6.)<.1){
		light=c*.13+spark*vec3(1.,.202,.026)*.57;
	}
	if(abs(mat-7.)<.1){
		light=c*(.129+.582*glint)+vec3(.19,.043,.018)*edge;
		ROUGHNESS=.434;
	}
	if(abs(mat-8.)<.1){
		float sweep=.43+.42*cos(pattern.y*7.-vigil.x*3.31);
		light=blue*(.15+.19*sweep+vigil.y*.82)*(1.-vigil.z)+vec3(1.8,.57,.045)*vigil.z;
		c*=.29;
	} else if(abs(mat-9.)<.1) {
		light=c*(.33+.31*glint)+vec3(.24,.023,.005)*edge;
		ROUGHNESS=.79;
	} else if(abs(mat-10.)<.1) {
		float stain=field(pattern.xy*vec2(134.,69.));
		c*=.78+.19*stain;
		light=c*(.62+.24*edge)+blue*.32*vigil.y;
		ROUGHNESS=.93;
	} else if(abs(mat-11.)<.1) {
		c*=vec3(.75,.35,.49);
		light=c*.24+vec3(.82,.07,.012)*vigil.z;
		ROUGHNESS=.91;
	} else if(abs(mat-12.)<.1) {
		c*=vec3(.56,.88,.97);
		light=c*(.31+.43*glint)+blue*(.15+.53*edge);
		ROUGHNESS=.47;
	} else if(abs(mat-13.)<.1) {
		light=c*.64;
		METALLIC=.0;
	} else if(abs(mat-14.)<.1){
		light=c*.6+blue*edge*.09;
	}
	if(burial.w>.5){
		light+=vec3(.163,.008,.006)*(.5+glint+.53*edge);
		ROUGHNESS=.67;
	}
	if(burial.w<.5 && burial.z>0. && burial.z<=1.) {
		float catchlight=exp(-4.8*length(pattern.xy-vec2(.0,.127)));
		float band=abs(mat-1.)<.1 ? 1.12 : .12;
		light+=vec3(.107,.721,.706)*burial.z*band*(.82*catchlight+.33*edge);
	}
	if(catch_fire>.001){
		// The cool wick lights the recess and the edges of the two long
		// cheeks. Keep the wood grain visible below the moving gleam.
		float seam=exp(-30.*abs(pattern.z-.068));
		float bevel=smoothstep(.118,.208,abs(pattern.x));
		float window=1.-smoothstep(.312,.533,abs(pattern.y-.024));
		float flicker=.87+.08*sin(vigil.x*8.2+pattern.y*9.)+.05*cos(vigil.x*4.4-pattern.y*15.);
		float streak=exp(-7.*abs(pattern.y-.29+.43*vigil.y));
		float glow=(.13+.36*edge+.29*seam)*(.44+.56*bevel);
		if(mat==4.)glow+=window*(.54+.27*streak);
		if(mat==1. || mat==8.)glow+=(.24+.61*streak+.35*glint);
		if(mat==12.)glow+=.43;
		light+=vec3(.043,.751,.836)*catch_fire*glow*flicker;
	}
	// The hairpin and earrings catch a soft reflection from the canopy.
	if(burial.z>1.5 && burial.w<.5) {
		float glimmer=pow(clamp(dot(n,normalize(vec3(-.27,.46,.846))),.0,1.),23.);
		if(abs(mat-7.)<.1){
			float under=pow(glint,.76);
			light+=c*vec3(.201,.215,.267)*(.693+.618*depth);
			light+=vec3(.36,.169,.074)*(.124*under+.844*glimmer);
		} else if(abs(mat-1.)<.1){
			light+=c*.187+vec3(.647,.384,.149)*glimmer;
		} else if(abs(mat-6.)<.1){
			light+=vec3(.012,.009,.012)*(.394+glimmer);
		}
	}
	ALBEDO=c*.84;
	EMISSION=light;
}
void light(){
	float facing=max(.0,dot(NORMAL,LIGHT));
	float speck=pow(max(.0,dot(normalize(LIGHT+VIEW),NORMAL)),47.);
	vec3 sun=LIGHT_COLOR*ATTENUATION/PI;
	DIFFUSE_LIGHT+=sun*(.125+.73*facing);
	SPECULAR_LIGHT+=sun*speck*vec3(.48,.32,.13)*mix(.048,1.12,METALLIC)*facing;
}
