shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

// Attached to the steel's centre. The eye sees the same glints when
// circling the character in the viewer as in the orthographic arena.
instance uniform vec4 seed;       // time held, offset, length, width
instance uniform vec4 condense;   // formed steel, note, opacity, reduced FX
varying vec2 place;
varying float projected;

void vertex(){
	mat4 view=VIEW_MATRIX*MODEL_MATRIX;
	vec3 back=normalize(view[2].xyz);
	vec2 up=-back.xy/max(.001,length(back.xy));
	vec2 right=vec2(up.y,-up.x);
	float zoom=length(view[2].xyz);
	float length_=seed.z*length(back.xy);
	projected=length_;
	place=VERTEX.xy*vec2(.81,length_+.75);
	vec3 center=view[3].xyz;
	center.xy+=(right*place.x+up*place.y)*zoom;
	center.z+=(-place.y*back.z/max(.22,length(back.xy))-.046)*zoom;
	POSITION=PROJECTION_MATRIX*vec4(center,1.);
	place.y+=.5*length_;
}

float soft(float d,float w){
	float x=d/w;
	return exp2(-x*x);
}

void fragment(){
	float t=seed.x;
	float id=seed.y;
	float fill=condense.x;
	float note=condense.y;
	float fine=1.-.59*condense.w;
	float x=place.x;
	float y=place.y;
	float h=max(.01,projected);
	float f=clamp(y/h,.0,1.);
	float aa=clamp(.67*fwidth(x),.001,.018);
	vec3 jade=vec3(.012,1.02,.734);
	vec3 pearl=vec3(.66,1.74,1.47);
	float edge=soft(min(.0,min(y,h-y)),.065);
	float cloud=soft(x,.079+.055*fill)*edge;
	vec3 col=jade*cloud*(.165+.06*note+.064*(1.-fill));
	float wind=1.-smoothstep(.0,.94,fill);
	// Flecks draw in from the air, tightening into two brief, uneven
	// silk threads that run from the pommel to the tip. No orbit line.
	for (int j=0;j<2;j++){
		float s=float(j)*2.-1.;
		float k=t*11.+id+s*1.53;
		float lift=clamp((y+.29)/(h+.29),.0,1.);
		float open=1.-lift;
		float curl=.061+.16*open*open+.024*sin(5.*lift+k);
		float hair=x-s*(curl*(.47+.53*wind)+.087*open*sin(k*.61+6.*lift));
		float gate=smoothstep(-.293,-.094,y)*(1.-smoothstep(.72*h,1.06*h,y));
		gate*=.47+.53*pow(.5+.5*cos(9.31*lift-k),3.);
		float silk=soft(hair,.004+aa)*.73+soft(hair,.022)*.29;
		col+=jade*gate*silk*(.11+.67*wind+.34*note)*fine;
		for(int i=0;i<4;i++){
			float index=float(i)*2.357+s*.617+id;
			float u=fract(t*(1.05+.37*cos(index))+index);
			float nx=s*(.024+(.19+.114*sin(index*9.))*(1.-u)*(1.-.34*fill));
			float ny=mix(-.253+.105*cos(index*13.),h*.84,u)+.062*sin(8.*u+index);
			float grain=soft(x-nx,.009+aa)*soft(y-ny,.012+.013*u+aa);
			col+=pearl*grain*sin(PI*u)*(.22+.46*wind+.31*note)*fine;
		}
	}
	float tip=y-h;
	float point=soft(x,.032)*soft(tip,.039);
	float flash=soft(x,.102)*soft(tip,.013+aa)+soft(x,.009+aa)*soft(tip,.14);
	col+=pearl*(point*(.32+.24*wind)+note*(.50*flash+.61*point));
	col+=jade*note*soft(x,.089)*soft(tip,.117)*.58;
	ALBEDO=col*condense.z;
	ALPHA=1.;
}
