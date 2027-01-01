shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, cull_disabled;
uniform int role;
uniform bool won;
uniform float clock;
varying float density;
varying float shade;
float hash(float key){
	return fract(sin(key*23.111)*1903.061);
}
void vertex(){
	float key=float(INSTANCE_ID)+.221;
	float a=hash(key+.743), b=hash(key+.5), c=hash(key+1.736);
	bool fire=role==4 && won;
	bool snow=role==0 && !won;
	bool strip=role==2;
	float rate=strip && !won ? .39 : (fire ? .29 : .059+.065*c);
	float phase=fract(b+clock*rate);
	float t=clock*(.9+a*1.52)+key*6.7;
	float y=mix(4.97,-4.97,fire?1.-phase:phase);
	float x=-7.93+6.97*hash(key)+.43*sin(t*.793)+(.35+phase)*sin(key*4.);
	vec2 v=VERTEX.xy;
	float w=.076+c*.122;
	float angle=t*.72+.78*sin(t);
	if(snow){ w=.024+c*.042; }
	if(fire || role==4){w=.033+c*.049; angle=.22*sin(t);}
	if(strip) {
		w=won?.33:.244;
		angle=won ? .54+.68*cos(t*.66):-.32;
		v.x*=won?.48:.086;
	}
	if(role==5){v.x*=.58;w*=1.27;angle-=.49*t;}
	if(!snow && !fire && role!=4) v.x*=.33+.667*abs(cos(t*1.24));
	float rot=cos(angle),tilt=sin(angle);
	v=mat2(vec2(rot,tilt),vec2(-tilt,rot))*v*w;
	// Scatter some behind the silhouettes. Leave the central eye line free.
	float layer=c>.6 ? -17.8:-25.31;
	float fade=smoothstep(-8.02,-7.28,x)*(1.-smoothstep(-1.49,-.72,x));
	fade*=1.-smoothstep(3.64,4.52,abs(y));
	if(layer>-20.)fade*=smoothstep(.39,1.75,length(vec2(x+4.,y-1.76)));
	VERTEX=vec3(x+v.x,y+v.y,layer);
	density=fade*(.36+.54*a);
	shade=c;
}
void fragment(){
	vec2 v=2.*(UV-.5);
	vec3 ink=won ? vec3(.61,.024,.017):vec3(.87,.943,1.);
	float opacity=1.-smoothstep(.68,.94,length(v));
	if(role==2){
		opacity=1.-smoothstep(.79,.98,max(abs(v.x),abs(v.y)));
		if(won){
			ink=mix(vec3(.98,.56,.124),vec3(.68,.063,.014),step(.64,cos(v.y*24.))*(1.-smoothstep(.28,.66,abs(v.x))));
		}else{opacity*=.65;}
	}else if(role==4 || (role==0 && !won)){
		v.y*=role==4?.63:1.;
		opacity=1.-smoothstep(.13,.96,length(v));
		if(role==4)ink=won ? vec3(2.14,.513+.57*shade,.089):vec3(.31,.34,.41);
	}else{
		v.x+=.15*v.y*v.y;
		float contour=length(v*vec2(1.43,.946))+.207*abs(v.y)+.037*sin(v.y*7.);
		opacity=1.-smoothstep(.78,1.,contour);
		if(role==1)ink=won?vec3(.86,.021,.012):mix(vec3(.37,.01,.021),vec3(.56,.92,.98),step(.81,shade));
		if(role==3)ink=won?vec3(1.,.21+.46*shade,.044):vec3(.46,.234,.071);
		if(role==5)ink=won?vec3(1.,.94,.712):vec3(.37,.273,.192);
		ink+=.136*(1.-smoothstep(.04,.137,abs(v.x)));
	}
	ALBEDO=ink;
	ALPHA=opacity*density;
}
