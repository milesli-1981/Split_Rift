shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, blend_add;
#include "res://rift/presentation/immortal.gdshaderinc"
uniform vec3 ink : source_color=vec3(1.);
uniform int role=0;
instance uniform float span=0.;
instance uniform vec4 focus_points;
varying float energy;
varying float seed;
varying vec2 at;

// Flecks of gold travel through space independently of the painted figure.
// The same deterministic paths play forwards after a replay seek.
void vertex(){
    float t=verse.x;
    float idx=float(INSTANCE_ID);
    vec3 rn=fract(sin(vec3(idx+1.,idx+91.,idx+32.)*vec3(1.6,5.1,3.7))*438.13);
    seed=rn.x;
    float a=rn.x*TAU+.19*sin(rn.y*13.);
    vec2 dir=vec2(cos(a),sin(a));
    vec2 local=dir*sqrt(rn.z);
    vec2 pos;
    float length_=2.2+rn.y*3.53;
    float tilt=a;
    float alpha=1.;
    if(mod(idx,4.)==.0){
        float flight=clamp(t/(.33+rn.z*.41),0.,1.);
        pos=verse.yz+dir*(52.+(1.-pow(1.-flight,2.))*(145.+rn.y*555.));
        alpha=1.-smoothstep(.21,1.,flight);
        length_*=1.36+5.*(1.-flight);
    } else {
        vec2 canopy=seal_at.zw+span*(local*.52+vec2(.056*sign(cos(a)),.052));
        vec2 breeze=vec2(sin(t*2.5+13.*seed),cos(t*4.1+22.*seed));
        float flight=smoothstep(-.03+.2*rn.z,.492+.36*rn.y,t);
        float back=smoothstep(1.22+rn.y*.43,2.156+rn.z*.392,t);
        vec2 curl=vec2(-local.y,local.x);
        pos=mix(verse.yz,canopy,flight)+curl*(121.*sin(PI*flight));
        pos+=breeze*17.+vec2((t-.3)*36.*local.y,-75.*(t-.6)*rn.y);
        pos=mix(pos,seal_at.xy,back)+curl*(107.*sin(PI*back));
        vec2 motion=mix(canopy-verse.yz,seal_at.xy-canopy,back);
        tilt=atan(motion.y,motion.x+.001);
        length_*=1.12+2.31*sin(PI*back)+1.76*sin(PI*flight);
        alpha=smoothstep(.03,.28,flight)*(1.-smoothstep(.774,1.,back));
        alpha*=.55+.4*sin(t*11.+idx)+.31*sin(PI*back);
        if(role==0 && length(local*vec2(1.8,1.)-vec2(0.,-.57))<.39)alpha*=.13;
    }
    if(role==1)alpha*=.202*smoothstep(.32,.57,t);
    float width=1.57+rn.x*2.12;
    if(idx>=426. && INSTANCE_CUSTOM.z>.0){
        float life=t-INSTANCE_CUSTOM.z;
        float u=clamp(life/(.201+.197*rn.z),.0,1.);
        float j=floor((idx-426.)/32.);
        tilt=INSTANCE_CUSTOM.w+(.79+rn.y*.45)*(j-2.);
        vec2 jet=vec2(cos(tilt),sin(tilt));
        pos=INSTANCE_CUSTOM.xy+jet*((1.-pow(1.-u,2.))*(31.+62.*rn.x));
        pos.y+=34.*u*u;
        length_=(j==2.?105.:39.)*(1.-u)+4.;
        width=(j==2.?6.3:4.2)*(1.-u);
        alpha=step(0.,life)*(1.-smoothstep(.02,.95,u));
        alpha*=smoothstep(31.,90.,length(pos-seal_at.xy));
        if(role==0)alpha*=smoothstep(67.,142.,length(pos-focus_points.zw));
        if(role==1){length_*=.537; width*=.66; alpha*=.522;}
    }
    vec2 p=VERTEX.xy*vec2(length_,width);
    at=pos+mat2(vec2(cos(tilt),sin(tilt)),vec2(-sin(tilt),cos(tilt)))*p;
    VERTEX=vec3((at.x-400.)*.01,(450.-at.y)*.01,.41*(rn.z-.5));
    if(role==0)alpha*=smoothstep(29.,83.,length(pos-focus_points.xy));
    energy=alpha*(1.-.45*verse.w);
}
void fragment(){
    if(at.x<3. || at.x>797. || at.y<68.)discard;
    vec2 pt=2.*UV-1.;
    float spark=1.-smoothstep(.18,1.,length(pt));
    ALBEDO=(ink*1.64+vec3(.53,.43,.211)*seed)*spark*energy;
    ALPHA=1.;
}
