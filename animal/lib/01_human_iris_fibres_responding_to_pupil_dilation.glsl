#version 300 es
// uDilation (optional, 0..1) moves the pupil from constricted to dilated.
// Fibre coordinates follow the pupil margin while the outer limbus stays fixed.
precision highp float;
uniform vec2 uResolution;
uniform float uDilation;
out vec4 fragColor;
float hash(vec2 i){return fract(sin(dot(i,vec2(67.1,31.7)))*16431.7);}
float noise2(vec2 p){
    vec2 i=floor(p), f=fract(p);f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void main(){
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
    float r=length(p), a=atan(p.y,p.x+.000001), outer=.81;
    float pupil=mix(.23,.54,clamp(uDilation,0.,1.));
    float t=clamp((r-pupil)/(outer-pupil),0.,1.);
    vec2 dir=p/max(.0001,r);
    float warp=noise2(dir*5.+t*1.4);
    float phase=a+.043*sin(7.*a+4.*t)+.034*sin(13.*a-6.*t)+.08*warp;
    vec2 radial=vec2(cos(phase),sin(phase));
    float bundles=noise2(radial*37.+t*2.7), thread=noise2(radial*116.+t*7.);
    float ridge=.5+.5*cos(127.*phase+5.*bundles);
    ridge=mix(ridge,.5,smoothstep(.7,3.1,127.*fwidth(phase)));
    float collarette=.31+.12*(noise2(dir*6.)-.5)+.044*sin(11.*a)+.035*sin(17.*a+.6);
    vec3 iris=mix(vec3(.10,.18,.16),vec3(.42,.59,.49),.65*bundles+.35*thread);
    iris=mix(iris,vec3(.55,.36,.15)*(.55+.65*bundles),.76*(1.-smoothstep(collarette-.05,collarette+.08,t)));
    float crypt=smoothstep(.53,.82,noise2(radial*22.+t*5.))
                *exp(-48.*pow(t-collarette-.07,2.));
    iris*=.67+.38*ridge+.24*thread-.33*crypt;
    iris+=vec3(.21,.16,.08)*exp(-35.*abs(t-collarette))*(.3+.7*ridge);
    iris*=1.-.17*smoothstep(.64,.9,t)*pow(.5+.5*cos(124.*t+4.*warp),6.);
    iris=mix(iris,vec3(.068,.092,.085),smoothstep(.88,1.,t));
    float aa=2./min(uResolution.x,uResolution.y);
    vec3 sclera=vec3(.85,.815,.76)*(.80+.14*exp(-dot(p,p))+.045*p.y);
    vec3 col=mix(iris,sclera,smoothstep(outer-aa,outer+.011+aa,r));
    col=mix(vec3(.014,.020,.022),col,smoothstep(pupil-aa,pupil+.012+aa,r));
    vec2 glint=(p-vec2(-.214,.303))/vec2(.049,.029);
    col+=vec3(.76,.79,.78)*(1.-smoothstep(.68,1.12+fwidth(length(glint)),length(glint)));
    fragColor=vec4(col,1);
}
