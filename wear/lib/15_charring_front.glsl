#version 300 es
// A glowing pyrolysis front working across split timber.
// uResolution: framebuffer size in pixels. Optional uTime: elapsed seconds (zero shows mid-process).
precision highp float;
uniform vec2 uResolution;
uniform float uTime;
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

void main() {
    vec2 p=(2.0*gl_FragCoord.xy-uResolution)/max(1.0,min(uResolution.x,uResolution.y));

    float fibers=grain(p*vec2(33.0,3.0));
    float bend=p.x+.048*sin(p.y*3.1)+.013*sin(p.y*8.0);
    float split=.037*exp(-8.0*abs(p.y-.22))*sin(8.0*p.x);
    float rings=.5+.5*cos((bend+split)*93.0+5.5*fibers+.75*sin(14.0*p.y));
    vec3 col=mix(vec3(.38,.207,.115),vec3(.76,.495,.278),.47*rings+.50*fibers);
    float front=p.x-.16*p.y-.13*sin(p.y*4.0)-.32*(grain(p*7.0)-.5)-.13*(1.0-exp(-.24*max(uTime,0.0)));
    col*=mix(.43,1.0,smoothstep(.0,.29,front));
    vec2 q=vec2(bend,p.y)*vec2(12,4)+.3*vec2(fibers,grain(p*13.0));
    vec2 cell=floor(q);
    float near1=8.0,near2=8.0;
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
        vec2 id=cell+vec2(i,j);
        vec2 seed=id+.2+.6*vec2(hash(id),hash(id+1.7));
        float dist=length(seed-q);
        if(dist<near1){near2=near1;near1=dist;} else near2=min(near2,dist);
    }
    float crack=near2-near1;
    float ash=grain(p*38.0);
    vec3 charred=vec3(.095,.091,.088)*(.49+.9*ash+.23*rings);
    charred+=vec3(.16,.15,.14)*exp(-abs(crack-.13)*19.0)*ash;
    float heat=exp(-8.0*abs(front))*(.60+.40*ash);
    charred=mix(charred,vec3(.92,.20,.025)*heat+.012,exp(-19.0*crack));
    col=mix(col,charred,coverage(front));
    col+=vec3(.83,.20,.021)*exp(-abs(front)*138.0)*(.18+.82*ash);

    fragColor=vec4(clamp(col,0.0,1.0),1.0);
}
