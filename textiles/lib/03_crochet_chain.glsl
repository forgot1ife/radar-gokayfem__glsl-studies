#version 300 es
// Crochet chain | indigo cotton on warm linen
// WebGL2: draw a fullscreen triangle and set uResolution to the viewport size in pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
const float PI = 3.14159265;
vec2 view() { return (gl_FragCoord.xy-.5*uResolution)/max(1.,min(uResolution.x,uResolution.y)); }
float hash(vec2 p) {
    vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
    vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float grain(vec2 p) { return noise2(p)*.55+noise2(p*2.11)*.29+noise2(p*4.37)*.16; }
float box(vec2 p, vec2 b, float r) {
    vec2 q=abs(p)-b+r;
    return length(max(q,0.))+min(max(q.x,q.y),0.)-r;
}
float cover(float d) { float w=max(.0002,fwidth(d)); return 1.-smoothstep(-.5*w,.5*w,d); }
#define AA (3.7/max(1.,min(uResolution.x,uResolution.y)))

// Sweep a softly twisted multi-ply yarn along a piecewise-linear spatial curve.
void strand(inout vec3 col,inout float depth,vec2 p,vec3 a,vec3 b,float rad,float run,vec3 dye){
    vec2 v=b.xy-a.xy; float l=max(length(v),.0001);
    float t=clamp(dot(p-a.xy,v)/(l*l),0.,1.);
    vec2 delta=p-mix(a.xy,b.xy,t);
    float dist=length(delta), side=dot(delta,vec2(-v.y,v.x)/l)/rad;
    float phase=(run+t*l)/rad*2.15+2.4*asin(clamp(side,-1.,1.));
    float ply=.5+.5*cos(phase);
    float rr=rad*(.975+.025*ply);
    float aa=max(.001,AA);
    if(dist>rr+aa) return;
    float nz=sqrt(max(0.,1.-pow(dist/rr,2.)));
    float z=mix(a.z,b.z,t)+rad*nz;
    if(z<depth) return;
    vec2 n=delta/rr;
    float lam=clamp(.67*nz+dot(n,vec2(-.51,.48)),0.,1.);
    float fiber=.5+.5*cos(phase*4.+1.3*sin(run*4.+t*l*4.));
    float fine=1.-smoothstep(.035,.18,aa/rad);
    vec3 shade=dye*(.43+.69*lam)*(.86+.14*ply+.065*fine*(fiber-.5));
    shade+=vec3(.07)*pow(lam,5.);
    col=mix(col,shade,1.-smoothstep(rr-aa,rr+aa,dist));
    depth=z;
}


vec3 cubic(vec3 a,vec3 b,vec3 c,vec3 d,float t){
    return b+.5*t*((c-a)+t*((2.*a-5.*b+4.*c-d)+t*(3.*b-a-3.*c+d)));
}

// Each loop rises through the preceding throat. The return leg travels on
// the reverse before feeding the following loop, so there is one open yarn.
const vec3 chain[10]=vec3[10](
    vec3(.02,-.41,.08),vec3(-.25,-.13,.22),vec3(-.39,.23,.17),
    vec3(-.27,.50,-.03),vec3(.02,.55,-.18),vec3(.32,.39,-.19),
    vec3(.36,.06,-.04),vec3(.21,-.28,.13),vec3(.02,-.40,.26),
    vec3(-.035,.01,-.31));
vec3 pointAt(int n,float id){
    float shift=floor(float(n)/10.); vec3 a=chain[(n+10)%10];
    a.x+=.20*a.y*(mod(id+shift,2.)*2.-1.);
    a.y+=shift*.86; return a;
}
void main(){
    vec2 uv=view()*3.7;
    vec2 p=mat2(.866,-.5,.5,.866)*uv;
    p.x-=.175*sin(p.y*1.3);
    vec2 freq=uv*vec2(174.,182.);
    vec2 amp=1.-smoothstep(vec2(.8),vec2(3.),fwidth(freq));
    float linen=dot(sin(freq)*amp,vec2(.016,.023));
    vec3 col=vec3(.78,.678,.52)*(.94+linen+.10*grain(uv*31.));
    float dep=-99.,row=floor(p.y/.86+.5);
    for(int j=-1;j<=1;j++){
        float id=row+float(j); vec2 d=(p-vec2(.06,id*.86+.015))/vec2(.4,.49);
        col*=1.-.23*exp(-pow(abs(length(d)-.89)*3.1,2.));
    }
    for(int j=-1;j<=1;j++){
        float id=row+float(j); vec2 q=p-vec2(0,id*.86); float run=id*.58;
        for(int k=0;k<10;k++){
            vec3 a=pointAt(k,id),b=pointAt(k+1,id),prev=a;
            for(int m=1;m<=3;m++){
                vec3 next=cubic(pointAt(k-1,id),a,b,pointAt(k+2,id),float(m)/3.);
                strand(col,dep,q,prev,next,.118,run,vec3(.14,.38,.46));
                run+=length(next.xy-prev.xy);prev=next;
            }
        }
    }
    fragColor=vec4(col,1.);
}
