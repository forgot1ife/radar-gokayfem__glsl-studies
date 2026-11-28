#version 300 es
// Mating screw threads | longitudinal section through a bronze coupling
// WebGL2 fragment shader. Draw a fullscreen triangle with uResolution in framebuffer pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
const float PI=3.141592654, TAU=6.283185307;
const vec3 steel=vec3(.46,.57,.64), bronze=vec3(.78,.43,.16), iron=vec3(.18,.24,.29);
vec3 color;
float pixel;
mat2 rot(float a){ return mat2(cos(a),sin(a),-sin(a),cos(a)); }
float box(vec2 p,vec2 b){vec2 q=abs(p)-b;return length(max(q,0.))+min(max(q.x,q.y),0.);}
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
void study(vec2 p);
void main(){
    pixel=3.48/max(1.,min(uResolution.x,uResolution.y));
    vec2 p=(gl_FragCoord.xy-.5*uResolution)*pixel;
    float grit=fract(sin(dot(mod(gl_FragCoord.xy,251.),vec2(12.72,58.23)))*4137.);
    color=mix(vec3(.036,.053,.069),vec3(.125,.163,.18),exp(-.42*dot(p,p)))+.007*(grit-.5);
    study(p);fragColor=vec4(color,1.);
}

float thread(float x){return clamp(1.22-2.65*abs(fract(x/.225)-.5),0.,1.);}
void study(vec2 p){
    p=rot(-.31)*p;
    float helicalX=p.x+.225/TAU*asin(clamp(p.y/.43,-1.,1.));
    float crest=thread(helicalX);
    float radius=.305+.125*crest;
    float shaft=max(abs(p.y)-radius,max(-1.34-p.x,p.x-1.45+.13*abs(p.y)));
    float phase=fract(helicalX/.225);
    vec3 flank=chrome(p.y/.43,steel)*(.55+.48*smoothstep(.03,.49,phase)-.35*smoothstep(.54,.91,phase));
    metal(shaft,p,flank,.014);
    vec2 h=p-vec2(-1.39,0.);
    float head=box(h,vec2(.175,.56))-.028;
    float facet=h.y>.29?1.38:(h.y<-.29?.64:1.);
    metal(head,h,steel*(.58*facet),.023);
    // Section hatching exposes the matching roots and crests on the female part.
    vec2 sleeve=p-vec2(.43,0.);
    float outer=box(sleeve,vec2(.57,.72))-.045;
    float bore=.326+.125*thread(helicalX);
    float section=max(outer,bore-abs(p.y));
    float hatchPhase=(p.x-p.y)*83.;
    float hatch=smoothstep(.65,.95,cos(hatchPhase))*(1.-smoothstep(.6,2.8,fwidth(hatchPhase)));
    metal(section,p,bronze*(1.-.22*hatch),.026);
    metal(max(outer,.651-abs(p.y)),p,chrome(abs(p.y)*9.-6.,bronze),.01);
}
