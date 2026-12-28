shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
instance uniform vec2 light_age;
void fragment() {
    float t=light_age.x;
    vec2 q=2.*UV-1.;
    float r=length(q);
    float phase=smoothstep(.324,.522,t)*(1.-smoothstep(.84,1.096,t));
    float fire=.49*exp2(-pow(abs(t-.708)*12.,2.))+1.22*exp2(-pow(abs(t-.894)*19.,2.));
    vec2 n=vec2(cos(.86+t*.72),sin(.86+t*.72));
    vec2 u=vec2(dot(q,n),dot(q,vec2(-n.y,n.x)));
    float ray=exp2(-abs(u.x)*108.)*exp2(-abs(u.y)*7.);
    float crossray=exp2(-abs(u.y)*109.)*exp2(-abs(u.x)*4.);
    vec3 edge=vec3(1.89,.771,.099);
    float grain=exp2(-58.*r*r);
    vec3 bloom=edge*(.56*grain+.094*exp2(-6.*r*r));
    bloom+=vec3(1.3,.91,.42)*(.74*ray+crossray*1.35+exp2(-349.*r*r));
    ALBEDO=bloom*phase*(.48+1.15*fire)*(1.-.6*light_age.y);
    ALPHA=1.-smoothstep(.85,1.,r);
}
