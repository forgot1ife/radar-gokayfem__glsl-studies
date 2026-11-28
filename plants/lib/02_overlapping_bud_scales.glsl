#version 300 es
// Overlapping bud scales | a varnished terminal winter bud on its twig.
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

// A keeled, pointed bract. Its pale distal edge lies above the next tier.
vec3 scaleLayer(vec3 c,vec2 p,vec2 base,vec2 tip,float breadth,float seed){
    vec2 q=axis(p,base,tip);
    float len=length(tip-base),t=clamp(q.x/len,0.,1.);
    float width=breadth*pow(max(.00001,sin(3.14159*t)),.76)*(1.27-.53*t);
    float edge=max(abs(q.y)-width,max(-q.x,q.x-len));
    float keel=q.y/max(.001,width);
    float wax=exp(-pow((keel-.29)*4.3,2.))*sin(3.14159*t);
    float roll=sqrt(max(0.,1.-keel*keel));
    float overlap=smoothstep(.0,.34,t);
    vec3 shell=mix(vec3(.21,.071,.047),vec3(.56,.215,.103),.25+.60*t+.13*seed);
    shell*=.59+.42*roll+.23*overlap;
    shell+=vec3(.32,.21,.13)*wax+.024*noise2(p*61.);
    shell+=.018*sin(keel*17.+4.*t)*roll;
    shell=mix(shell,vec3(.75,.43,.21),.65*exp(-abs(edge)*160.)*smoothstep(.32,.88,t));
    return mix(c,shell,fill(edge));
}
void main(){
    vec2 uv=frame(),p=mat2(.977,-.213,.213,.977)*uv;
    vec3 c=woodland(uv);
    float x=p.x-.046*sin(4.*p.y),w=.105-.027*p.y;
    float twig=max(abs(x)-w,p.y+.14);
    vec3 wood=mix(vec3(.14,.09,.058),vec3(.43,.32,.19),.48+.31*sin(x/w*2.6)+.14*noise2(p*vec2(120,9)));
    c=mix(c,wood,fill(twig));
    c=scaleLayer(c,p,vec2(0,-.24),vec2(-.044,.79),.18,.1);
    c=scaleLayer(c,p,vec2(.018,-.25),vec2(.155,.57),.156,.8);

    c=scaleLayer(c,p,vec2(.022,-.33),vec2(.19,.30),.143,.4);
    c=scaleLayer(c,p,vec2(-.018,-.34),vec2(-.15,.40),.164,.2);
    c=scaleLayer(c,p,vec2(.002,-.36),vec2(.084,.11),.147,.7);
    fragColor=vec4(c,1.);
}
