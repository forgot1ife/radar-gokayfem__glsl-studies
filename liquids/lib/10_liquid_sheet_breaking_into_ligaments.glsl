#version 300 es
// A backlit falling sheet develops holes, threads and detached beads.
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


float strandX(float id,float fall,float t) {
    return .22*id+.043*sin(4.*fall+.97*id+.83*t)
                 +.018*sin(9.*fall-.65*id-.76*t);
}
float rootLength(float id,float t) {
    return .99+.21*sin(2.31*id+.72*t)+.09*sin(1.4*t+id);
}
vec3 backdrop(vec2 p) {
    float glow=exp(-1.6*length(p-vec2(-.56,.40)));
    float slat=exp(-4.*abs(p.x-.34*p.y+.46));
    return mix(vec3(.045,.095,.15),vec3(.30,.46,.45),.10+.54*glow+.31*slat);
}
void main() {
    vec2 p=viewPlane(); float t=uTime+5.21;
    float fall=.76-p.y;
    float surface=3., drops=3., rib=0.;
    // Each wet rim has its own span and pinches into a thread.
    for(int j=-3;j<=3;j++) {
        float id=float(j), end=rootLength(id,t);
        float dx=p.x-strandX(id,fall,t);
        float thin=smoothstep(.20+.14*sin(id+1.),end-.02,fall);
        float width=mix(.151+.017*sin(id*1.3),.007+.004*cos(2.*id),thin);
        float d=max(abs(dx)-width,fall-end);
        surface=min(surface,d);
        rib=max(rib,exp(-pow(abs(dx-.36*width)/(.007+.22*width),2.)));
        for(int k=0;k<3;k++) {
            float age=fract(.75*t+float(k)/3.+.21*id);
            float birth=t-age/.75;
            float birthEnd=rootLength(id,birth);
            float x=strandX(id,birthEnd,birth)+.025*age*sin(3.*id+birth);
            float y=.76-birthEnd-.019-.13*age-.62*age*age;
            float radius=(.011+.006*hash(vec2(id,float(k))))*(1.-smoothstep(.75,1.,age));
            drops=min(drops,length((p-vec2(x,y))*vec2(1.,.80))-radius);
        }
    }
    // Offset perforations retain a thick refracting border even before they open.
    float slot=clamp(floor(p.x/.22),-3.,2.);
    float axis=.5*(strandX(slot,fall,t)+strandX(slot+1.,fall,t));
    float age=fract(.39*t+hash(vec2(slot,2.)));
    float hy=.18+.61*age;
    float size=.012+.050*smoothstep(.02,.44,age);
    vec2 local=vec2((p.x-axis-.013*sin(12.*fall+slot))/size,
                    (fall-hy)/(size*(1.4+2.2*age)));
    float hole=(length(local)-1.)*size;
    surface=max(surface,-hole);
    surface=max(surface,p.y-.76-.017*sin(4.*p.x+.43*t));
    float d=min(surface,drops),aa=max(.001,2./min(uResolution.x,uResolution.y));
    vec3 bg=backdrop(p);
    float fold=.5+.5*cos(28.*p.x+1.7*sin(4.*fall+t*.7+p.x));
    vec3 transmitted=backdrop(p+vec2(.27*(fold-.5),-.14))*vec3(.74,1.30,1.35);
    vec3 water=transmitted+vec3(.12,.24,.24)*fold+vec3(.33,.48,.46)*rib;
    water+=vec3(.55,.72,.69)*exp(-abs(d)/.010)*(.48+.52*fold);
    fragColor=vec4(mix(bg,water,1.-smoothstep(-aa,aa,d)),1.);
}
