shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
uniform sampler2D paper:filter_linear_mipmap,repeat_disable;
instance uniform vec4 script;

void fragment() {
	float v=UV.y;
	float q=script.x;
	float out_=smoothstep(.015,.281,script.y);
	float head=mix(smoothstep(.24,1.,q),1.,out_);
	float reveal=1.-smoothstep(head-.01,head+.066,v);
	float tip=exp2(-92.*abs(head-v))*(1.-step(.999,head));
	float ink=texture(paper,UV).a;
	float outline=.0;
	for(int i=0;i<5;i++){
		float a=float(i)*1.256637;
		outline=max(outline,texture(paper,UV+vec2(.024,.011)*vec2(cos(a),sin(a))).a);
	}
	float dry=smoothstep(.05,.78,ink);
	float chime=1.-smoothstep(.0,.149,abs(q-max(1.,script.z)));
	float pulse=(.48*chime+tip)*(1.-.61*script.w);
	vec3 vermilion=mix(vec3(.28,.009,.001),vec3(.87,.078,.004),dry);
	vec3 ochre=vec3(1.41,.866,.27)+vec3(.31,.36,.67)*pulse;
	ALBEDO=mix(vermilion,ochre,dry)+pulse*ink*.28;
	ALPHA=max(dry,.82*outline)*reveal*smoothstep(.19,.43,q)*(1.-out_);
}
