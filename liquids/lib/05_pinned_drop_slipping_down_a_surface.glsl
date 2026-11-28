#version 300 es
// A sliding bead stretches away from its pinned contact line on brushed copper.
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

float bead(vec2 p,float t) {
    float slip=smoothstep(.16,.86,.5+.5*sin(.88*t-.9));
    float tip=.44;
    float cy=.08-.34*slip;
    float bulb=length((p-vec2(.025,cy))/vec2(.235,.28)) - 1.;
    float along=clamp((p.y-cy)/(tip-cy),0.,1.);
    float axis=.025+.043*sin(3.14159*along);
    float tail=length(vec2((p.x-axis)/(.028+.137*(1.-along)),
                    (p.y-clamp(p.y,cy,tip))/.048))-1.;
    return min(bulb,tail)-.16*max(1.-abs(bulb-tail)/.48,0.)*
                                  max(1.-abs(bulb-tail)/.48,0.);
}
float scattered(vec2 p) {
    vec2 cell=floor(p*3.4), local=fract(p*3.4)-.5;
    vec2 offset=.47*(vec2(hash(cell),hash(cell+22.))-.5);
    float r=.025+.12*pow(hash(cell+41.),3.);
    return (length(local-offset)-r)/r;
}
vec3 copper(vec2 p) {
    float grain=noise2(p*vec2(3.,240.));
    float stripe=.5+.5*cos(4.*p.x+1.6*p.y);
    return mix(vec3(.30,.14,.093),vec3(.83,.52,.29),.48*stripe+.32*grain+.2*noise2(p*4.));
}
float surface(vec2 p,float t) {
    float a=bead(p,t), b=scattered(p);
    return .13*sqrt(max(0.,1.-pow(clamp(a+1.,0.,1.),2.)))+
           .017*sqrt(max(0.,1.-pow(clamp(b+1.,0.,1.),2.)));
}
void main() {
    vec2 p=viewPlane(); float t=uTime+1.08;
    float d=min(bead(p,t),scattered(p));
    vec2 e=vec2(.002,0.);
    vec2 grad=vec2(surface(p+e,t)-surface(p-e,t),surface(p+e.yx,t)-surface(p-e.yx,t))/.004;
    vec3 n=normalize(vec3(-grad,1.));
    vec3 bg=copper(p);
    bg*=.72+.28*smoothstep(-.2,.4,min(bead(p-vec2(.027,-.04),t),scattered(p-vec2(.006,-.008))));
    float wet=exp(-75.*abs(p.x-.035))*smoothstep(.12,.44,p.y)*(1.-smoothstep(.44,.76,p.y));
    bg*=1.-.21*wet;
    vec3 ray=reflect(vec3(0.,0.,-1.),n);
    vec3 water=copper(p-.12*n.xy)*vec3(.72,.83,.85);
    float window=smoothstep(-.08,.30,ray.y)*(1.-smoothstep(.65,.96,ray.y))*
                 smoothstep(-.98,-.86,ray.x)*(1.-smoothstep(-.19,-.10,ray.x));
    water=mix(water,vec3(.78,.91,.97),.45*pow(1.-n.z,2.)+.54*window);
    float edgeGlow=exp(-abs(d+.10)/.075)*max(0.,dot(n.xy,vec2(.68,-.73)));
    water+=vec3(.36,.29,.18)*edgeGlow;
    float aa=max(fwidth(d),.006);
    fragColor=vec4(mix(bg,water,1.-smoothstep(-aa,aa,d)),1.);
}
