shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled;
instance uniform vec4 ray; // elapsed, tip fraction, ribbon intensity, length
instance uniform vec4 silk; // warning arrival, afterimage, seed, reduced
float taper(float d,float fall){return exp2(-abs(d)*fall);}
float grit(float n){return fract(sin(n*56.47)*7312.603);}
void fragment(){
	float u=UV.x;
	float y=(UV.y-.5)*2.;
	float x=u*ray.w;
	float t=ray.x;
	float at=x*8.+silk.z;
	float scale=1.-.38*silk.w;
	vec3 ink=vec3(.0);
	if(t<.0){
		// Fine, broken gold thread carries a bead toward the next mirror.
		float stitch=.32+.68*smoothstep(-.14,.46,cos(x*18.-t*9.));
		float blink=taper(u-silk.x,38.);
		float warn=smoothstep(-.85,-.08,t);
		ink=vec3(1.,.56,.18)*taper(y,43.)*(.45+.42*warn)*stitch;
		ink+=vec3(1.,.43,.09)*taper(y,11.)*(.084+.12*warn);
		ink+=vec3(1.,.87,.41)*blink*taper(y,8.)*1.68;
	} else {
		float body=1.-smoothstep(ray.y,ray.y+.008,u);
		float tip=taper(x-ray.y*ray.w,6.);
		float warp=sin(at-33.*t)*.024+sin(.52*at+21.*t)*.031;
		float radius=abs(y+warp);
		float ribbon=.13*sin(at*.64-t*12.)+.157;
		float thread=taper(radius-ribbon,33.);
		float wave=.68+.28*sin(at-t*33.);
		ink+=vec3(1.,.69,.25)*thread*wave*.44;
		ink+=vec3(1.,.22,.015)*taper(radius,8.5)*.68;
		ink+=vec3(1.,.55,.15)*taper(y,13.)*.71;
		ink+=vec3(1.,1.,.77)*taper(y,31.)*1.77;
		float chip=floor(x*5.-t*21.);
		float dust=grit(chip);
		ink+=vec3(1.,.42,.09)*taper(fract(x*5.-t*21.)-.55,6.4)*taper(radius-.51*dust-.19,27.)*1.94;
		ink*=body*ray.z*scale*.73;
		ink+=vec3(.11,.42,.51)*silk.y*(1.-ray.z)*taper(y,32.)*(.52+.33*wave);
		ink+=vec3(1.,.93,.64)*tip*taper(y,6.)*ray.z*.64;
	}
	ALBEDO=ink;
	ALPHA=1.-smoothstep(.85,1.,abs(y));
}
