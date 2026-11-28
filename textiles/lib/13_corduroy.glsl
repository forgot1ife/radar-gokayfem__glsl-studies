#version 300 es
// Corduroy | wide ochre wales, cut ends and a diagonal turned hem.
// WebGL2: draw a fullscreen triangle and set uResolution to the framebuffer size in pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
float square(float x) { return x*x; }
const float TAU = 6.28318530718;
vec2 field() { return (2.0*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y)); }
mat2 turn(float a) { return mat2(cos(a),sin(a),-sin(a),cos(a)); }
float cover(float d) { float w=max(fwidth(d)*0.55,0.00015); return 1.0-smoothstep(-w,w,d); }
float hash(vec2 p) { vec3 v=fract(p.xyx*vec3(.1031,.11369,.13787)); v+=dot(v,v.yzx+19.19); return fract((v.x+v.y)*v.z); }
float wave(float a) { return cos(a)*exp(-0.14*square(min(fwidth(a),12.0))); }
float linen(vec2 p) {
    vec2 t=p*vec2(56.,68.);
    float over=mod(floor(t.x)+floor(t.y),2.);
    return .88+.075*mix(wave(t.x*TAU),wave(t.y*TAU),over)+.05*hash(floor(t));
}
float box(vec2 p,vec2 size,float r) {
    vec2 q=abs(p)-size+r;
    return length(max(q,0.))+min(max(q.x,q.y),0.)-r;
}

vec3 cord(vec2 p){
    float fold=.28*sin(2.6*p.y+.8*p.x)+.095*sin(4.1*p.x-p.y);
    float u=(p.x+.050*sin(2.6*p.y+p.x)+.013*sin(5.*p.y-p.x))*8.8;
    float q=fract(u+.5)-.5;
    float yarn=hash(vec2(floor(u+.5),3.));
    q+=.007*wave(187.*p.y+5.*yarn)+.010*wave(96.*p.y+yarn);
    float dome=sqrt(max(0.,1.-square(clamp(q/.44,-1.,1.))));
    float diffuse=.49+.47*dome-.43*q*dome;
    float fiber=.5+.5*wave(233.*p.y+3.*sin(62.*p.x)+2.*sin(48.*p.y+p.x));
    vec3 base=vec3(.29,.175,.085)*linen(p);
    vec3 rib=vec3(.82,.515,.237)*diffuse+vec3(.17,.13,.075)*pow(dome,4.);
    float fleck=hash(floor(vec2(u*19.,p.y*217.)));
    float cut=.5+.5*wave(740.*p.x+3.*sin(195.*p.y)+2.*q+7.*yarn);
    float tips=smoothstep(.73,.98,fleck)*(.5+.5*cut);
    rib*=(.86+.11*fiber+.052*cut+.066*yarn);
    rib+=vec3(.14,.10,.055)*tips*dome;
    return mix(base,rib,cover(abs(q)-.441))*(.88+.21*fold);
}
void main(){
    vec2 p=turn(.15)*field();
    float hem=p.y+.56+.22*p.x+.025*sin(p.x*3.);
    vec3 c=cord(p);
    c*=1.-.52*exp(-max(hem,0.)*36.);
    vec3 facing=cord(turn(.86)*p+vec2(.3,.2))*(1.+.15*exp(-abs(hem)*45.));
    c=mix(c,facing,cover(hem));
    float thread=box(vec2(mod(p.x,.092)-.046,hem+.044),vec2(.027,.0042),.004);
    c=mix(c,vec3(.94,.74,.46),cover(thread));
    fragColor=vec4(c,1.);
}
