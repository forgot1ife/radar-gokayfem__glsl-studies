#version 300 es
// Hanging aerial roots | adventitious roots descend from a banyan limb.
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

float limb(float x){return .63+.106*sin(2.6*x)+.13*x;}
void main(){
    vec2 p=frame();
    vec3 c=woodland(p);
    // Roots share attachment clusters but taper at independently suspended tips.
    for(int i=0;i<27;i++){
        float k=float(i),bundle=floor(k/3.);
        float seed=hash(vec2(k,7.));
        float x=-.89+bundle*.218+(mod(k,3.)-1.)*.033;
        float top=limb(x)-.045;
        float len=.40+.95*hash(vec2(bundle,9.))+.22*seed;
        float t=clamp((top-p.y)/len,0.,1.);
        float sway=.038*sin(6.*t+23.*seed)+.029*sin(10.*t+bundle);
        float center=x+t*(sway+.11*(seed-.5))+.009*sin(t*14.+k);
        float collar=.025*exp(-t*37.);
        float radius=mix(.010+.016*seed,.0022,pow(t,.72))+collar;
        center+=.019*sin(bundle+t*4.)*exp(-t*6.);
        float side=(p.x-center)/radius;
        float d=max(abs(p.x-center)-radius,max(p.y-top,top-len-p.y));
        float sheen=exp(-pow((side+.34)*2.8,2.));
        vec3 root=mix(vec3(.21,.126,.083),vec3(.59,.387,.208),.27+.35*seed+.27*sheen);
        root*=.76+.24*smoothstep(.01,.16,t);
        root+=vec3(.07,.047,.026)*sheen*(.65+.35*sin(39.*t+seed));
        root=mix(root,vec3(.70,.49,.30),.61*smoothstep(.89,1.,t));
        root=mix(woodland(p),root,.65+.35*seed);
        c=mix(c,root,fill(d));
    }
    float y=p.y-limb(p.x);
    float radius=.119-.038*clamp(p.x,-1.,1.)+.013*sin(8.*p.x);
    float bark=noise2(vec2(p.x*4.,y*74.));
    vec3 wood=mix(vec3(.18,.137,.098),vec3(.49,.40,.266),.4+.3*y/radius+.28*bark);
    wood=mix(wood,vec3(.32,.41,.205),.64*smoothstep(.30,.94,y/radius)*noise2(p*21.));
    c=mix(c,wood,fill(abs(y)-radius));
    fragColor=vec4(c,1.);
}
