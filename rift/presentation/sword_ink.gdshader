shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// A brush opens along the blade, broad at the heel and drawn to a hair
// at its far end. The mirrored strokes are a preview of the two cuts.
instance uniform vec4 stroke; // battle time, side, promotion, quiet
float veil(float d,float w){
	float x=d/w;
	return exp2(-x*x);
}

void fragment(){
	float s=stroke.y;
	float t=stroke.x;
	float a=t*3.47+1.28*s;
	float x=UV.x*2.-1.;
	float y=(UV.y*2.-1.)*s;
	float aa=clamp(.67*fwidth(y),.009,.061);
	float leaf=max(.0,1.-x*x);
	float edge=smoothstep(.0,.185,leaf);
	float sweep=sin(3.48*x+a);
	float belly=leaf*(.88-.22*x);
	float curve=(-.083+.026*sweep)*leaf+.119*x;
	float width=belly*(.248+.022*sin(a)+.061*stroke.z);
	float v=y-curve;
	float d=abs(v)-width;
	float grain=.5+.5*sin(31.*x+sin(13.*x+s*1.37)+.28*a);
	float line=d+.024*leaf*grain+.011*sin(69.*x);
	float inside=1.-smoothstep(-aa,aa,d);
	float crest=.5+.5*sin(4.51*x-a);
	float forward=smoothstep(-aa,aa,v);
	vec3 jade=vec3(.029,1.07,.79);
	vec3 pearl=vec3(.77,1.42,1.21);
	vec3 ink=vec3(.001,.005,.015)+vec3(.009,.052,.057)*crest;
	// The two halves catch different light. Let the centre stay dark.
	float glimmer=forward*(.33+.67*crest)+(.061+.11*grain)*(1.-forward);
	float lip=veil(line,.003+.58*aa)*glimmer*(.77+.38*grain);
	float bounce=veil(d,.065)*(.054+.149*crest)*(.25+.75*forward);
	float glint=veil(x-.72*sin(.94*a),.195);
	float bristle=veil(line-.076*leaf,.005+.68*aa)*forward*crest;
	float silk=veil(line-leaf*(.156+.062*sweep),.008+aa);
	silk*=.49*pow(.5+.5*sin(6.2*x-a),2.);
	float cloud=veil(max(d,.0),.22)*(.22-.086*stroke.w);
	float fleck=.0;
	if(stroke.w<.5){
		for(int i=0;i<6;i++){
			float phase=float(i)*2.637+s*1.28;
			float u=fract(.71*t+.11*sin(phase)+phase);
			float px=mix(-.92,.91,u);
			float py=.27+.31*sin(u*PI)+.089*cos(phase*3.6+u*7.7);
			fleck+=veil(x-px,.028)*veil(y-py,.015+aa)*sin(PI*u);
		}
	}
	float opacity=inside*.99+cloud+lip+bristle+silk+fleck;
	vec3 col=ink*inside+jade*(bounce+lip*.42+bristle*.22+silk*.16+cloud*.051);
	col+=pearl*(lip*(.21+1.01*glint)+.43*fleck+.19*bristle);
	ALPHA=clamp(opacity,.0,1.)*edge;
	ALBEDO=col/max(.43,ALPHA);
}
