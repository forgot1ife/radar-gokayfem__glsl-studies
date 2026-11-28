#version 300 es
// A scalloped swash front travels over porous tidal sand.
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

float shore(vec2 p) {
    return p.y+.16*p.x+.10*sin(3.2*p.x)+.038*sin(9.3*p.x+.4);
}
void main() {
    vec2 p=viewPlane(); float t=uTime+2.48;
    float y=shore(p);
    float reach=.31*sin(.92*t+.12*sin(2.*p.x))+.064*sin(1.84*t);
    float offshore=y-reach+.034*(noise2(17.*p)-.5);
    float aa=max(fwidth(offshore),.001);
    float grit=.54*noise2(p*110.)+.3*noise2(p*36.)+.16*noise2(p*7.);
    vec3 dry=mix(vec3(.64,.48,.32),vec3(.91,.78,.55),grit);
    float wet=smoothstep(-.58,-.38,y+.06*noise2(p*13.));
    vec3 sand=dry*mix(vec3(1.),vec3(.70,.76,.78),wet);
    float ripple=sin(49.*y+4.*noise2(vec2(7.*p.x,3.*p.y))-2.1*t);
    float backwash=noise2(vec2(31.*p.x+2.*sin(6.*y),8.*y+1.1*t));
    sand+=vec3(.065,.072,.072)*wet*pow(backwash,3.);
    float depth=smoothstep(0.,1.27,offshore);
    vec3 water=mix(sand*vec3(.70,.93,.94),vec3(.075,.47,.51),.31+.69*depth);
    water+=vec3(.10,.13,.12)*pow(.5+.5*ripple,5.)*(.33+.67*depth);
    vec2 foamP=vec2(26.*p.x,42.*offshore-1.4*t);
    float cells=noise2(foamP)+.3*noise2(2.5*foamP);
    float lace=1.-smoothstep(.055,.15,abs(cells-.64));
    float foam=exp(-18.*abs(offshore-.012))*(.42+.58*lace)+
               .69*lace*exp(-8.*abs(offshore-.15));
    float pocket=1.-smoothstep(.08,.22,abs(noise2(foamP*.34)-.48));
    foam*=.48+.52*pocket;
    foam+=.24*lace*pocket*exp(-4.*abs(offshore-.25));
    water=mix(water,vec3(.94,.96,.85),clamp(foam,0.,1.));
    fragColor=vec4(mix(sand,water,smoothstep(-aa,aa,offshore)),1.);
}
