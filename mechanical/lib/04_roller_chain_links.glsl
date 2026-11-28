#version 300 es
// Roller-chain links | alternating inner and outer side plates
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
float rod(vec2 p,vec2 a,vec2 b,float r){vec2 v=b-a;return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.))-r;}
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

vec2 pinAt(int i){
    float x=(float(i)-2.)*.675;
    return vec2(x,.16*x*x);
}
void linkPlate(vec2 p,vec2 a,vec2 b,vec3 tint,float rad){
    vec2 mid=(a+b)*.5,axis=normalize(b-a);
    vec2 q=vec2(dot(p-mid,axis),dot(p-mid,vec2(-axis.y,axis.x)));
    float body=rod(p,a,b,rad);
    float waist=rad*(.68+.32*smoothstep(.0,.32,abs(q.x)));
    body=max(body,abs(q.y)-waist);
    metal(body,q,tint,.024);
}
void study(vec2 p){
    p=rot(-.43)*p+vec2(0.,.14);
    // Offset far cheek and exposed rollers give the chain visible depth.
    vec2 offset=vec2(-.055,.32);
    for(int i=0;i<4;i++)linkPlate(p,pinAt(i)+offset,pinAt(i+1)+offset,iron,.222);
    for(int i=0;i<5;i++){
        vec2 q=p-pinAt(i);
        vec2 axis=normalize(offset),side=vec2(axis.y,-axis.x);
        vec2 uv=vec2(dot(q,side),dot(q-offset*.5,axis));
        metal(box(uv,vec2(.18,.165)),uv,chrome(uv.x/.18,steel),.012);
    }
    for(int i=0;i<4;i+=2)linkPlate(p,pinAt(i),pinAt(i+1),steel*.78,.218);
    for(int i=1;i<4;i+=2)linkPlate(p,pinAt(i),pinAt(i+1),bronze,.24);
    for(int i=0;i<5;i++){
        vec2 q=p-pinAt(i);
        metal(length(q)-.138,q,iron,.018);
        metal(length(q)-.099,q,chrome(q.y/.1,steel),.014);
        ring(q,.067,.005,steel*.66);
        metal(rod(q,vec2(-.030,-.010),vec2(.030,.010),.007),q,iron,.005);
    }
}
