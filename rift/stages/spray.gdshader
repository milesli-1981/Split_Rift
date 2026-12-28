shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float lane=0.;
varying float bank;
varying vec4 role;
void vertex(){
	bank=(MODEL_MATRIX*vec4(VERTEX,1.)).x+8.*(1.-lane);
	role=INSTANCE_CUSTOM;
}
void fragment(){
	float k=role.x;
	float age=role.y;
	float seed=role.z;
	vec2 uv=UV*2.-1.;
	float a=1.;
	vec3 c=COLOR.rgb;
	if(k<.5){
		// Elliptical rings form where spray comes down. A second, broken
		// capillary wave follows the raised rim.
		float theta=atan(uv.y,uv.x+.00001);
		float f=sin(6.*theta+seed+age*4.)*.016+sin(13.*theta-seed+age*3.)*.012;
		float d=length(uv)+f;
		float edge=max(.032,fwidth(d));
		float r=1.-smoothstep(edge*.22,edge+.063,abs(d-.81));
		float g=1.-smoothstep(edge*.31,edge+.038,abs(d-.63));
		float split=sin(4.*theta+seed)+cos(7.*theta-seed+age);
		a=(r*.84+g*.51*smoothstep(-.6,.38,split))*smoothstep(-1.1,.73,split+.41);
	}else if(k<1.5){
		// A round head, tapered tail and a single hard glint.
		uv.x*=1.19+.33*uv.y;
		float d=dot(uv,uv);
		a=1.-smoothstep(.37,1.,d);
		c+=vec3(.37,.51,.55)*(1.-smoothstep(.02,.45,d));
	}else if(k<2.5){
		// Clouds and the fine, almost transparent mist above the water.
		float d=length(uv);
		float fleck=sin(uv.x*7.+seed+age)*sin(uv.y*11.-age*4.+seed);
		float eddy=sin(uv.x*4.1+fleck*.46+seed)*cos(uv.y*5.7+seed+age*3.);
		a=(1.-smoothstep(.14,.971,d+eddy*.077))*(.51+.216*eddy+.115*fleck);
	}else if(k<3.5){
		float d=length(uv*vec2(1.39,1.));
		a=(1.-smoothstep(.08,.95,d))*.89;
		c*=1.33;
	}else{
		// A passing wisp thins and breaks into tapering filaments.
		float f=1.-uv.y*uv.y;
		float ripple=sin(seed+uv.y*2.7+age*2.56);
		float x=uv.x+.22*ripple;
		if(k<4.5){
			float n=sin(seed+x*12.+uv.y*7.5)*sin(uv.y*8.+age*4.+seed);
			a=f*exp2(-x*x*5.)*(.38+.21*n+.084*sin(x*52.+seed));
		}else{
			a=f*exp2(-x*x*18./max(f,.09))*(.62+.32*uv.y);
		}
	}
	ALBEDO=c;
	ALPHA=clamp(a*role.w,.0,1.)*smoothstep(.015,.121,min(bank,8.-bank));
}
