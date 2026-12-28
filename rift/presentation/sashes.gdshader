shader_type spatial;
render_mode unshaded,depth_draw_never,cull_disabled,fog_disabled;

#include "res://rift/presentation/immortal.gdshaderinc"
uniform int role=1;
instance uniform float strand=0.;
varying vec2 playfield;
varying float amount;
varying float twist;

// A ribbon is sampled along its length. Its two edges are independently
// shaped by the strand's phase, taper and roll.
vec2 curtain(float u, float t, float d, float j) {
    float progress=smoothstep(.014,.744,t);
    float pull=smoothstep(.45,1.52,t);
    vec2 base=mix(verse.yz,vec2(469.,431.),smoothstep(.0,.536,t));
    vec2 path=mix(base,vec2(420.+d*(318.-36.*j),734.-78.*j),u);
    path.x+=d*sin(u*PI)*(91.+38.*j+39.*sin(t*5.-u*5.+j));
    path.y+=sin(PI*u)*(65.+80.*sin(t*4.-7.*u+j*1.6))-pull*296.*u*u;
    return mix(base,path,progress);
}
vec2 plume(float u, float t, float i) {
    // Tips open around the fox's face. The lower tails spread first.
    float index=i-4.;
    float open=smoothstep(.01,.69,t);
    float angle=index*.536*open+.127*sin(t*3.6+i*.95)*u;
    float spread=sin(u*PI);
    vec2 axis=vec2(sin(angle),-cos(angle));
    vec2 pivot=mix(verse.yz,vec2(399.,510.),smoothstep(.01,.391,t));
    vec2 curl=vec2(-axis.y,axis.x)*spread*(49.*sin(t*4.4+u*4.9+i*.56)+28.*sin(i));
    float len=298.+38.*sin(t*1.96+i*.62)+46.*cos(angle);
    return pivot+open*(axis*(len*u)+curl);
}
vec2 forge(float u, float t,float d,float j) {
    // The draught comes up either side of the censer. Broken, climbing
    // eddies leave its bronze belly and the dragon inlay uncovered.
    float v=smoothstep(.0,.585,t);
    float phase=2.26*t-7.24*u+1.611*j;
    float curl=sin(phase)+.39*cos(1.83*phase+t);
    float breath=smoothstep(.44,1.,t);
    float trail=191.+62.*j+28.*curl+73.*sin(u*PI-.42);
    vec2 p=vec2(400.+d*(trail*smoothstep(-.18,.47,u)+22.*cos(u*7.+j)),656.-431.*u);
    p.y+=38.*sin(11.*u+2.94*j-4.838*t)+17.*cos(phase*2.);
    p.y-=u*(133.*breath+39.*j);
    p.x-=d*94.*u*u*breath;
    return mix(verse.yz,p,v);
}
vec2 chord(float u, float t, float i) {
    float hit=exp2(-4.3*t);
    float flap=sin(t*34.+i)*sin(u*PI);
    float sweep=smoothstep(.12,1.29,t);
    float arc=sweep*(84.+107.*sin(u*PI+.31));
    float h=mix(verse.z+29.,604.,smoothstep(.0,.421,t))+(i-3.)*(7.+sweep*15.);
    return vec2(17.+766.*u,h-arc+ (u-.5)*97.+hit*34.*flap+sweep*(51.*sin(6.56*u-2.2*t+i*.39)));
}
vec2 curve_at(float u, float t, float i, float d,float j){
    if(role==1)return curtain(u,t,d,j);
    if(role==3)return plume(u,t,i);
    if(role==4)return forge(u,t,d,j);
    return chord(u,t,i);
}

void vertex(){
    float i=strand;
    float d=1.-2.*mod(i,2.);
    float j=floor(i*.5);
    float delay=role==5?.15+.039*i:(role==3?.031*(4.-abs(i-4.)):.071*j);
    float t=verse.x-delay-(role==1?.444:.0);
    float length_in=smoothstep(.0,.54,t);
    float length_out=smoothstep(1.031,1.763,t);
    float u=mix(length_out*.876,1.,UV.x)*length_in;
    float spread=UV.y*2.-1.;
    float width=1.;
    if(role==1){
        width=(10.-4.6*j)*(.216+.784*abs(cos(9.3*u-3.7*t+1.309*i)));
        width*=.56+.44*sin(PI*u);
    }
    if(role==3){
        width=39.*pow(max(0.,sin(u*PI)),.69)*smoothstep(.181,.474,u)+.84;
    }
    if(role==4)width=(42.-j*7.)*(.186+.814*sin(u*PI))*(.739+.26*sin(u*16.+i-t*6.5));
    if(role==5){
        u=UV.x;
        width=3.3+4.8*smoothstep(.39,1.26,t);
    }
    vec2 at=curve_at(u,t,i,d,j);
    vec2 tangent=curve_at(u+.004,t,i,d,j)-at+vec2(.0001);
    vec2 side=normalize(vec2(-tangent.y,tangent.x));
    at+=side*spread*width;
    twist=cos(9.3*u-3.7*t+1.309*i);
    amount=arc_time(t,.01,.206,1.09,1.778)*(1.-.53*verse.w);
    playfield=at;
    VERTEX=vec3((at.x-400.)*.01,(450.-at.y)*.01,spread*.058*twist);
}

void fragment(){
    vec2 p=playfield;
    float u=UV.x;
    float h=abs(UV.y*2.-1.);
    float i=strand;
    float t=verse.x;
    float n=cloud_ink(vec2(11.*u-t*3.9,UV.y*21.+i));
    float fade=amount*arc_time(p.x,8.,43.,755.,791.)*arc_time(p.y,82.,142.,778.,856.);
    fade*=.19+.81*smoothstep(37.,112.,length(p-seal_at.xy));
    float edge=1.-smoothstep(.827,1.,h);
    vec3 color=vec3(.0);
    float alpha=0.;
    if(role==1) {
        float hem=wisp(h-.786,.047);
        float glint=wisp(twist-.27,.38);
        float fold=.241+.38*abs(twist)+.127*cos(h*9.)+.076*n;
        color=vec3(.932,.012,.021)*fold+vec3(1.,.463,.163)*(hem*(.314+.49*glint)+.174*glint);
        alpha=edge*.911*arc_time(u,.0,.073,.904,1.);
    }else if(role==3){
        float hairs=sin(h*48.+n+u*13.);
        float tip=smoothstep(.632,.931,u);
        float fire=wisp(u-.93+.027*n,.045);
        float silk=1.-smoothstep(.19,.96,h+.322*n-.16+.067*hairs);
        color=mix(vec3(.483,.239,.061),vec3(1.379,1.176,.817),.37+.34*silk+.21*tip+.079*hairs);
        color+=vec3(.926,.594,.27)*fire;
        alpha=silk*(.237+.426*tip)*smoothstep(.374,.682,u);
    }else if(role==4){
        vec2 f=vec2(u*12.-t*9.44+3.8*i,UV.y*4.33);
        float grain=mist(f+vec2(n*.378,n*1.41));
        float flow=mist(vec2(f.x*.47,UV.y*9.+1.5*grain+i));
        float scorch=h+.94*flow+.679*grain-.211*sin(8.53*u+2.61*i);
        float fire=1.-smoothstep(.533,1.346,scorch);
        float flecks=smoothstep(.725,.862,grain)*smoothstep(.272,.7,h);
        vec3 coal=mix(vec3(.414,.017,.002),vec3(.018,.205,.17),step(3.5,i));
        vec3 hot=mix(vec3(1.8,.537,.048),vec3(.215,1.026,.84),step(3.5,i));
        color=mix(coal,hot,smoothstep(.24,.742,fire));
        color+=vec3(1.19,.829,.436)*(pow(fire,3.)+.636*flecks);
        alpha=edge*(.783*fire+.379*flecks)*arc_time(u,.0,.231,.61,1.);
    }else{
        float strike=wisp(u-(t-.26-.028*i)*2.33,.071);
        float glint=wisp(h,.149);
        float spume=wisp(h-.515-.176*n,.122);
        float high=smoothstep(.492,.987,t);
        color=mix(vec3(.92,.637,.277),vec3(.2,.759,.923),high);
        color+=vec3(.79,1.,1.23)*(glint+strike+.41*spume);
        alpha=arc_time(u,.0,.115,.882,1.)*(.511*glint+.082*edge+.236*spume*high+.369*strike*edge);
    }
    ALBEDO=color;
    ALPHA=clamp(alpha*fade,0.,1.);
}
