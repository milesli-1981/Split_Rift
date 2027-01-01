shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D relief:source_color,filter_linear_mipmap,repeat_disable;
// x time, y incandescence, z enemy palette, w impact flash.
instance uniform vec4 forging=vec4(0.);
varying vec3 object_pos;

void vertex(){
	object_pos=VERTEX;
}

void fragment(){
	vec3 n=normalize(NORMAL);
	if(n.z<0.) n=-n;
	float t=forging.x;
	float hot=forging.y;
	float hostile=forging.z;
	float pulse=forging.w;
	vec3 ink=COLOR.rgb;
	float metal=1.-step(.45,abs(UV.x-1.));
	float glaze=1.-step(.45,abs(UV.x));
	float flame=1.-step(.45,abs(UV.x-2.));
	float jade=1.-step(.45,abs(UV.x-3.));
	vec3 fire=mix(vec3(1.,.32,.029),vec3(1.,.092,.012),hostile);
	vec3 cold=mix(vec3(.086,.76,1.),vec3(1.,.27,.045),hostile);
	ink=mix(ink,vec3(.195,.031,.019),glaze*hostile*.71);
	vec3 key=normalize(vec3(-.43,.69,.62));
	float a=max(.0,dot(key,n));
	float edge=pow(1.-max(0.,n.z),2.4);
	vec3 ray=reflect(vec3(0.,0.,-1.),n);
	float band=exp(-19.*abs(ray.y-.29-.11*ray.x));
	float sky=smoothstep(.07,.66,ray.y);
	float glint=pow(max(.0,dot(ray,key)),19.);
	float back=max(.0,dot(n,normalize(vec3(.77,.45,-.28))));
	float age=sin(501.*object_pos.y+19.*sin(69.*object_pos.x+37.*object_pos.z))*.042;
	vec3 b=ink*(vec3(.33,.39,.48)+a*vec3(1.09,1.02,.91)+age);
	b+=mix(vec3(.46,.73,.91),vec3(1.,.68,.28),metal)
		*(sky*.113+band*.40+glint*1.46+edge*.45+back*back*.62)*(.73*glaze+metal);
	b+=.06*ink*max(.0,n.y)+.045*hot*fire;
	// Register the original Twin Dragons painting on the turned surface.
	if(UV.x>4.5){
		vec2 uv;
		float y=object_pos.y;
		float x=object_pos.x;
		if(UV.x<5.5){
			float lon=atan(x,object_pos.z);
			float at=sin(clamp(lon,-1.57,1.57));
			uv=vec2(.506+.224*at,.347-.353*y+.017*(1.-at*at));
			if(y>.18)uv.y=.274-(y-.18)*.264+.009*(1.-at*at);
		} else if(UV.x<6.5){
			uv=vec2(.501+.366*x,.186-.513*(y-.38)-.026*x*x);
		} else {
			uv=vec2(.57+.098*x,.247+.052*y);
		}
		vec3 pattern=texture(relief,uv).rgb;
		pattern=mix(pattern,pattern*vec3(1.5,.59,.37),.71*hostile);
		b=pattern*(.61+.67*a+sky*.075)+vec3(.18,.46,.51)*(.08*sky+.109*band)+edge*.12;
		b+=.31*glint+fire*hot*max(.0,n.y)*.42;
	} else {
		float grain=fract(sin(dot(floor(object_pos*205.),vec3(1.55,35.38,120.2)))*3348.);
		b*=.83+.12*grain;
		b*=1.-metal*(.24+.29*(1.-a));
	}
	float ripple=.9+.1*sin(t*16.+7.*object_pos.x);
	b=mix(b,fire*(1.27+1.83*hot)*ripple+vec3(.31,.098,.0)*hot,flame);
	b=mix(b,cold*(1.17+hot*1.64)*ripple+vec3(.25,.24,.16)*a,jade);
	b+=hot*(fire*max(-n.y,.0)*.75+edge*vec3(1.,.55,.20)*1.4);
	b+=pulse*(vec3(1.,.64,.33)*(.31+.57*a));
	ALBEDO=b;
}
