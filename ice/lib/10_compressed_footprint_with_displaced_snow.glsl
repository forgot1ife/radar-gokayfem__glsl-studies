#version 300 es
// Compressed boot print | toe, heel, tread and pushed-up powder.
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

float oval(vec2 p,vec2 radius){return (length(p/radius)-1.)*min(radius.x,radius.y);}
float sole(vec2 p) {
    float toe=oval(p-vec2(-.028,.225),vec2(.254,.445));
    float heel=oval(p-vec2(.032,-.405),vec2(.185,.227));
    float waist=oval(p-vec2(.052,-.11),vec2(.156,.31));
    return min(toe,min(heel,waist));
}
float surface(vec2 p){
    float coarse=noise2(p*16.), fine=noise2(p*57.);
    float edge=sole(p)+.021*(coarse-.5);
    float drift=noise2(p*8.7+.64*noise2(p*21.));
    float swept=smoothstep(.23,.79,drift+.14*p.x-.10*p.y);
    float lip=exp(-pow((edge-.021-.105*drift)/(.035+.048*drift),2.));
    float chunks=smoothstep(.48,.75,noise2(p*34.+coarse*2.));
    lip*=swept*(.63+.78*chunks);
    float inside=1.-smoothstep(-.086,.026,edge+.021*(fine-.5));
    float chevron=abs(fract((p.y+.65*abs(p.x))/.14+.5)-.5)*.14;
    float heelBars=abs(fract((p.y-.10*p.x)/.115+.5)-.5)*.115;
    chevron=mix(heelBars,chevron,smoothstep(-.27,-.16,p.y));
    float lug=(1.-smoothstep(.024,.036,chevron))*smoothstep(.008,.026,abs(p.x));
    float weight=.82+.18*cos(6.*p.y);
    float pressed=-.092*weight-.043*lug*smoothstep(.02,.08,-edge);
    pressed+=.013*coarse+.012*smoothstep(.60,.82,fine);
    return mix(.012*coarse+.003*fine,pressed+.002*fine,inside)
           +lip*(.035+.10*coarse+.03*fine);
}
void main(){
    vec2 uv=frame();
    vec2 p=mat2(.94,-.342,.342,.94)*uv* .88;
    float h=surface(p), e=.003;
    vec3 n=normalize(vec3((h-surface(p+vec2(e,0)))/e,(h-surface(p+vec2(0,e)))/e,1.));
    float sun=max(dot(n,normalize(vec3(-.60,.63,.49))),0.);
    float packed=1.-smoothstep(-.101,-.006,h);
    vec3 c=mix(vec3(.88,.94,.98),vec3(.66,.77,.83),packed)*(.75+.35*sun);
    c+=.025*(noise2(p*190.)-.5);
    fragColor=vec4(c,1.);
}
