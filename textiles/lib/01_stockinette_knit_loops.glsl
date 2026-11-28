#version 300 es
// Stockinette | intermeshed madder-wool stitches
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
#define AA (5.8/max(1.,min(uResolution.x,uResolution.y)))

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

const vec3 stitch[10]=vec3[10](
    vec3(.00,-.38,.11),vec3(-.18,.03,.26),vec3(-.33,.47,.15),
    vec3(-.29,.64,-.18),vec3(.00,.69,-.29),vec3(.29,.64,-.18),
    vec3(.33,.47,.15),vec3(.18,.03,.26),vec3(.08,-.38,.11),
    vec3(.485,-.47,-.27));
vec3 knot(int n){
    int i=(n+10)%10;
    return stitch[i]+vec3(.89*floor(float(n)/10.),0,0);
}
void main(){
    vec2 p=view()*5.8; p.x+=.028*sin(1.9*p.y);
    vec2 pitch=vec2(.89,.62), cell=floor(p/pitch+.5);
    vec3 col=vec3(.16,.061,.045); float z=-99.;
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
        vec2 id=cell+vec2(i,j), q=p-id*pitch;
        vec3 dye=vec3(.78,.282,.186)*(.94+.095*hash(id));
        float lengthSoFar=id.x*.37;
        for(int k=0;k<10;k++){
            vec3 a=knot(k), b=knot(k+1),prev=a;
            for(int m=1;m<=3;m++){
                vec3 next=cubic(knot(k-1),a,b,knot(k+2),float(m)/3.);
                strand(col,z,q,prev,next,.137,lengthSoFar,dye);
                lengthSoFar+=length(next.xy-prev.xy);prev=next;
            }
        }
    }
    fragColor=vec4(col,1);
}
