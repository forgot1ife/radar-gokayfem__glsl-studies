#version 300 es
// Involute gear pair | 20-tooth wheel and 14-tooth pinion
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
float sq(float x){return x*x;}
vec3 chrome(float n,vec3 tint){
    return tint*(.42+.32*(1.-n)+.78*exp(-sq((n+.42)*4.))+.37*exp(-sq((n-.73)*8.)));
}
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

float involute(float a){return tan(a)-a;}
void gear(vec2 p,float pitch,float teeth,float phase,vec3 mat,int spokes){
    float r=length(p), a=atan(p.y,p.x+.000001)-phase;
    float m=2.*pitch/teeth, baseR=pitch*cos(.349066);
    // Circular backlash is split equally between the two members.
    float local=abs(mod(a+PI/teeth,TAU/teeth)-PI/teeth);
    float pressure=acos(clamp(baseR/max(r,.001),0.,1.));
    float halfWidth=(PI*.484)/teeth+involute(.349066)-involute(pressure);
    float profile=min(r-(pitch-1.25*m),max(r-(pitch+m),(local-halfWidth)*r));
    float s=float(spokes);
    float spoke=abs(sin(.5*s*a))*r/(.5*s)-.062;
    float wheel=max(profile,min(r-.26,min(spoke,pitch*.72-r)));
    metal(wheel,p,mat,.018);
    float faceBand=max(wheel,abs(r-(pitch-.55*m))-.034);
    metal(faceBand,p,mat*.91,.009);
    ring(p,pitch*.76,.012,mat*.75);
    metal(r-.205,p,chrome(p.y/.21,mat),.014);
    bolt(p,.115);
}
void study(vec2 p){
    p=rot(-.22)*p;
    gear(p-vec2(-.62,0.),.88,20.,0.,steel,5);
    gear(p-vec2(.876,0.),.616,14.,PI-PI/14.,bronze,4);
}
