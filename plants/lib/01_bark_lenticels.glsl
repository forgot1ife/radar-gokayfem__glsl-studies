#version 300 es
// Bark lenticels | corky horizontal pores on a young cherry trunk.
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

void main(){
    vec2 p=frame();
    vec3 c=woodland(p);
    float radius=.66-.035*p.y;
    float x=(p.x-.10*p.y)/radius;
    float z=sqrt(max(.001,1.-x*x));
    float arc=asin(clamp(x,-1.,1.));
    float grain=noise2(vec2(arc*43.,p.y*4.));
    vec3 bark=mix(vec3(.28,.134,.095),vec3(.56,.34,.23),grain*.58+.3*noise2(p*7.));
    // Offset the rows and scatter each slit within its own patch of periderm.
    vec2 tile=vec2(arc*2.55,p.y*9.1);
    tile.x+=.45*floor(tile.y);
    vec2 id=floor(tile),q=fract(tile)-.5;
    float seed=hash(id);
    q.x+=.13*(seed-.5);
    q.y+=.44*(hash(id+3.)-.5);
    q.y+=.054*sin(9.*q.x+seed*12.)+.023*(noise2(p*87.)-.5);
    float ridge=(length(q/vec2(.11+.27*seed,.052+.032*seed))-1.)*.022;
    float slit=(length((q-vec2(.008,.016))/vec2(.08+.21*seed,.034))-1.)*.012;
    bark=mix(bark,vec3(.72,.52,.35),fill(ridge)*.91);
    bark=mix(bark,vec3(.22,.12,.083),fill(slit)*.87);
    bark+=.046*(noise2(vec2(arc*18.,p.y*53.))-.5);
    bark+=vec3(.056,.039,.029)*exp(-pow((x+.46)*4.,2.));
    bark*=.46+.69*max(dot(vec2(x,z),normalize(vec2(-.57,.83))),0.);
    c=mix(c,bark,fill((abs(x)-1.)*radius));
    fragColor=vec4(c,1.);
}
