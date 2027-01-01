shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2D cloth : source_color,filter_linear_mipmap;
uniform int kind;
uniform bool reply;
instance uniform vec4 hand;
instance uniform vec4 tint;
varying vec3 pos;
varying float ring;
void vertex(){
	float t=hand.x;
	float tag=UV.x;
	ring=0.;
	if(kind==2){
		// The metal pin stays rigid. Only the earring, hair ends and
		// silk attachment flex, with quadratic falloff at each root.
		float sway=1.-.52*tint.y;
		if(abs(tag-2.)<.3)VERTEX.x+=.013*sin(5.*t+17.*VERTEX.y)*sway;
		if(tag>2.5){
			float w=1.-smoothstep(-.39,.29,VERTEX.y);
			float f=sin(3.92*t+5.*VERTEX.y+VERTEX.x*8.)*sway;
			if(tag>3.5){
				w=smoothstep(.18,.64,abs(VERTEX.x));
				VERTEX.y+=.062*f*w;
				VERTEX.z+=.075*w*sin(t*2.96+7.*VERTEX.x);
			}else{
				VERTEX.x+=.067*w*f;
				VERTEX.z-=.088*w*(1.+.33*f);
			}
		}
	}else if(kind==3){
		float i=tag-4.;
		if(reply){
			if(tag>2.5){
				float f=smoothstep(.0,.27,-VERTEX.y);
				VERTEX.x+=.047*f*sin(t*4.23+VERTEX.y*6.);
				VERTEX.z+=f*(.052+.043*sin(t*3.67+VERTEX.y*9.));
			}else{
				ring=hand.z*.65*exp2(-abs(VERTEX.x+.29)*5.);
			}
		}else if(i>-.25){
			float k=sin(clamp(.5+.68*VERTEX.x,.0,1.)*3.14159);
			float selected=1.-smoothstep(.1,.9,abs(i-hand.y));
			ring=hand.z*(.35+1.75*selected+tint.w*.46);
			VERTEX.z+=k*selected*(.007*hand.z*sin(94.*t+i)-.005*hand.w);
		}else if(tag>2.5){
			float end=clamp(-VERTEX.y*2.7,.0,1.);
			VERTEX.x+=.05*end*end*sin(3.31*t+VERTEX.y*5.);
		}
	}
	pos=VERTEX;
}
void fragment(){
	vec3 shade=reply?vec3(1.05,.379,.152):vec3(.16,.78,.81);
	vec3 glow=reply?vec3(1.7,.91,.36):vec3(.36,1.25,1.49);
	vec3 base=COLOR.rgb;
	float metal=0.;
	if(kind==0){
		base=texture(cloth,UV).rgb;
		if(!reply && pos.y>1.54){
			base=mix(base*1.14+vec3(.026,.01,.003),base,smoothstep(.56,.84,base.g));
		}
		if(reply){
			float l=dot(base,vec3(.24,.6,.16));
			vec3 dye=mix(vec3(.078,.014,.025),vec3(.63,.041,.024),smoothstep(.025,.25,l));
			base=mix(dye,vec3(1.,.83,.568),smoothstep(.14,.62,l))*(.56+.65*sqrt(l));
		}
	}else if(kind==1){
		if(reply && pos.y<1.12)base=vec3(.72,.21,.082)*(.34+base.g);
	}else if(kind==2){
		metal=1.-step(.4,abs(UV.x-1.));
	}else{
		if(!reply && UV.x<1.44)base=vec3(.031,.012,.024);
		metal=reply?1.-step(.4,abs(UV.x-1.)):step(1.5,UV.x);
		if(!reply && UV.x>3.5)base=mix(vec3(.45,.39,.21),glow,clamp(ring,.0,1.));
	}
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<0.)n=-n;
	float rim=pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),2.36);
	vec3 source=normalize(vec3(reply?-.65:.65,.71,.51));
	float key=max(.0,dot(n,source));
	float sheen=pow(max(dot(n,normalize(VIEW+source)),.0),20.);
	vec3 color=base*(vec3(.51,.52,.66)+key*vec3(.97,.89,.76));
	color+=shade*(.012+.24*rim)+glow*(.126*rim+sheen*(.042+.57*metal));
	color+=glow*((.036+.19*rim)*(.92*hand.w+hand.z)+.012*tint.z+ring*.47);
	if(kind==3 && reply)color*=vec3(1.,.79,.72);
	if(kind==2)color+=vec3(.21,.12,.04)*pow(rim,2.);
	// A vertical ink wash dissolves the outer hem. All surfaces write
	// depth so the rear sleeve never shines through the hands.
	float hem=kind<=1?1.-smoothstep(.67,1.01,pos.y):.0;
	float fade=tint.x-.34*hem;
	if(fade<.997){
		float grain=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
		if(grain>fade)discard;
		color+=glow*(.4-.4*tint.x);
	}
	ALBEDO=color;
}
