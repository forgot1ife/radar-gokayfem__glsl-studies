#version 300 es
// Cable knit | three-strand aran braid with ribbed gutters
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
#define AA (4.8/max(1.,min(uResolution.x,uResolution.y)))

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
    vec2 p=view()*4.8; float x=mod(p.x+1.1,2.2)-1.1;
    vec3 col=vec3(.20,.165,.119); float depth=-99.;
    for(int i=0;i<3;i++){
        float phase=float(i)*2.*PI/3.;
        float y0=floor(p.y/.28)*.28-.28;
        for(int j=0;j<3;j++){
            float ya=y0+float(j)*.28, yb=ya+.28;
            for(int m=0;m<3;m++){
                float lane=(float(m)-1.)*.104;
                float ta=2.55*ya+phase,tb=2.55*yb+phase;
                vec3 a=vec3(.55*sin(ta)+lane*(1.+.21*cos(ta*4.)),ya,.32*sin(2.*ta));
                vec3 b=vec3(.55*sin(tb)+lane*(1.+.21*cos(tb*4.)),yb,.32*sin(2.*tb));
                strand(col,depth,vec2(x,p.y),a,b,.083,ya*1.26+.18*float(m),vec3(.82,.694,.502)*(.90+.05*float(i)));
            }
        }
    }
    float rib=abs(x)-.928;
    for(int i=-1;i<=1;i++){
        float row=floor(p.y/.31)+float(i);
        for(int s=-1;s<=1;s+=2){
            float signX=float(s);
            strand(col,depth,vec2(rib,p.y),vec3(.018*signX,row*.31,-.25),
                vec3(.135*signX,row*.31+.32,-.20),.074,row*.34,vec3(.629,.525,.385));
        }
    }
    fragColor=vec4(col,1.);
}
