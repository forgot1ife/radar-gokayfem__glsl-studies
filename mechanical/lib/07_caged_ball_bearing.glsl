#version 300 es
// Caged ball bearing | open deep-groove radial bearing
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
void study(vec2 p);
void main(){
    pixel=3.48/max(1.,min(uResolution.x,uResolution.y));
    vec2 p=(gl_FragCoord.xy-.5*uResolution)*pixel;
    float grit=fract(sin(dot(mod(gl_FragCoord.xy,251.),vec2(12.72,58.23)))*4137.);
    color=mix(vec3(.036,.053,.069),vec3(.125,.163,.18),exp(-.42*dot(p,p)))+.007*(grit-.5);
    study(p);fragColor=vec4(color,1.);
}

void study(vec2 p){
    p=rot(-.26)*p;
    p.y/=.88;
    float r=length(p),a=atan(p.y,p.x+.000001);
    float az=.7+.23*cos(2.*a+.7)+.09*cos(6.*a);
    ring(p,1.245,.14,steel*az);
    ring(p,1.354,.015,steel);ring(p,1.307,.006,steel*.72);
    ring(p,1.14,.034,iron);
    ring(p,.655,.124,steel*az);
    ring(p,.555,.019,steel);
    ring(p,.765,.034,iron);
    float channel=abs(r-.950)-.177;
    metal(channel,p,iron*(.60+.30*az),.018);
    float cage=abs(r-.951)-.132;
    for(int i=0;i<10;i++){
        float b=TAU*float(i)/10.;
        vec2 q=p-.951*vec2(cos(b),sin(b));
        float l=length(q);
        vec3 n=vec3(q/.183,sqrt(max(0.,1.-dot(q,q)/(.183*.183))));
        float k=dot(n,normalize(vec3(-.45,.65,.76)));
        vec3 ball=steel*(.23+.58*max(0.,k)+.72*exp(-sq((k-.85)*9.))+.19*n.z);
        paint(l-.183,ball);
        cage=max(cage,.172-l);
    }
    metal(cage,p,bronze*az,.018);
    for(int i=0;i<10;i++){
        float b=TAU*(float(i)+.5)/10.;
        vec2 q=p-.951*vec2(cos(b),sin(b));
        metal(length(q)-.049,q,chrome(q.y/.05,bronze),.008);
    }
}
