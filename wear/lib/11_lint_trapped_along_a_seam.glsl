#version 300 es
// Indigo twill with a folded seam, topstitching and loose staple fibres.
// uResolution: framebuffer size in pixels.
precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(.1031,.11369,.13787));
    q += dot(q,q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
    vec2 i=floor(p), f=fract(p);
    f=f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
float grain(vec2 p) {
    return .56*noise2(p)+.28*noise2(p*2.07+12.1)+.16*noise2(p*4.13-8.7);
}

float coverage(float distanceToEdge) {
    float w=max(fwidth(distanceToEdge),.00001);
    return 1.0-smoothstep(-.5*w,.5*w,distanceToEdge);
}
float box(vec2 p,vec2 halfSize,float radius) {
    vec2 d=abs(p)-halfSize+radius;
    return length(max(d,0.0))+min(max(d.x,d.y),0.0)-radius;
}

void main() {
    vec2 p=(2.0*gl_FragCoord.xy-uResolution)/max(1.0,min(uResolution.x,uResolution.y));

    float s=.22*p.x+.045*sin(3.1*p.x);
    vec2 q=vec2(p.x,p.y-s);
    float weave=.5+.5*sin(215.0*q.x+156.0*q.y+1.8*sin(119.0*q.y));
    weave=mix(weave,.5,smoothstep(.6,3.1,fwidth(215.0*q.x+156.0*q.y)));
    vec3 col=vec3(.13,.236,.29)*(.75+.33*weave+.27*grain(q*57.0));
    col*=1.0-.71*exp(-abs(q.y)*34.0);
    col+=vec3(.09,.13,.13)*exp(-abs(q.y-.043)*42.0);
    vec2 stitch=vec2(mod(q.x+.05,.103)-.0515,q.y-.107);
    float thread=box(stitch,vec2(.034,.008),.007);
    col*=1.0-.53*coverage(length(vec2(abs(stitch.x)-.033,stitch.y))-.012);
    col=mix(col,vec3(.76,.58,.34)*(.84+.16*cos(stitch.x*340.0)),coverage(thread));
    // Bent fibres overlap in pockets held against the fold.
    float pixel=2.0/min(uResolution.x,uResolution.y);
    float cell=floor(q.x/.125);
    for(int k=-1;k<=1;k++){
        for(int j=0;j<24;j++){
            vec2 id=vec2(cell+float(k),float(j));
            float seed=hash(id+3.1);
            float clump=smoothstep(.26,.70,grain(vec2(id.x*.73,4.0)));
            vec2 base=vec2((id.x+hash(id+4.9))*.125,
                           .012+(seed-.5)*.14*clump);
            vec2 d=q-base;
            float angle=5.8*hash(id+2.5);
            d=mat2(cos(angle),-sin(angle),sin(angle),cos(angle))*d;
            float strand=.016+.064*seed*clump;
            d.y-=.012*sin(2.7*clamp(d.x/strand,-1.0,1.0)+seed*4.0);
            float fiber=length(vec2(max(abs(d.x)-strand,0.0),d.y))-.0018-.0014*seed;
            col=mix(col,mix(vec3(.44,.46,.46),vec3(.88,.83,.71),seed),(1.0-smoothstep(-.7*pixel,.7*pixel,fiber))*(.28+.68*clump));
        }
    }

    fragColor=vec4(clamp(col,0.0,1.0),1.0);
}
