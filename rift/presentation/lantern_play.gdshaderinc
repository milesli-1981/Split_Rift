uniform sampler2D puppets : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec4 play = vec4(0.);
varying vec2 grain_axis;
vec2 paper_axis(mat4 frame) {
	vec2 side=vec2(frame[0].x,frame[2].x);
	vec2 down=vec2(-frame[0].y,-frame[2].y);
	vec2 pole=side+vec2(down.y,-down.x);
	return length(pole)>.0001 ? normalize(pole) : vec2(1.,.0);
}
vec2 paper_plane(vec2 polar) {
	float a=polar.x*6.2831853;
	vec2 p=polar.y*vec2(cos(a),sin(a));
	return vec2(dot(p,grain_axis),dot(p,vec2(-grain_axis.y,grain_axis.x)));
}

// Map a single continuous frieze onto the outer folds of the curved paper.
// Its feet stay by the binding, heads towards the socket, at every angle.
// The seam runs through a gap in the cortege, not through a second litter.
vec4 paper_theatre(vec2 disc, float beat) {
	float r=length(disc);
	float angle=atan(disc.x,disc.y+.000001)/6.2831853;
	float h=(r-.449)/.495;
	float s=angle+.238-beat;
	vec2 page=vec2(s,clamp(h,.026,.974)/12.);
	vec2 dx=dFdx(page);
	vec2 dy=dFdy(page);
	// atan crosses a branch cut at the back. Use the adjacent texels
	// there as well, or the whole strip blurs for one pixel every turn.
	dx.x-=round(dx.x);
	dy.x-=round(dy.x);
	page.y+=floor(play.y)/12.;
	vec3 a=textureGrad(puppets,page,dx,dy).rgb;
	vec3 b=textureGrad(puppets,page+vec2(.0,1./12.),dx,dy).rgb;
	float gate=smoothstep(.023,.06,h)*(1.-smoothstep(.928,.98,h));
	vec3 cut=mix(a,b,fract(play.y))*gate;
	cut.r=smoothstep(.08,.71,cut.r);
	// Small, cool pools confined to the carried lights. The dark spaces
	// between groups keep the folds legible, especially on the far side.
	vec4 x=fract(s-vec4(.17235,.3471,.599,.945)+.5)-.5;
	vec4 y=h-vec4(.487,.311,.311,.311);
	vec4 w=exp2(-x*x*vec4(748.,2920.,2920.,2920.)-y*y*vec4(15.,29.,29.,29.));
	float flicker=.85+.093*sin(beat*25.13274+s*12.56637)+.055*cos(beat*43.9823+s*31.41593);
	float pulse=mix(flicker,.88,play.w);
	return vec4(cut.r,cut.gb*pulse,dot(w,vec4(.57,.91,.91,.91))*pulse*gate);
}

// A faint wisp slips through the folded paper ahead of the bearers.
// Its feathered tail dies before the following light catches it.
float lantern_runner(vec2 p, float beat) {
	float d=length(p);
	float phi=atan(p.x,p.y+.00001);
	float drift=phi-6.2831853*(beat*mix(.6666667,.5,play.w)-.013);
	float centre=.781+.048*sin(drift*6.+beat*12.56637);
	float flame=exp2(23.*(cos(drift)-1.)-196.*(d-centre)*(d-centre));
	return flame*(1.-.62*play.w);
}

// Signed distance to the bamboo under a fold. Filter out only those
// ribs narrower than a pixel, instead of a strobing wheel at the apex.
vec3 paper_folds(vec2 polar) {
	float x=polar.x*36.;
	float w=clamp(fwidth(x),.002,1.);
	float visible=1.-smoothstep(.238,.813,w);
	float seam=abs(fract(x+.5)-.5);
	float rib=(1.-smoothstep(.006,.061+.39*w,seam))*.079/(.079+.48*w);
	float flute=sin(6.2831853*x)*.116-cos(6.2831853*x)*.086;
	float crease=1.-smoothstep(.0,.048+w*.39,abs(seam-.5));
	return vec3(rib,flute,crease)*visible;
}
