// All coordinates on this scroll use top-left 800 x 900 playfield space.
// Age comes from the duel, including replay seeks. No global TIME dependency.
instance uniform vec4 verse=vec4(0.); // seconds, cast x, cast y, reduced effects
instance uniform vec4 seal_at=vec4(0.); // present x/y and centre of the apparition
float ink_hash(vec2 p) {
    vec3 v=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    v+=dot(v,v.yzx+33.33);
    return fract((v.x+v.y)*v.z);
}
float cloud_ink(vec2 p) {
    vec2 q=floor(p);
    vec2 u=fract(p);
    u=u*u*(3.-2.*u);
    return mix(mix(ink_hash(q),ink_hash(q+vec2(1.,0.)),u.x),
               mix(ink_hash(q+vec2(.0,1.)),ink_hash(q+1.),u.x),u.y);
}
float mist(vec2 p) {
    mat2 m=mat2(vec2(1.66,1.27),vec2(-1.27,1.66));
    return .58*cloud_ink(p)+.286*cloud_ink(m*p+6.7)+.134*cloud_ink(m*m*p-2.1);
}
float wisp(float d,float width) {
    float a=d/width;
    return exp2(-a*a);
}
float arc_time(float t,float a,float b,float c,float d) {
    return smoothstep(a,b,t)*(1.-smoothstep(c,d,t));
}
