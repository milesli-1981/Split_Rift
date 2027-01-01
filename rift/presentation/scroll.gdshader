shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled;
#include "res://rift/presentation/immortal.gdshaderinc"
#include "res://rift/presentation/prime_wave.gdshaderinc"
uniform sampler2D vision : source_color, filter_linear_mipmap, repeat_disable;
uniform int role=0;

// The mountains, palanquin, dragon and moon remain stationary as painted.
// Their masks are cut by different paths through the moving cloud cover.
void fragment() {
    float t=verse.x;
    vec2 pt=UV*vec2(800.,900.);
    vec2 uv=vec2(UV.x,(pt.y-86.)/800.);
    vec2 q=uv-vec2(.5,.46);
    vec2 d=(pt-verse.yz)/800.;
    float n=mist(uv*vec2(7.,12.)+vec2(.57,-1.31)*t);
    float r=length(d);
    float front=r+.086*n;
    vec3 path=vec3(0.);
    vec2 paper_uv=uv;
    bool sweep=role==0 && t>.841 && t<1.69;
    if(sweep) {
        path=pressure(pt,t);
        float part=arc_time(path.y,.0,.127,.532,.693)*wisp(path.x-31.,123.);
        float slide=tanh((path.x-25.)*.037);
        vec2 outward=normalize(vec2(-path.z,1.));
        paper_uv-=outward*slide*part*(.033+.023*n)*(1.-.87*verse.w);
    }
    vec3 c=texture(vision,paper_uv).rgb;
    vec3 gold=vec3(1.57,.674,.153);
    vec3 rim=gold;
    float shine=0.;
    float paper=.91;
    float erode=uv.y;
    if(role==0) {
        front=.46*r+.418*(1.-uv.y)+.126*(uv.x-.5)+.17*n;
        // Suppress the central sword behind the crown of the golden figure.
        float veil=wisp(q.x,.18)*smoothstep(.125,.334,t);
        c=mix(c*.62,vec3(.008,.031,.046),.25+.71*veil);
        c+=vec3(.016,.082,.071)*wisp(length(q)-.39,.13)*n;
        if(sweep)c=open_sky(c,pt,path,t);
        paper=.90;
        erode=1.-uv.y;
    } else if(role==1) {
        // The moving sedan has its own geometry. Retain only the grain
        // and smoke of the old painting, and open a path to the red moon.
        vec2 at=(pt-vec2(389.,286.))/186.;
        float disk=length(at);
        float mottle=mist(uv*11.+n*.51);
        vec3 sky=mix(vec3(.008,.012,.027),vec3(.062,.026,.059),n);
        float fuzz=1.-smoothstep(.934,1.068,disk+.051*mottle);
        vec3 earth=vec3(.065,.009,.027)*exp(-disk*.96);
        vec3 moon=vec3(.411,.048,.026)*(.26+.79*mottle+.135*n)*fuzz;
        vec3 grain=texture(vision,vec2(.251,.064)+uv*vec2(.203,.094)).rgb;
        moon+=grain*vec3(.071,.022,.023)*fuzz;
        c=sky+moon+earth+vec3(.193,.029,.018)*wisp(disk-1.,.209)*n;
        float haze=mist(vec2(uv.x*4.1-.31*t,uv.y*12.3+.42*n));
        c=mix(c,vec3(.052,.023,.043),smoothstep(.416,.85,haze)*.72);
        rim=vec3(.587,.027,.037);
        front=.311+.28*uv.y+.316*n;
        paper=.924;
        erode=abs(uv.x-.5)*2.;
    } else if(role==2) {
        front=.60*uv.y+.165*abs(q.x)+.16*n+.073*cos(uv.x*26.+3.);
        float lightning=smoothstep(.08,.28,c.b)*wisp(uv.y-.563,.24);
        shine=(wisp(t-.37,.048)+wisp(t-.764,.037)+wisp(t-1.03,.063))*lightning;
        c+=vec3(.64,.47,1.46)*shine;
        rim=vec3(1.34,.91,1.74);
    } else if(role==3) {
        float angle=atan(q.x,q.y+.00001);
        front=1.37*length(q)+.116*cos(9.*angle)+.158*n;
        c*=.84;
        c+=gold*wisp(length(uv-vec2(.5,.503)),.062)*(.42+.23*sin(11.*t));
        rim=vec3(.94,1.15,.48);
        erode=1.-length(q);
    } else if(role==4) {
        float angle=atan(q.y,q.x+.00001);
        front=.15+1.1*length(q)+.085*sin(3.*angle+8.*length(q))+.12*n;
        // Leave the mountains and gold wash around the physical furnace.
        float screen=1.-smoothstep(.33,.77,length(q*vec2(1.17,.92)+vec2(0.,.27)));
        c=mix(c,vec3(.017,.043,.062)+vec3(.102,.049,.016)*n,screen*.97);
        float coal=smoothstep(.095,.57,c.r-c.b);
        c*=.87+.32*coal*(.76+.51*sin(9.*t-54.*length(q)+4.*n));
        rim=vec3(.324,1.53,1.41);
    } else {
        float tide=.15*sin(uv.x*7.-2.8*t);
        front=.812*(1.-uv.y)+tide+.21*n;
        c*=.864;
        c+=vec3(.082,.22,.344)*wisp(uv.y-.55-tide,.081)*n;
        rim=vec3(.54,1.14,1.58);
        erode=uv.y+.32*uv.x;
    }
    // Locally expose the impact against the painted plate, keeping the
    // horizon and both players' projection unchanged.
    if(role>0) {
        float at=role==1?.783:(role==2?.518:(role==3?.734:(role==4?.601:.874)));
        float hit=wisp(t-at,.147);
        if(role==4)hit*=.096+.42*smoothstep(at,at+.066,t);
        vec2 loc=pt-vec2(400.,role==4?337.:510.);
        float dist=length(loc);
        float wake=dist-(t-at)*973.;
        float live=arc_time(t,at-.07,at+.043,at+.264,at+.576)*(1.-.76*verse.w);
        c*=1.-(.36*hit+.22*live)*(1.-.6*verse.w);
        if(role==4)c+=gold*(.64*hit*wisp(dist,109.)+live*wisp(wake,31.+29.*n)*n*.62);
        if(role==1)c+=rim*live*wisp(wake-39.*n,15.)*n*.43;
        if(role==3)c+=rim*live*wisp(dist,116.)*n*.54;
    }
    float time_in=(role==1?.547:.324);
    float edge=1.32*smoothstep(-.073,time_in,t)-front;
    float outedge=1.23-.42*erode-.48*n-1.44*smoothstep(1.32,2.22,t);
    float k=min(edge,outedge);
    float ink=smoothstep(-.111,.126,k);
    float outline=(1.-smoothstep(.002,.089,abs(k)))*n;
    c+=rim*outline*(1.-.76*verse.w)*.53;
    float margins=smoothstep(.0,.051,uv.y)*(1.-smoothstep(.808,.989,uv.y));
    float pilot=.70+.3*smoothstep(49.,187.,length(pt-seal_at.xy));
    float density=paper*(1.-.39*verse.w)*pilot;
    ALBEDO=c;
    ALPHA=clamp(margins*ink*density,0.,1.);
}
