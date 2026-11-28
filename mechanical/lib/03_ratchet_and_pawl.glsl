#version 300 es
// Ratchet and pawl | spring-loaded indexing lever
// WebGL2 fragment shader. Draw a fullscreen triangle with uResolution in framebuffer pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
const float PI=3.141592654, TAU=6.283185307;
const vec3 steel=vec3(.46,.57,.64), bronze=vec3(.78,.43,.16), iron=vec3(.18,.24,.29);
vec3 color;
float pixel;
float box(vec2 p,vec2 b){vec2 q=abs(p)-b;return length(max(q,0.))+min(max(q.x,q.y),0.);}
float rod(vec2 p,vec2 a,vec2 b,float r){vec2 v=b-a;return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.))-r;}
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

void study(vec2 p){
    vec2 q=p-vec2(-.38,-.23);
    float r=length(q), a=atan(q.y,q.x+.000001);
    float t=fract((a-.77)*16./TAU);
    float tooth=min(t/.85,(1.-t)/.15);
    float wheel=r-(.88+.194*tooth);
    for(int i=0;i<5;i++){
        vec2 c=.54*vec2(cos(TAU*float(i)/5.),sin(TAU*float(i)/5.));
        wheel=max(wheel,.195-length(q-c));
    }
    metal(wheel,q,bronze,.027);
    ring(q,.79,.014,bronze*.63);ring(q,.35,.022,bronze*.87);metal(r-.28,q,iron,.029);bolt(q,.17);
    vec2 pivot=vec2(.99,.76), tip=vec2(.289,.446), elbow=vec2(.42,.75);
    float arm=min(rod(p,pivot,elbow,.115),rod(p,elbow,tip,.083));
    // Grind a flat locking face into the tapered tip.
    arm=max(arm,min(.405-p.y,.306-p.x));
    arm=min(arm,length(p-pivot)-.192);
    metal(arm,p,steel,.034);
    metal(rod(p,elbow+vec2(.06,0.),pivot,.032),p,iron,.01);
    bolt(p-pivot,.112);
    // Bent leaf spring pressing on the top face of the pawl.
    float leaf=min(rod(p,vec2(.43,.868),vec2(.78,1.08),.028),rod(p,vec2(.78,1.08),vec2(1.34,1.14),.028));
    metal(leaf,p,bronze,.012);metal(box(p-vec2(1.34,1.13),vec2(.13,.105))-.025,p,iron,.02);
    bolt(p-vec2(1.34,1.13),.073);
}
