// R/G hold the moment of contact and the screen Y of the actual point.
// B/A hold dy/dx and dt/dx. Keep the stroke width constant through the turn.
uniform sampler2D passage_map : filter_linear, repeat_disable;
vec4 contact(float x) {
	float count=float(textureSize(passage_map,0).x);
	return textureLod(passage_map,vec2((.5+(count-1.)*clamp(x/800.,0.,1.))/count,.5),0.);
}

const float LAG=.049;
vec3 pressure(vec2 pt,float t) {
	vec4 edge=contact(pt.x);
	float age=t-edge.r-LAG;
	float u=max(.0,age);
	float y=edge.g-u*(734.+897.*u);
	float slope=edge.b+(734.+1794.*u)*edge.a;
	return vec3((pt.y-y)*inversesqrt(1.+slope*slope),age,slope);
}

// First part the cloud banks, exposing a narrow cut of deep, cold sky.
// The opening closes progressively in the wake of the travelling edge.
vec3 open_sky(vec3 sky,vec2 pt,vec3 path,float t) {
	float d=path.x;
	float wind=arc_time(path.y,-.008,.106,.476,.676);
	vec2 st=vec2(pt.x*.012-t*3.7,d*.031);
	float torn=mist(st);
	float fibre=cloud_ink(st*vec2(3.4,.48)+vec2(.0,t*3.));
	float width=(27.+54.*torn+12.*fibre)*wind;
	float rim=d-width;
	vec3 shadow=vec3(.0012,.008,.018);
	float cut=(1.-smoothstep(-13.,17.,rim))*smoothstep(-3.,12.,d);
	float density=wind*(1.-.58*verse.w);
	sky=mix(sky,shadow,cut*density*.96);
	vec3 silver=vec3(.21,.74,.76);
	vec3 dust=vec3(1.3,.534,.061);
	float curl=wisp(rim,5.3)*.3+wisp(rim,26.)*.28;
	float wake=wisp(d-17.,18.)*(.14+.27*fibre);
	sky+=density*(silver*curl*torn+(.22*silver+dust*wake)*wisp(d,47.)+
			dust*(wisp(d,11.)*.952+wisp(d,2.7)*1.36));
	return sky;
}

vec3 cutting_light(vec2 pt,vec3 path,float t,vec2 face) {
	float age=path.y;
	float d=path.x;
	float kick=arc_time(age,.0,.102,.355,.646);
	vec2 st=vec2(pt.x*.019-10.*age,age*4.);
	float v=cloud_ink(st);
	float curl=mist(st*vec2(.34,1.6)+vec2(.0,d*.027));
	float lengthwise=cos(pt.x*.008+age*8.);
	float silk=sin(1.9*d-35.*age+7.*curl);
	float peak=wisp(d,1.62+.62*v);
	float wave=wisp(d-.72,4.8)+.47*wisp(d,23.);
	float fray=wisp(d+9.+22.*curl+lengthwise*4.,1.32)*v;
	float back=wisp(d-14.-37.*curl-14.*lengthwise,1.64)*(.28+.72*v);
	float fleck=smoothstep(.11,.95,silk)*curl*wisp(d-9.,28.)*v;
	vec3 ivory=vec3(1.69,1.57,1.07);
	vec3 gilt=vec3(1.46,.607,.079);
	vec3 body=ivory*(.965*peak+.573*fray+.591*back)+gilt*(.347*wave+.463*fleck);
	float glare=wisp(t-.922,.061)*wisp(d,89.)*.142;
	// Let the cut pass behind the face and in front of the sleeve.
	float mask=length((pt-face)*vec2(1.,.76));
	float aim=mix(.042,1.,smoothstep(61.,177.,mask));
	float ride=mix(.06,1.,smoothstep(27.,88.,length(pt-seal_at.xy)));
	return (body*kick*(.616+.49*v)+gilt*glare)*aim*ride;
}
