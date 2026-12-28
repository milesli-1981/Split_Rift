shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix, fog_disabled;
// Orthographic integration in the mount's own coordinates. Its silhouette,
// ambient occlusion and optical depth all change with the camera angle.
uniform sampler3D field : repeat_enable, filter_linear;
uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 soot : source_color;
uniform vec3 dye : source_color;
uniform vec3 silk : source_color;
uniform vec3 thread : source_color;
uniform float spirit=1.0;
uniform float spread=1.0;
instance uniform vec4 phase; // time, wind-up, strike, cheap path
instance uniform vec4 escort=vec4(0.); // moving parasol shade in the bride's mist
instance uniform vec4 flow; // filtered horizontal wake, speed, steering
varying vec3 start_at;
varying vec3 ray;
varying float units;
const vec3 half_box=vec3(1.75,0.77,1.87);
const vec3 offset=vec3(0.0,0.129,-0.384);

void vertex() {
	start_at=VERTEX*half_box*2.0;
	VERTEX=start_at+offset;
	ray=-normalize(vec3(MODELVIEW_MATRIX[0].z,MODELVIEW_MATRIX[1].z,MODELVIEW_MATRIX[2].z));
	units=length(MODELVIEW_MATRIX[1].xyz);
}

float billow(vec3 p,vec3 scale){
	vec3 d=p*scale;
	float f=max(1.0-dot(d,d),0.0);
	return f*f;
}

void fragment(){
	float raw_z=textureLod(depths,SCREEN_UV,0.).r;
	vec4 scene=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,raw_z,1.0);
	float depth=(VERTEX.z-scene.z/scene.w)/max(.001,units);
	vec3 remain=(half_box-sign(ray)*start_at)/max(abs(ray),vec3(.00001));
	float distance_=min(depth,min(remain.x,min(remain.y,remain.z)));
	if(distance_<=.001)discard;
	float t=phase.x;
	float pulse=phase.y;
	float burst=phase.z;
	float swift=flow.z;
	float drag=flow.w;
	float radius=spread*(.971+.07*pulse+.115*burst);
	float swell=1.+.087*sin(t*.79);
	vec2 wind=flow.xy;
	float step_count=clamp(ceil(distance_/.059),5.,phase.w>.5?15.:39.);
	float step_length=distance_/step_count;
	vec3 yaw=vec3(sin(.73*t),cos(.97*t+.49),sin(1.71*t));
	vec3 drift=vec3(.076*t,-.094*t,.19*t);
	vec3 start=start_at+offset;
	vec3 total=vec3(0.0);
	float alpha=.0;
	for(int i=0;i<39;i++){
		if(float(i)>=step_count||alpha>.992)break;
		vec3 p=start+ray*((float(i)+.5)*step_length);
		if(p.y<-.43||p.y>.77)continue;
		// The underside trails the hips. Old smoke drifts a little longer
		// than the fresh wisps each time the rider changes course.
		float age=clamp(.21-.41*p.y-.65*p.z+.12*abs(p.x),0.,1.);
		p.xz=(p.xz+wind*age)/radius;
		p.z+=.093;
		p.z/=1.+(.23*swift+.21*burst)*age;
		if(abs(p.x)>1.39||p.z>1.19||p.z< -1.8)continue;
		// Twist the wake in the direction of the last turn.
		p.x+=drag*.17*age*age;
		p.y+=.029+.023*yaw.z-.046*p.x*yaw.x;
		vec3 n=textureLod(field,p*.431+drift*.56,0.).rgb-.5;
		vec3 v=p+.39*n;
		float curl=dot(v.xz,v.xz);
		vec3 u=vec3(v.x-v.z*.59*(1.-curl),v.y,v.z+v.x*.59*(1.-curl));
		vec4 f=textureLod(field,u*.69+drift*.86+.23*n,0.)-.5;
		vec4 detail=textureLod(field,(u+f.xyz*.11)*1.59+drift,0.)-.5;
		vec3 w=p+vec3(.42,.22,.36)*n+vec3(.26,.13,.2)*f.xyz+detail.xyz*.058;
		float side=sign(w.x+.0001);
		float corner=abs(w.x);
		float body=billow(w,vec3(1.35,3.64,1.37));
		float left=billow(w-vec3(-.477,.046+.053*yaw.y,-.06),vec3(1.96,3.44,1.83));
		float right=billow(w-vec3(.475,.04+.058*yaw.x,.117),vec3(2.09,3.89,2.02));
		float tail=billow(w-vec3(.02,-.03,-.568),vec3(1.48,3.96,1.24));
		vec3 wings=vec3(corner,w.y,w.z)-vec3(.71+.11*yaw.y*side,.16+.10*yaw.z*side,-.51-.25*side);
		wings.y-=max(.0,wings.x)*.43;
		wings.y+=.064*cos(7.*wings.x+side*1.71+2.07*t);
		float roll=billow(wings,vec3(2.09,3.58,1.7));
		float trailing=billow(w-vec3(.28*yaw.y,.09,-.95),vec3(1.97,3.69,1.43));
		// Loose, back-lit curls fold around the core as it rises.
		vec3 tongue=vec3(corner-.72,w.y-.075,w.z+.09);
		tongue.y-=.091*side*yaw.x+.091*sin(8.*tongue.x-.69*t);
		float arc=billow(tongue,vec3(1.79,7.07,3.31));
		float cloud=body*.91+left*.68+right*.66+tail*.51+roll*(.45+.24*spirit)+trailing*.27+arc*.38;
		cloud*=swell*clamp(.92+f.r*.71-n.y*.39,.51,1.3);
		float mist=billow(w-vec3(0.,.02,-.19),vec3(.78,2.31,.756));
		float ripple=f.z*.54+f.a*.32+detail.g*.27;
		float coverage=clamp(2.*cloud+.67*mist+ripple-.19,0.,1.);
		float fume=mix(.04,.25,coverage)*mist*(.75+f.x);
		float smoke=coverage*(cloud+fume)+.054*mist;
		if(smoke<.002) continue;
		float light=clamp(.57+w.y*2.38-.168*w.x+.15*w.z-.756*cloud-.58*n.y+.37*detail.z+.27*f.x,.0,1.);
		float surface=smoothstep(.04,.31,cloud)*(1.-smoothstep(.25,.87,cloud));
		float vein=1.-smoothstep(.009,.096,abs(ripple+cloud*.26-.11));
		float edge=surface*vein*clamp(.53+.64*f.z+.71*w.y,.0,1.);
		vec3 col=mix(soot,dye,smoothstep(.02,.57,light));
		col=mix(col,silk,clamp(light*light*1.18+edge*.4,.0,1.));
		float ember=.044*max(0.,ripple+.36)+.93*edge*edge;
		ember+=smoothstep(.21,.65,pulse)*.17*surface+.38*burst*surface;
		col+=thread*ember*(phase.w>.5?.36:1.);
		if(escort.w>.01){
			vec2 q=p.xz-escort.xy+.07*n.xz;
			vec2 rim=abs(q);
			float canopy=max(max(rim.x,rim.y),.7071*(rim.x+rim.y));
			float eclipse=1.-smoothstep(.392,.549,canopy);
			float edge_light=1.-smoothstep(.0,.047,abs(canopy-.464));
			col*=1.-eclipse*escort.w*(.27+.47*escort.z);
			col+=thread*edge_light*escort.z*.156*surface;
		}
		float density=(6.17+1.45*spirit)*step_length*smoke;
		density*=smoothstep(.0,.15,depth-(float(i)+.12)*step_length);
		float amount=(1.-exp(-density))*(1.-alpha);
		total+=col*amount;
		alpha+=amount;
	}
	if(alpha<.004)discard;
	ALBEDO=total/max(alpha,.001);
	ALPHA=min(.998,alpha);
}
