#version 300 es
// Toothed timing belt | synchronous drive with exposed belt teeth
// WebGL2 fragment shader. Draw a fullscreen triangle with uResolution in framebuffer pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
const float PI=3.141592654, TAU=6.283185307;
const vec3 steel=vec3(.46,.57,.64), bronze=vec3(.78,.43,.16), iron=vec3(.18,.24,.29);
vec3 color;
float pixel;
mat2 rot(float a){ return mat2(cos(a),sin(a),-sin(a),cos(a)); }
float coverage(float d){return 1.-smoothstep(-pixel*.65,pixel*.65,d);}
void paint(float d,vec3 c){color=mix(color,c,coverage(d));}
void metal(float d,vec2 p,vec3 tint,float bevel){
    vec2 g=vec2(dFdx(d),dFdy(d))/pixel;
    float edge=exp(-max(-d,0.)/bevel);
    float phase=p.y*380.+sin(p.x*7.);
    float brush=.014*sin(phase)*(1.-smoothstep(1.,3.14,fwidth(phase)));
    float face=.83+.14*cos(2.3*p.y+1.4*p.x)+brush;
    paint(d,tint*(face+.72*edge*dot(g,vec2(-.55,.83))));
}
void ring(vec2 p,float r,float w,vec3 tint){
    metal(abs(length(p)-r)-w,p,tint,.012);
}
void bolt(vec2 p,float r){
    float l=length(p);metal(l-r,p,steel,.012);
    float a=atan(p.y,p.x+.000001);
    paint(l*cos(mod(a,PI/3.)-PI/6.)-.46*r,vec3(.045,.065,.079));
}
void study(vec2 p);
void main(){
    pixel=3.48/max(1.,min(uResolution.x,uResolution.y));
    vec2 p=(gl_FragCoord.xy-.5*uResolution)*pixel;
    float grit=fract(sin(dot(mod(gl_FragCoord.xy,251.),vec2(12.72,58.23)))*4137.);
    color=mix(vec3(.036,.053,.069),vec3(.125,.163,.18),exp(-.42*dot(p,p)))+.007*(grit-.5);
    study(p);fragColor=vec4(color,1.);
}

const float R=.53, span=PI*R*.5;
void pulley(vec2 q,float phase){
    float r=length(q), a=atan(q.y,q.x+.000001);
    float profile=r-(R-.018+.036*clamp(1.5*cos(18.*(a-phase)), -1.,1.));
    for(int j=0;j<5;j++){
        float phi=TAU*float(j)/5.+phase;
        profile=max(profile,.099-length(q-.284*vec2(cos(phi),sin(phi))));
    }
    metal(profile,q,steel,.018);
    ring(q,.406,.016,iron);metal(r-.149,q,bronze,.018);bolt(q,.091);
}
void study(vec2 p){
    p=rot(.31)*p;
    pulley(p-vec2(-span,0.),0.);pulley(p-vec2(span,0.),0.);
    vec2 v=p-vec2(clamp(p.x,-span,span),0.);
    float d=length(v);
    float path;
    if(p.x>span)path=R*(PI*.5-atan(v.y,v.x));
    else if(p.x< -span)path=PI*R+2.*span+R*mod(1.5*PI-atan(v.y,v.x),TAU);
    else path=p.y<0.?PI*R+span-p.x:2.*PI*R+3.*span+p.x;
    float pitch=TAU*R/18.;
    float tooth=clamp(1.5*cos(TAU*path/pitch),-1.,1.);
    float belt=max(d-(R+.128),R-.009-.036*tooth-d);
    float weave=.026*cos(path*190.)*cos(d*180.)*(1.-smoothstep(.9,2.8,pixel*260.));
    metal(belt,p,vec3(.23,.235,.225)+weave,.014);
    paint(abs(d-(R+.091))-.008,bronze*.92);
    paint(abs(d-(R+.113))-.004,steel*.6);
}
