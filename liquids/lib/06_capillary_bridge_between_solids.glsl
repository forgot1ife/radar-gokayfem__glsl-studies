#version 300 es
// A clear liquid neck between two lapped steel contact pads.
// Set uResolution to the framebuffer size. Optional uTime is elapsed seconds.
precision highp float;
uniform vec2 uResolution;
uniform float uTime;
out vec4 fragColor;
vec2 viewPlane() {
    return (2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
}

float hash(vec2 p) {
    vec3 h = fract(p.xyx * vec3(.1031,.1030,.0973));
    h += dot(h,h.yzx+33.33);
    return fract((h.x+h.y)*h.z);
}
float noise2(vec2 p) {
    vec2 i=floor(p), f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}

float radiusAt(float y,float gap) {
    return .205+.078*(cosh(1.7*y/gap)-1.);
}
vec3 studio(vec2 p) {
    return .038*exp(-11.*abs(p.x+.28*p.y-.28))+mix(vec3(.085,.14,.19),vec3(.60,.70,.72),
               .17+.47*smoothstep(-1.4,1.2,p.y)+.29*exp(-3.*abs(p.x+.53)));
}
vec3 pad(vec2 p,float gap,float direction,vec3 bg) {
    vec2 q=vec2(p.x,direction*p.y-gap);
    float rim=sqrt(max(0.,1.-pow(clamp(abs(q.x)/.80,0.,1.),2.)));
    float d=max(abs(q.x)-.80,max(-q.y-.082*rim,q.y-.29-.082*rim));
    float front=smoothstep(-.082*rim,.082*rim+.0001,q.y);
    float turn=rim;
    float metal=.22+.34*turn+.28*exp(-13.*abs(q.x+.40))-.16*exp(-9.*abs(q.x-.29));
    vec3 side=vec3(.75,.84,.86)*metal;
    side+=.027*(noise2(vec2(q.x*6.,q.y*430.))-.5);
    vec3 face=mix(vec3(.35,.42,.46),vec3(.63,.70,.69),.5+.5*q.x);
    vec3 col=mix(face,side,front);
    float aa=max(fwidth(d),.001);
    col+=.21*exp(-abs(q.y-.082*rim)/max(.003,aa));
    return mix(bg,col,1.-smoothstep(-aa,aa,d));
}
void main() {
    vec2 p=viewPlane(); float t=uTime+2.26;
    float gap=.36+.045*sin(.85*t);
    vec3 col=pad(p,gap,-1.,studio(p));
    float r=radiusAt(clamp(p.y,-gap,gap),gap);
    float front=sqrt(max(0.,1.-pow(clamp(abs(p.x)/r,0.,1.),2.)));
    float slope=.078*1.7/gap*sinh(1.7*clamp(p.y/gap,-1.,1.));
    vec3 n=normalize(vec3(p.x/r,-slope,front));
    vec3 refl=reflect(vec3(0.,0.,-1.),n);
    float strip=exp(-8.*abs(refl.x+.64))*smoothstep(-.2,.4,refl.z);
    float fres=.035+.87*pow(1.-max(n.z,0.),3.);
    vec2 back=vec2(-p.x*1.8,p.y*1.3)-n.xy*.16;
    vec3 glass=studio(back)*vec3(.81,1.,.97);
    float reflectedPad=smoothstep(gap-.065,gap+.025,abs(back.y));
    glass=mix(glass,vec3(.17,.25,.28)+.12*exp(-7.*abs(back.x)),.76*reflectedPad);
    glass+=vec3(.29,.37,.38)*exp(-18.*abs(refl.x-.86))*(.6+.4*cos(p.y*3.));
    glass=mix(glass,studio(refl.xy*1.8),fres)+vec3(.81,.92,.99)*strip;
    float d=max(abs(p.x)-r,max(-gap-.029*front-p.y,p.y-gap-.029*front));
    float aa=max(.001,fwidth(d));
    col=mix(col,glass,1.-smoothstep(-aa,aa,d));
    col=pad(p,gap,1.,col);
    fragColor=vec4(col,1.);
}
