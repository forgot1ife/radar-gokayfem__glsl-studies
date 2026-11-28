#version 300 es
// Meltwater incision | converging tributaries cut through glacial ice.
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

float thalweg(float y){return .13*sin(4.3*y)+.058*sin(8.8*y+.4)-.09*y;}
void main(){
    vec2 p=frame();
    float x=p.x-thalweg(p.y);
    float width=.065+.031*(1.-smoothstep(-.85,.9,p.y))+.011*sin(7.*p.y);
    float bank=abs(x)-width;
    // Branch widths fade upstream, leaving hairline cuts on the ice.
    for(int i=0;i<4;i++){
        float k=float(i),side=mod(k,2.)*2.-1.;
        float run=x*side;
        float junction=-.72+.43*k;
        float branch=p.y-junction-.78*run-.052*sin(9.*run+k)*smoothstep(0.,.18,run);
        float d=abs(branch)*.72-.031*(1.-smoothstep(.02,.90,run));
        bank=min(bank,max(d,-run));
    }
    bank+=.012*(noise2(p*27.)-.5);
    float depth=1.-smoothstep(-.052,.03,bank);
    vec3 normal=normalize(vec3(dFdx(depth),dFdy(depth),8./min(uResolution.x,uResolution.y)));
    vec2 flow=vec2(p.x+.10*sin(2.8*p.y)+.043*noise2(p*7.),p.y);
    float striae=.48*noise2(flow*vec2(14,4))+.33*noise2(flow*vec2(43,13))+.19*noise2(p*77.);
    vec3 ice=mix(vec3(.64,.78,.83),vec3(.94,.97,.96),striae);
    vec3 c=mix(ice,vec3(.17,.49,.55),depth);
    c+=dot(normal.xy,vec2(-.73,.49))*.34;
    float water=fill(bank+.034);
    float ripple=noise2(vec2(38.*x,76.*p.y)+sin(14.*x));
    c=mix(c,mix(vec3(.025,.28,.37),vec3(.13,.62,.68),ripple*.8),water);
    c+=vec3(.13,.19,.19)*smoothstep(.58,.82,ripple)*water*exp(-abs(bank+.061)*32.);
    c+=.07*exp(-abs(bank-.013)*100.);
    fragColor=vec4(c,1.);
}
