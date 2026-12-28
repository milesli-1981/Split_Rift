shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
instance uniform vec4 song=vec4(0.);
float stroke(float v,float width){
	float f=.002+.58*fwidth(v);
	return 1.-smoothstep(width-f,width+f,abs(v));
}
void fragment(){
	float t=song.x;
	float note=song.y;
	float x=(UV.x-.5)*2.25;
	float y=UV.y*1.98-.4;
	float s=abs(x);
	// Curve in the same world units as the collision surface.
	float v=y-.11*x*x*song.z*song.z;
	float taper=1.-smoothstep(.87,1.044,s);
	float fret=sin(x*13.47+note*4.01-t*14.);
	float line=0.;
	float mist=0.;
	for(int j=0;j<5;j++){
		float k=float(j);
		float a=(.8+.2*fret)*max(.0,1.-.166*k)*(.42+.58*taper);
		float gap=v-.089*k+.027*k*sin(t*7.47+x*(5.43+.6*k)+k*1.45);
		line+=a*stroke(gap,.005+.015*max(.0,1.-k*.24));
		mist+=a*exp2(-abs(gap)*12.)*.49;
	}
	float tremolo=pow(max(.0,cos(16.*x-9.*t))*.91,22.)*exp2(-abs(v)*24.);
	float fire=exp2(-abs(v)*24.);
	vec3 glow=mix(vec3(.749,.296,.867),vec3(.174,.72,.921),.26*note);
	vec3 q=glow*(.84*mist+.39*fire)+vec3(1.,.704,.861)*line+vec3(1.02,.71,.392)*tremolo;
	ALBEDO=q*(1.-.39*song.w);
	ALPHA=taper*min(1.,line+fire+mist);
}
