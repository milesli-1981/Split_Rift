shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://rift/presentation/moon_motion.gdshaderinc"
#include "res://rift/presentation/moon_form.gdshaderinc"

uniform sampler2D pelt : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

// Local coordinates of the almond run from inner to outer corner. The
// sliver of light moves with the gaze; blink and strike share one clock.
vec3 eye(vec2 uv,float side,float pulse,float small){
	float u=uv.x;
	float h=uv.y;
	vec2 a=vec2((u-.49)*1.48,h-.457);
	a.x+=side*(.091*sin(moon.x*2.47)+.13*(pose.x-pose.y));
	float spot=1.-smoothstep(.11,.73,length(a));
	float iris=1.-smoothstep(.49,.71,length(a));
	float pupil=1.-smoothstep(.041,.11,length(a*vec2(1.,.21)));
	float shine=1.-smoothstep(.03,.157,length(a-vec2(.125*side,-.183)));
	float sky=.37+.63*smoothstep(.08,.53,h);
	vec3 ice=mix(vec3(.023,.162,.281),vec3(.42,1.06,1.39),spot+.24*pulse);
	ice*=sky*(1.-.91*pupil*(1.-.81*small));
	vec3 color=mix(vec3(.011,.028,.051),ice,iris);
	color+=vec3(1.31,1.63,1.72)*shine;
	return color*(.87+small*1.16+.47*pulse);
}

void fragment(){
	float k=round(strand.x);
	vec3 n=normalize(NORMAL);
	if(n.z<0.)n=-n;
	vec2 p=vec2(711.,410.)+vec2(482.,-482.)*rest.xy;
	float small=smoothstep(.004,.015,max(fwidth(rest.x),fwidth(rest.y)));
	float facing=dot(n,normalize(vec3(.32,.88,.53)));
	float light=smoothstep(-.48,.9,facing);
	float grazing=pow(clamp(1.-n.z,.0,1.),2.25);
	float pulse=clamp(.53*pose.x+.52*moon.y,.0,1.);
	float edge=clamp(.28+.54*n.y+.36*n.x,.0,1.);
	vec3 rim=vec3(.19,.344,.474)*grazing*(.14+.84*edge)*(.64+.47*pulse);
	vec3 paint=texture(pelt,UV2).rgb;
	vec3 fog=vec3(.043,.07,.117);
	vec3 undercoat=vec3(.126,.163,.229);
	vec3 silver=vec3(.782,.842,.961);
	vec3 matte=vec3(.0);
	if(k<=4.){
		// Reserve the darkest value for the space beneath the chin.
		// Shoulders turn through the key rather than retaining baked glare.
		float base=dot(paint,vec3(.26,.65,.09));
		float soft=smoothstep(.011,.155,base);
		vec3 shade=mix(fog,undercoat,.45+.46*light);
		matte=mix(shade,paint,soft);
		vec3 brush=mix(fog,dye,clamp(.34+.72*light,.0,1.));
		matte=mix(matte,brush,(k==1.||k==2.)?.29:.144);
		matte*=mix(vec3(.44,.528,.733),vec3(1.15,1.15,1.21),light);
		vec3 throat=rest-joint(549.,277.,157.);
		float occlusion=1.-smoothstep(.23,1.08,length(throat*vec3(3.9,4.43,4.41)));
		matte=mix(matte,mix(fog*.61,shade,.52),occlusion);
		if(k==2.)matte*=.67;
		if(k==1.)matte*=.93+.12*smoothstep(.06,.38,strand.y);
		if(k==3.)matte*=.87;
		float filaments=fur_grain(p,k);
		matte*=(1.+.56*filaments);
		matte+=rim*(.37+.94*soft);
	}else if(k==5.){
		float side=p.x<550.?-1.:1.;
		float muzzle=smoothstep(242.,312.,p.y);
		float depth=rest.z*482.;
		float front=smoothstep(174.,242.+77.*muzzle,depth);
		// Pull pigment away from the eyes, nose and forehead mark. They
		// have their own relief and must not leave a second imprint.
		vec2 q=p;
		float eyelid=length((p-(side<0.?vec2(531.,242.):vec2(574.,242.)))/vec2(21.,15.));
		q.y-=18.*(1.-smoothstep(.58,1.14,eyelid));
		q.y=min(q.y,298.);
		vec3 white=texture(pelt,q/vec2(1536.,1024.)).rgb;
		float mark=1.-smoothstep(3.8,10.,abs(q.x-558.-.076*(q.y-219.)));
		mark*=1.-smoothstep(17.,27.,abs(q.y-219.));
		white=mix(white,texture(pelt,(q+vec2(-10.,.0))/vec2(1536.,1024.)).rgb,mark);
		float surface=front*smoothstep(.052,.29,white.r);
		float centre=smoothstep(.16,.77,front);
		float hollow=1.-smoothstep(.24,1.23,eyelid);
		float cheek=smoothstep(224.,288.,p.y)*(1.-centre);
		vec3 base=mix(undercoat,silver,(.09+.66*light)*(.30+.67*centre));
		matte=mix(base,white,.87*surface);
		matte*=mix(vec3(.43,.51,.69),vec3(1.18,1.17,1.24),light);
		matte*=.64+.36*smoothstep(188.,288.,depth);
		matte*=1.-.20*smoothstep(19.,62.,abs(p.x-544.))*smoothstep(184.,239.,p.y);
		matte*=1.-.69*hollow*front-.32*cheek;
		matte*=1.+.48*fur_grain(p,k);
		matte+=rim*(.24+.56*centre);
	}else if(k==6.){
		matte=vec3(.009,.017,.032)*(.62+.43*light);
	}else if(k==19.){
		matte=eye(UV2,p.x<550.?-1.:1.,pulse,small)*(1.-.84*pose.w);
	}else if(k==7. || k==8.){
		// Independent shading inside and outside the curled ear rim.
		float t=strand.y;
		float edge_u=abs(UV2.x-.5)*2.;
		float bowl=smoothstep(.38,.74,UV2.y)*(1.-smoothstep(.39,.88,edge_u));
		float root=1.-smoothstep(.015,.53,t);
		float streak=fur_grain(p,k);
		vec3 tip=vec3(.009,.024,.048);
		vec3 inner=mix(vec3(.132,.093,.134),vec3(.017,.014,.035),smoothstep(.04,.79,t));
		vec3 outer=mix(undercoat*1.62,tip,smoothstep(.12,.87,t));
		matte=mix(outer,inner,bowl);
		matte+=vec3(.33,.412,.516)*smoothstep(.67,.96,edge_u)*(.31+.69*light)*(.18+.82*root);
		matte=mix(matte,silver,root*.43);
		matte*=1.+.67*streak;
		matte+=rim*.49;
	}else if(k==18.){
		matte=mix(vec3(.251,.026,.039),vec3(.647,.103,.071),light*(.61+.39*pulse));
	}else if(k==24.){
		vec3 nose=vec3(.018,.019,.033)*(.53+.95*light)+vec3(.024,.023,.032)*grazing;
		float gleam=pow(max(dot(n,normalize(vec3(.21,.69,.73))),.0),12.);
		matte=strand.y<.0?vec3(.003,.006,.012):nose+vec3(.211,.244,.294)*gleam;
	}else if(k==25.){
		matte=strand.y<.0?vec3(.039,.052,.064):mix(fog,undercoat*1.45,light);
	}else{
		vec2 muzzle_uv=(vec2(555.,292.)+vec2((p.x-561.)*.56,(p.y-305.)*.49))/vec2(1536.,1024.);
		matte=texture(pelt,muzzle_uv).rgb*mix(.37,.99,light);
		matte*=1.+.39*fur_grain(p,k);
	}
	if(k<=5.||k==26.){
		matte*=1.+.155*small;
		matte+=vec3(.02,.09,.137)*pulse*moon.w*(.33+grazing)*smoothstep(.15,.4,matte.b);
	}
	ALBEDO=mix(matte,vec3(.956,1.037,1.13),moon.z*moon.w*.46);
}
