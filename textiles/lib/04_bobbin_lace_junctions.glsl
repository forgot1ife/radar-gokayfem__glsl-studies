#version 300 es
// Bobbin lace | paired twists and cloth-stitch diamonds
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
#define AA (3.6/max(1.,min(uResolution.x,uResolution.y)))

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

void main(){
    vec2 uv=view()*3.6;
    vec2 p=vec2(uv.x*.92,uv.y*1.13);
    vec3 col=vec3(.095,.18,.172)*(.86+.28*grain(p*18.));
    vec3 flax=vec3(.91,.817,.625); float depth=-99.;
    // Two pairs cross at every pin. Small woven lozenges bind the junctions.
    for(int s=-1;s<=1;s+=2){
        vec2 dir=normalize(vec2(float(s),1.)), normal=vec2(-dir.y,dir.x);
        vec2 q=vec2(dot(p,normal),dot(p,dir));
        float line=floor(q.x/.83+.5); q.x-=line*.83;
        float y0=floor(q.y/.065)*.065-.065;
        for(int j=0;j<3;j++) for(int k=0;k<2;k++){
            float y=y0+float(j)*.065, phase=float(k)*PI+line*PI;
            float a=y*20.+phase,b=(y+.065)*20.+phase;
            strand(col,depth,q,vec3(.041*sin(a),y,.035*cos(a)),vec3(.041*sin(b),y+.065,.035*cos(b)),.029,y,flax);
        }
    }
    vec2 g=vec2(dot(p,normalize(vec2(-1,1))),dot(p,normalize(vec2(-1,-1))))/.83;
    vec2 d=(fract(g+.5)-.5)*.83;
    for(int i=-3;i<=3;i++){
        float x=float(i)*.052, span=.235-abs(x)*.86;
        strand(col,depth,d,vec3(x,-span,.10),vec3(x,span,.10),.023,x,flax);
        for(int k=-3;k<=3;k++){
            float a=float(k)*.066,b=a+.066;
            if(abs(a+b)*.5>span) continue;
            strand(col,depth,d,vec3(a,x,.10+.036*cos(a*PI/.052)),vec3(b,x,.10+.036*cos(b*PI/.052)),.022,a+.12,flax);
        }
    }
    // A turned pair outlines the little pinhole at the tip of each lozenge.
    vec2 pin=d-vec2(0.,.242);
    float hoop=abs(length(pin/vec2(.066,.08))-1.);
    float w=max(fwidth(hoop),.015);
    col=mix(col,flax*(.78-.19*pin.x/.066),1.-smoothstep(.28-w,.28+w,hoop));
    fragColor=vec4(col,1.);
}
