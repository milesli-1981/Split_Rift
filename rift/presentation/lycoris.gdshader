shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
// Time from impact or cast / opening clock / stolen fire / low FX.
instance uniform vec4 bloom;
varying float visibility;
varying float wash;
varying vec4 pigment;

void vertex(){
	float t=bloom.y;
	pigment=COLOR;
	float phase=COLOR.b*6.2831853;
	float style=COLOR.r;
	float pollen=step(.75,style);
	float filament=step(.25,style);
	float end=mix(UV.x,1.,pollen);
	float calm=1.-.38*bloom.w;
	float start=COLOR.a*.16-.071+.102*filament;
	float u=smoothstep(start,start+.286+.045*end,t);
	float echo=sin(u*3.14159);
	float strike=smoothstep(.045,.216,bloom.x);
	float fold=smoothstep(.0,.18,bloom.x);
	float swell=smoothstep(.02,.25,t)*(1.-smoothstep(.28,.58,t));
	vec2 closed=UV2;
	closed.x+=cos(phase+3.2*end)*(.18-.15*strike)*(1.-fold);
	closed.y*=.86+.36*fold;
	vec2 moved=VERTEX.xy;
	moved.x+=.081*cos(phase)*echo*end;
	moved.y+=.17*echo*end;
	vec2 floating=vec2(sin(t*6.2+phase),cos(t*5.4+phase))*.026;
	moved+=floating*end*end*calm;
	vec2 at=mix(closed,moved,u+.09*sin(u*3.14159)*end);
	float scale_=1.01+.169*swell+.17*(1.-u)+.017*sin(6.7*t);
	// The arch clears the health row even at the far edge of a lane.
	at.y*=.77+.23*smoothstep(.378,.58,t);
	VERTEX.xy=at*scale_;
	visibility=mix(smoothstep(.043,.097,bloom.x),smoothstep(.08,.48,u),filament);
	wash=calm*swell;
}

void fragment(){
	float u=UV.x;
	float x=2.*UV.y-1.;
	float v=abs(x);
	float phase=pigment.b*6.2831853;
	float value=pigment.g;
	float w=clamp(fwidth(x)*.63,.02,.70);
	float a=1.-smoothstep(1.-w,1.+w,v);
	vec3 col;
	if(pigment.r<.25) {
		// A satin fold, oxblood at the base, a brush of vermilion at the
		// edge. Reserve the palest values for the tips of the stamens.
		float face=sin(6.4*u+.39*phase);
		float sheen=pow(max(.0,1.-abs(x-.54*face)),3.);
		float hem=smoothstep(.52,.95,v)*(.62+.38*face*x);
		float rib=.5+.5*cos(17.*x+1.65*sin(u*6.9));
		float lit=.12+.67*value+.12*face+.21*sheen;
		float body=sin(3.14159*u);
		float velvet=clamp(lit*lit*(.56+.44*body),.0,1.);
		col=mix(vec3(.072,.0,.009),vec3(1.07,.006,.032),velvet);
		col+=vec3(.41,.044,.056)*(sheen+.054*rib)*value;
		col+=vec3(.91,.209,.147)*hem*value;
		col*=.91+.26*wash;
		col=mix(col,vec3(.053,.0,.006),.79*smoothstep(.78,.99,v));
		col+=vec3(.58,.120,.024)*exp2(-10.*u);
	} else if(pigment.r<.75) {
		col=mix(vec3(.86,.026,.029),vec3(1.36,.237,.048),u);
		col*=.50+.50*(1.-v);
	} else {
		col=mix(vec3(1.84,.54,.086),vec3(2.,1.3,.43),1.-v);
	}
	ALBEDO=col;
	ALPHA=a*visibility;
}
