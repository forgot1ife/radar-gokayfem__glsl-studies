#version 300 es
// Transverse and divergent gravity waves behind a translating hull.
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

float waveTrain(vec2 p) {
    float aft=max(-p.y,.006);
    float ratio=abs(p.x)/aft;
    // Stationary deep-water wave directions coalesce at the Kelvin cusp.
    float disc=sqrt(max(0.,1.-8.*ratio*ratio));
    float low=2.*ratio/(1.+disc);
    float high=(1.+disc)/max(4.*ratio,.015);
    high=min(high,4.);
    float phaseA=45.*sqrt(1.+low*low)*(aft-abs(p.x)*low);
    float phaseB=45.*sqrt(1.+high*high)*(aft-abs(p.x)*high);
    float fan=(1.-smoothstep(.335,.38,ratio))*smoothstep(.0,.12,aft);
    float pixel=2./min(uResolution.x,uResolution.y);
    float filterB=exp(-.11*pow(pixel*45.*(1.+high*high),2.));
    return fan*(sin(phaseA)+.76*sin(phaseB)*filterB*smoothstep(.085,.27,ratio))/
           (1.+.6*aft);
}
float elevation(vec2 p,float t) {
    return .016*waveTrain(p)+.003*sin(24.*p.x+11.*p.y-t)
            +.002*sin(36.*p.y-7.*p.x+1.3*t);
}
void main() {
    vec2 p=viewPlane();
    float t=uTime+3.71;
    p.y-=.61+.11*sin(.59*t);
    p.x+=.11*p.y;
    vec2 e=vec2(.002,0.);
    vec2 grad=vec2(elevation(p+e,t)-elevation(p-e,t),
                   elevation(p+e.yx,t)-elevation(p-e.yx,t))/.004;
    vec3 n=normalize(vec3(-grad,1.));
    vec3 water=mix(vec3(.033,.235,.295),vec3(.12,.42,.46),(.61*noise2(2.*p+vec2(0,.27*t))+.39*noise2(vec2(7.,24.)*p+vec2(0,.84*t))));
    water+=vec3(.27,.35,.36)*max(0.,dot(n,normalize(vec3(-.84,.47,-.09))));
    water+=vec3(.085,.18,.19)*smoothstep(-.45,.8,waveTrain(p));
    water+=vec3(.95,.84,.63)*pow(max(dot(n,normalize(vec3(-.48,.29,.83))),0.),45.);
    float aft=max(-p.y,0.);
    float churn=exp(-abs(p.x)/(.013+.062*aft)-2.8*aft)*smoothstep(.03,.13,aft);
    water=mix(water,vec3(.78,.90,.86),churn*(.4+.6*noise2(100.*p+vec2(0,4.*t))));
    float hull=length(vec2(p.x/(.041-.013*clamp(p.y/.13,-1.,1.)),p.y/.135))-1.;
    float aa=max(.001,fwidth(hull));
    vec3 deck=mix(vec3(.80,.78,.66),vec3(.14,.21,.24),
                  (1.-smoothstep(.014,.022,abs(p.x)))*(1.-smoothstep(.035,.055,abs(p.y+.017))));
    fragColor=vec4(mix(water,deck,1.-smoothstep(-aa,aa,hull)),1.);
}
