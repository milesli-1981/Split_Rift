shader_type spatial;
render_mode unshaded, depth_draw_always, cull_disabled, fog_disabled;
// x time, y local phase, z tint density, w wind seed
instance uniform vec4 chant=vec4(0.0);
instance uniform vec4 rite=vec4(0.0);
varying vec3 rest;
varying float soft;
varying float rim;
varying vec3 paint;
varying float fire;
varying float cut;
varying float mask;
float gaussian(float d,float k){return exp2(-d*d/(k*k));}
void vertex(){
	rest=VERTEX;
	float t=chant.x;
	float id=chant.w;
	float waved=sin(t*6.417+id+5.2*VERTEX.y+.56*VERTEX.x);
	float weight=UV.y;
	float k=weight*(1.-rite.y*.65);
	// Only the free end of each strip responds to the crosswind.
	VERTEX.x+=k*(.174*waved+.076*sin(id+t*7.+VERTEX.y*11.8));
	VERTEX.z-=k*(.116*cos(id+t*5.87+VERTEX.y*4.13)+.136);
	VERTEX.y+=k*.054*sin(9.*VERTEX.x+t*7.01+id);
	float mat=floor(UV.x+.5);
	fire=1.-step(.5,abs(mat-3.));
	mask=1.-step(.5,abs(mat-5.));
	float metal=1.-step(.5,abs(mat-1.));
	float silk=1.-step(.5,abs(mat-7.));
	float ink=1.-step(.5,abs(mat-6.));
	vec3 n=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
	float key=clamp(dot(n,normalize(vec3(-.47,.78,.611))),.0,1.);
	float moon=clamp(dot(n,normalize(vec3(.41,.68,-.74))),.0,1.);
	float sheen=pow(max(0.,dot(n,normalize(vec3(.42,.54,.877)))),8.);
	rim=pow(1.-clamp(abs(n.z),.0,1.),2.61);
	float gilt=pow(clamp(dot(n,normalize(vec3(-.38,.47,.92))),.0,1.),21.);
	vec3 c=COLOR.rgb;
	c*=vec3(.324,.336,.439)+vec3(.902,.614,.476)*key;
	c+=vec3(.056,.104,.138)*rim*(.41+.59*moon);
	c+=vec3(.242,.055,.024)*silk*(sheen+.271*rim);
	c+=vec3(1.471,.57,.143)*metal*(.119+.512*sheen+gilt);
	c+=vec3(.013,.019,.036)*ink;
	c=mix(c,vec3(.94,1.,.936)*(.32+.63*key)+.071*rim,mask);
	float veiled=(1.-rite.x)*(1.-smoothstep(.074,.75,VERTEX.y));
	c=mix(c,vec3(.163,.251,.276)*(.56+rim),veiled*.716);
	float down=(1.-smoothstep(.3,1.01,VERTEX.y));
	c+=vec3(.037,.062,.091)*down*(1.-rite.x)*rim;
	paint=c;
	soft=veiled;
	cut=weight;
}
void fragment(){
	float beat=gaussian(chant.x-.7833,.084)*(1.-rite.y*.77);
	float smoke=sin(21.1*rest.x+37.*rest.z+8.*chant.x+chant.w)+sin(41.*rest.y+chant.x*11.);
	float air=clamp(chant.z,.0,1.);
	float edge=chant.y-0.081*smoke;
	float form=smoothstep(.05,.68,edge+rest.y*.166);
	float fade=1.-smoothstep(.64,1.104,soft+.054*smoke);
	float pulse=.853+.147*sin(11.3*chant.x+chant.w+2.6*rest.y);
	vec3 red=vec3(1.98,.618,.088);
	vec3 c=paint*mix(1.,.923,pulse);
	float paper=mix(.69,1.,abs(sin(rest.y*96.)));
	c+=fire*red*pulse*(.42+1.06*abs(NORMAL.z))*paper;
	c+=vec3(.167,.352,.409)*soft*(.63+.24*smoke);
	c+=vec3(.832,.294,.105)*(rim*.5+.13)*beat;
	c+=vec3(.133,.237,.209)*rim*(1.-rite.x);
	c=mix(c,vec3(.612,.622,.541),clamp(.67*(1.-form)*(1.-rite.x),0.,1.));
	float shiver=.5+.5*sin(3.78*rest.y+4.244*rest.x-chant.x*4.68+chant.w+smoke*.35);
	float w=air*fade*form;
	// Keep small gaps as the hems turn into drifting incense.
	w*=1.-.48*soft*shiver*(1.-rite.y);
	w*=smoothstep(.014,.31,air+.267*shiver);
	if(w<.028)discard;
	ALBEDO=c;
	ALPHA=w;
}
