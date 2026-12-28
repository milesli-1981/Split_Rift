shader_type spatial;
render_mode cull_disabled;
uniform sampler2D strokes : filter_linear_mipmap_anisotropic;
instance uniform vec3 breeze=vec3(0.);
uniform vec3 pigment : source_color = vec3(1.,.79,.27);

void vertex(){
	float t=breeze.x;
	float h=UV.y;
	float u=UV.x-.5;
	float a=t*3.41+h*4.09+breeze.y;
	float b=t*4.21-h*5.8+breeze.y;
	float bow=.044*sin(a)+.024*cos(b)+.101;
	VERTEX.y+=h*h*bow+.058*u*h*cos(b*.52)+.024*u*u;
	VERTEX.x+=.094*h*h*sin(3.44*t+2.8*h+breeze.y);
	VERTEX.z-=.048*h*h;
	float slope=2.*h*bow+h*h*(.18*cos(a)+.139*sin(b));
	NORMAL=normalize(vec3(-.058*h*cos(b*.52)-.048*u,1.,-slope));
}
void fragment(){
	float glyph=texture(strokes,UV).a;
	vec2 p=floor(UV*vec2(103.,247.));
	float fibre=fract(55.98101*fract(dot(p,vec2(.05831,.0092193))));
	float border=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)*2.4);
	float shade=smoothstep(.0,.083,border+fibre*.009);
	vec3 yellow=mix(vec3(.47,.172,.026),pigment,shade)*(.78+.13*fibre+.23*(1.-UV.y));
	vec3 vermilion=mix(vec3(.224,.006,.003),vec3(.519,.017,.009),.47*fibre+.53*UV.y);
	vec3 tone=mix(yellow,vermilion,smoothstep(.11,.79,glyph));
	if(!FRONT_FACING)NORMAL=-NORMAL;
	ALBEDO=tone*.71;
	float burn=breeze.z*(1.-smoothstep(.01,.14,abs(UV.y-breeze.z)));
	EMISSION=tone*.237+vec3(.68,.21,.042)*burn+.03*vec3(1.,.49,.18)*shade;
	ROUGHNESS=.88;
	SPECULAR=.09;
}
