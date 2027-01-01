shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
// All pixels come from two registered original paintings. Each rigid piece
// retains its own pivot, pixel density and depth on the shared deck.
uniform sampler2D drawing : source_color,filter_linear_mipmap,repeat_disable;
uniform int kind;
instance uniform vec4 region;
instance uniform vec4 light;
instance uniform float visibility_gain=1.;
float band(float x,float lo,float hi,float a){
	return smoothstep(lo-a,lo+a,x)*(1.-smoothstep(hi-a,hi+a,x));
}
float finger(vec2 p,vec2 a,vec2 b,float r){
	vec2 d=b-a;
	float h=clamp(dot(p-a,d)/dot(d,d),0.,1.);
	return 1.-smoothstep(r-1.7,r+1.3,length(p-a-d*h));
}
float hand_mask(vec2 p){
	// Wrist, palm, and the separate contact fingers. The painted soundboard
	// below them is kept fixed as each finger clears the strings.
	float palm=band(p.x,445.,565.,2.)*band(p.y,610.+.08*(p.x-492.),665.+.30*(p.x-512.),4.);
	float z=finger(p,vec2(539.,644.),vec2(591.,655.),24.);
	z=max(z,finger(p,vec2(597.,657.),vec2(611.,703.),9.2));
	z=max(z,finger(p,vec2(580.,648.),vec2(589.,679.),11.7));
	z=max(z,finger(p,vec2(563.,652.),vec2(574.,687.),10.7));
	z=max(z,finger(p,vec2(528.,651.),vec2(555.,684.),9.5));
	return max(palm,z);
}
float stopping(vec2 p){
	float a=finger(p,vec2(833.,716.),vec2(941.,677.),21.);
	float b=finger(p,vec2(877.,715.),vec2(971.,671.),18.);
	return max(a,b)*band(p.y,644.,730.,4.)*band(p.x,814.,990.,3.);
}
void fragment(){
	bool player=kind==2 || (kind>=3 && kind<=5);
	vec2 sheet=player?vec2(1536.,1024.):vec2(1024.,1536.);
	vec2 pix=region.xy+UV*region.zw;
	vec2 p=pix/sheet;
	vec4 art=texture(drawing,p);
	float alpha=clamp((art.a-.031)*1.067,0.,1.);
	vec3 col=art.rgb;
	float t=light.x;
	float show=light.y;
	float mask=1.;
	if(player){
		float throat=smoothstep(567.,689.,pix.x)*(1.-smoothstep(766.,838.,pix.x));
		float edge=299.+151.*smoothstep(470.,604.,pix.x)*(1.-smoothstep(759.,863.,pix.x))+93.*throat;
		float head=1.-smoothstep(edge-32.,edge+4.,pix.y);
		if(kind==3)mask=head;
		else{
			float right=hand_mask(pix);
			float left=stopping(pix);
			if(kind==4 || kind==5){
				mask=kind==4?right:left;
			}else{
				mask=smoothstep(edge-29.,edge+4.,pix.y);
				float border=685.5+.038*(pix.x-477.);
				float v=pix.y-border;
				float f=clamp(max(right,left),.0,1.);
				// The hand covers dark silk, until its tip reaches the lacquer.
				vec3 ground=mix(vec3(.045,.034,.021),vec3(.142,.053,.037),smoothstep(-1.,1.,v));
				float line=abs(fract((v-4.)*.119)-.5)*8.4;
				ground+=vec3(.56,.397,.223)*(1.-smoothstep(.37,1.24,line))*smoothstep(-1.,1.,v);
				col=mix(col,ground,f);
				float glint=exp2(-abs(v-13.)*.145)*band(pix.x,506.,1280.,60.);
				col+=vec3(.74,.432,.17)*glint*light.z*(.73+.27*cos(48.*t-.028*pix.x));
			}
		}
	}else{
		float hem=608.+255.*smoothstep(54.,195.,abs(pix.x-491.));
		float tassel=band(pix.x,130.,182.,1.2)*band(pix.y,311.,470.,.86);
		float index=finger(pix,vec2(298.,244.),vec2(342.,253.),10.9);
		if(kind==6)mask=smoothstep(hem-14.,hem+11.,pix.y);
		if(kind==0){
			mask=(1.-smoothstep(hem-16.,hem+10.,pix.y))*(1.-tassel);
			float ring=finger(pix,vec2(332.,250.),vec2(348.,253.),7.);
			alpha*=1.-ring*index;
		}
		if(kind==1)mask=tassel;
		if(kind==7)mask=index;
		col+=vec3(.028,.052,.071)*light.w*(1.-smoothstep(.18,.55,p.y));
	}
	float edge_light=clamp(.15+.79*p.x-.27*p.y,.0,1.);
	col*=mix(vec3(.916,.946,1.085),vec3(1.21,1.111,.97),edge_light);
	col+=vec3(.021,.024,.053)*(.49+.62*p.y);
	float density=alpha*mask*show*visibility_gain;
	if(density<.004)discard;
	ALBEDO=col;
	ALPHA=clamp(density*(.959-.119*smoothstep(.72,1.,p.y)),.0,1.);
}
