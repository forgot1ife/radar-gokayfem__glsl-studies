#version 300 es
// A faucet jet feeds a thin radial film and a raised annular roller.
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

float rollerEdge(vec2 p,float t) {
    vec2 outward=p/max(length(p),.0001);
    return .60+.029*(noise2(outward*9.+vec2(.33*t,0))-.5)
              +.015*sin(7.*atan(p.y,p.x)+1.4*t);
}
float heightAt(vec2 p,float t) {
    float r=length(p), a=atan(p.y,p.x);
    float jump=r-rollerEdge(p,t);
    float inner=.0012*sin(39.*r-8.*t+1.2*sin(4.*a))*exp(-8.*r)
               +.0008*sin(29.*a+8.*r-t)*smoothstep(.06,.25,r);
    float eddies=noise2(26.*p+vec2(.7*t,-.46*t))-.5;
    float outer=.005*(noise2(8.*p+.38*t)-.5)
               +.003*sin(27.*jump+4.*sin(5.*a)-2.*t)*exp(-4.*max(jump,0.));
    float roller=exp(-pow(abs(jump-.030)/.051,2.));
    return mix(inner,.053+outer,smoothstep(-.014,.047,jump))+
           roller*(.020+.054*eddies);
}
void main() {
    vec2 uv=viewPlane(); float t=uTime+4.18;
    vec2 p=(uv+vec2(0,.19))/vec2(1.,.64);
    float r=length(p), a=atan(p.y,p.x);
    vec2 e=vec2(.002,0);
    vec2 g=vec2(heightAt(p+e,t)-heightAt(p-e,t),heightAt(p+e.yx,t)-heightAt(p-e.yx,t))/.004;
    vec3 n=normalize(vec3(-g,1.));
    vec3 ray=reflect(normalize(vec3(0.,.62,-.78)),n);
    float light=exp(-9.*abs(ray.x+.34))+.64*exp(-13.*abs(ray.y+.46));
    float steel=.46+.11*cos(2.3*p.x+.7)+.044*noise2(vec2(4.*p.x,190.*p.y));
    vec3 col=vec3(.77,.84,.86)*steel;
    col*=mix(vec3(1.),vec3(.69,.88,.93),smoothstep(.57,.64,r));
    col+=vec3(.44,.57,.56)*light;
    float jump=r-rollerEdge(p,t);
    float roller=exp(-pow(abs(jump-.043)/.063,2.));
    float bubbles=noise2(96.*p+vec2(-.7*t,t));
    float patches=noise2(23.*p+vec2(.36*t,.2*t));
    float froth=roller*smoothstep(.38,.68,.6*bubbles+.4*patches);
    col=mix(col,vec3(.83,.90,.86),.83*froth);
    float streak=pow(.5+.5*sin(43.*a+4.*noise2(p*9.)-1.3*t),6.);
    col+=.035*streak*smoothstep(.06,.25,r)*(1.-smoothstep(.48,.60,r));
    vec2 q=uv+vec2(0,.19);
    float width=.036+.032*exp(-16.*max(0.,q.y))+.002*sin(28.*q.y-9.*t);
    float jet=max(abs(q.x)-width,-q.y-.012);
    float aa=max(fwidth(jet),.001);
    float across=clamp(q.x/width,-1.,1.);
    vec3 stream=mix(vec3(.17,.32,.37),vec3(.75,.87,.85),.5+.5*cos(5.*across+.4));
    stream+=.16*exp(-14.*abs(across+.72));
    col=mix(col,stream,1.-smoothstep(-aa,aa,jet));
    fragColor=vec4(col,1.);
}
