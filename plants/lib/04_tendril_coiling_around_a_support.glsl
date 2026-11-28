#version 300 es
// Tendril coiling around a support | a climbing vine grips a cane.
// uResolution is the viewport size in pixels. No optional uniforms.
precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
    q += dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
    vec2 i=floor(p), f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float fill(float d) {
    float w=max(fwidth(d)*.65,.75/min(uResolution.x,uResolution.y));
    return 1.-smoothstep(-w,w,d);
}
vec2 frame() {
    return (2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
}

vec3 woodland(vec2 p){
    vec2 canopy=mat2(.8,.6,-.6,.8)*p;
    float foliage=.76*noise2(canopy*1.8+13.)+.35*noise2(p*4.3)
                 +.17*noise2(canopy*8.+3.)+.10*p.y;
    float distantTrunk=exp(-pow((p.x+.83+.16*p.y)*8.,2.));
    foliage-=.23*distantTrunk;
    return mix(vec3(.055,.094,.085),vec3(.31,.365,.24),smoothstep(.15,1.22,foliage));
}
// Local coordinates along and across a finite woody axis.
vec2 axis(vec2 p,vec2 a,vec2 b){
    vec2 along=normalize(b-a);
    return vec2(dot(p-a,along),dot(p-a,vec2(-along.y,along.x)));
}

float taperedSegment(vec2 p,vec2 a,vec2 b,float ra,float rb){
    vec2 ab=b-a;
    float t=clamp(dot(p-a,ab)/max(dot(ab,ab),1e-8),0.,1.);
    return length(p-a-t*ab)-mix(ra,rb,t);
}

vec2 helix(float t){
    float a=18.85*t-.52;
    float y=-.32+1.14*t;
    return vec2(.19+.105*y+.160*sin(a),y-.035*cos(a));
}
void main(){
    vec2 p=frame();
    vec3 c=woodland(p);
    float vineX=-.55+.065*sin(2.7*p.y)+.033*p.y;
    float vein=abs(p.x-vineX)-.049;
    c=mix(c,mix(vec3(.13,.24,.095),vec3(.43,.56,.21),smoothstep(-.05,.017,vineX-p.x)),fill(vein));
    vec2 start=vec2(-.63,-.55),join=helix(0.);
    float stem=1.,rear=1.,front=1.;
    for(int i=0;i<64;i++){
        float t=float(i)/64.,u=float(i+1)/64.;
        vec2 a=mix(start,join,t),b=mix(start,join,u);
        a.y+=.083*sin(t*6.28); b.y+=.083*sin(u*6.28);
        stem=min(stem,taperedSegment(p,a,b,mix(.027,.017,t),mix(.027,.017,u)));
        float d=taperedSegment(p,helix(t),helix(u),mix(.018,.009,t),mix(.018,.009,u));
        if(cos(18.85*(t+u)*.5-.52)>0.) front=min(front,d);
        else rear=min(rear,d);
    }
    c=mix(c,vec3(.43,.54,.19),fill(min(stem,rear)));
    float x=(p.x-.19-.105*p.y)/.147;
    float roundness=sqrt(max(.0,1.-x*x));
    vec3 cane=mix(vec3(.30,.216,.132),vec3(.65,.50,.28),.34+.65*roundness-.16*x);
    cane+=.047*(noise2(vec2(p.x*130.,p.y*5.))-.5);
    float caneMask=fill((abs(x)-1.)*.147);
    float contact=exp(-abs(front)*62.)*step(.0,front);
    cane*=1.-.27*contact;
    c=mix(c,cane,caneMask);
    c=mix(c,vec3(.39,.49,.135),.42*fill(front-.007));
    vec2 g=vec2(dFdx(front),dFdy(front))*min(uResolution.x,uResolution.y)*.5;
    float lit=clamp(.64+dot(g,vec2(-.26,.32)),0.,1.);
    c=mix(c,mix(vec3(.29,.40,.103),vec3(.75,.80,.32),lit),fill(front));
    fragColor=vec4(c,1.);
}
