#version 300 es
// A forked rivulet on ochre shale, seen from overhead.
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

float stone(vec2 p) {
    vec2 q=vec2(p.x+.24*p.y,p.y);
    return length(q/vec2(.33,.42))-1.+.055*sin(5.*atan(q.y,q.x))+.024*(noise2(19.*q)-.5);
}
float waterEdge(vec2 p) {
    float bend=.10*sin(3.*p.y+.3);
    float part=exp(-pow(abs(p.y)/.53,2.4));
    float flowAxis=bend*(1.-part);
    float width=.125+.023*cos(5.*p.y)+.038*(1.-part);
    return abs(abs(p.x-flowAxis)-.402*part)-width;
}
float heightAt(vec2 p,float t) {
    float d=waterEdge(p);
    float ripples=sin(34.*p.y+7.*t+3.*sin(8.*p.x));
    return .075*(1.-smoothstep(-.13,.03,d))+.009*ripples*(1.-smoothstep(-.055,.01,d));
}
vec3 shale(vec2 p) {
    float bedding=noise2(vec2(7.*p.x,35.*(p.y+.26*p.x+.019*sin(13.*p.x))));
    return mix(vec3(.32,.225,.15),vec3(.71,.58,.39),.65*bedding+.35*noise2(140.*p));
}
void main() {
    vec2 p=viewPlane(); float t=uTime+1.4;
    float d=waterEdge(p), aa=max(.001,fwidth(d));
    vec2 e=vec2(.002,0);
    vec2 slope=vec2(heightAt(p+e,t)-heightAt(p-e,t),heightAt(p+e.yx,t)-heightAt(p-e.yx,t))/.004;
    vec3 n=normalize(vec3(-slope,1.));
    vec3 bed=shale(p)*mix(.54,1.,smoothstep(.01,.11,d));
    vec3 liquid=shale(p-.045*n.xy)*vec3(.48,.75,.77);
    liquid+=vec3(.23,.43,.52)*(.28+.72*abs(n.x));
    liquid+=vec3(.95,.89,.72)*pow(max(dot(n,normalize(vec3(-.45,.49,.82))),0.),38.);
    vec3 col=mix(bed,liquid,1.-smoothstep(-aa,aa,d));
    float s=stone(p);
    col*=1.-.32*(1.-smoothstep(0.,.35,stone(p-vec2(.035,-.05))));
    float crown=sqrt(max(0.,1.-pow(clamp(s+1.,0.,1.),2.)));
    vec3 rockNormal=normalize(vec3(p/vec2(.30,.39),1.8*crown+.01));
    // Narrow quartz seams follow the worn grain of the cobble.
    vec2 grain=mat2(.84,.54,-.54,.84)*p;
    float warp=.022*noise2(12.*p)+.012*noise2(26.*p);
    float seam=abs(sin(26.*(grain.y+warp)+1.4*sin(5.*grain.x)));
    float quartz=(1.-smoothstep(.045,.16,seam))*(.32+.68*noise2(53.*p));
    float mineral=.41*noise2(31.*p)+.36*noise2(75.*p)+.23*noise2(169.*p);
    vec3 rock=(mix(vec3(.22,.21,.17),vec3(.53,.46,.34),mineral)+vec3(.22,.22,.19)*quartz)*
             (.68+.55*dot(rockNormal,normalize(vec3(-.6,.5,.62))));
    rock*=mix(.70,1.,smoothstep(.03,.30,crown));
    col=mix(col,rock,1.-smoothstep(-fwidth(s),fwidth(s)+.0001,s));
    fragColor=vec4(col,1.);
}
