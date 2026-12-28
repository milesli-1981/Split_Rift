shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled, shadows_disabled;
instance uniform vec2 pace=vec2(.0);
varying vec4 stream;
void vertex(){
	vec4 origin=MODELVIEW_MATRIX[3];
	float size=length(MODELVIEW_MATRIX[0].xyz);
	float dist=length((MODELVIEW_MATRIX*vec4(INSTANCE_CUSTOM.xyz,.0)).xy)/max(.00001,size);
	float open=INSTANCE_ID==0?1.:smoothstep(.077,.122,dist);
	stream=vec4(pace.x+float(INSTANCE_ID)*.393,INSTANCE_CUSTOM.w*open,min(1.,float(INSTANCE_ID)),pace.y);
	origin.xy+=VERTEX.xy*size;
	origin.z+=size*.083;
	POSITION=PROJECTION_MATRIX*origin;
}
void fragment(){
	vec2 p=UV-.5;
	float halt=stream.w;
	float t=stream.x;
	float star=stream.z;
	float r=length(p);
	float glow=exp2(-r*(11.+star*3.));
	float core=exp2(-r*(21.+star*5.));
	float smoke=0.;
	for(int j=0;j<2;j++){
		float dir=1.-2.*float(j);
		vec2 v=p-vec2(dir*.011,-.097);
		float bend=.039*sin(13.*v.y+dir*2.14+t*3.);
		v.x+=bend+.04*dir*sin(v.y*23.+t*3.348);
		smoke+=exp2(-abs(v.x)*53.-abs(v.y)*11.)*smoothstep(-.37,-.05,p.y)*(1.-smoothstep(.0,.146,p.y));
	}
	vec3 teal=vec3(.027,.632,.704);
	vec3 color=teal*(glow*.52+smoke*.65*(1.-halt))+vec3(.135,.728,.872)*core*.65;
	// Sparse cinders lift out of the lanterns, with no looping texture.
	float dust=.0;
	for(int j=0;j<3;j++){
		float h=float(j);
		float u=fract(t*(.437+h*.063)+h*.339);
		vec2 speck=p-vec2(.12*sin(t*1.43+h*3.14+u*2.)+.07*cos(h*5.+u*5.),-.018-u*.385);
		dust+=exp2(-length(speck*vec2(1.,.71))*127.)*sin(3.14159*u);
	}
	color+=vec3(.38,1.15,1.07)*dust*(1.-halt);
	ALBEDO=color*stream.y;
	ALPHA=(1.-smoothstep(.34,.499,r))*(1.-halt*.484);
}
