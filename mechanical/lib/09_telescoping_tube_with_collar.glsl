#version 300 es
// Telescoping tube with collar | knurled locking sleeve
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

void tube(vec2 p,float x0,float x1,float r,vec3 tint){
    vec2 q=p-vec2((x0+x1)*.5,0.);
    float n=q.y/r;
    float grain=.013*sin(p.y*290.+1.4*sin(p.x*12.))*(1.-smoothstep(.9,2.8,pixel*290.));
    metal(box(q,vec2(.5*(x1-x0),r))-.012,p,chrome(n,tint)+grain,.016);
}
void study(vec2 p){
    p=rot(-.43)*p;
    tube(p,.75,1.61,.168,steel);
    tube(p,.93,1.01,.197,iron);
    tube(p,.04,.94,.235,steel);
    tube(p,-1.63,-.13,.348,vec3(.28,.38,.44));
    tube(p,-1.62,-1.51,.363,iron);
    tube(p,-.61,-.53,.366,bronze);
    tube(p,-.53,-.46,.382,iron);
    float n=clamp(p.y/.414,-1.,1.);
    float arc=asin(n);
    float cuts=min(abs(sin(49.*p.x+9.*arc)),abs(sin(49.*p.x-9.*arc)));
    float visibility=1.-smoothstep(.7,2.8,fwidth(49.*p.x)+9.*fwidth(arc));
    vec3 knurl=chrome(n,bronze)*mix(.91,.62+.47*smoothstep(.03,.52,cuts),visibility);
    metal(box(p-vec2(-.195,0.),vec2(.245,.399))-.018,p,knurl,.013);
    tube(p,.07,.134,.359,bronze);
    tube(p,.14,.19,.287,iron);
    for(int i=0;i<10;i++){
        float x=.24+float(i)*.071;
        float len=(i%5==0)?.089:.049;
        paint(box(p-vec2(x,.115+len*.5),vec2(.004,len*.5)),iron);
    }
    tube(p,1.58,1.64,.169,iron);
}
