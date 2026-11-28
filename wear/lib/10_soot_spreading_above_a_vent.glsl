#version 300 es
// Exhaust fan grille on limewashed plaster.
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
float box(vec2 p,vec2 halfSize,float radius) {
    vec2 d=abs(p)-halfSize+radius;
    return length(max(d,0.0))+min(max(d.x,d.y),0.0)-radius;
}

void main() {
    vec2 p=(2.0*gl_FragCoord.xy-uResolution)/max(1.0,min(uResolution.x,uResolution.y));

    float plaster=grain(p*18.0);
    vec3 col=vec3(.81,.765,.66)*(.91+.15*plaster);
    float h=max(p.y+.52,0.0);
    float age=1.0+.13*(1.0-exp(-.19*max(uTime,0.0)));
    float axis=.14*h*h+.045*sin(h*8.0);
    float eddies=grain(vec2((p.x-axis)*8.0,h*5.0));
    float width=.31+.13*h+.11*(eddies-.5);
    float deposit=exp(-pow(abs(p.x-axis)/width,2.6))*exp(-1.6*h/age);
    deposit*=smoothstep(-.60,-.45,p.y)*(.62+.75*eddies)*(.88+.23*grain(vec2(p.x*22.0,p.y*10.0)));
    deposit*=.82+.18*cos(27.0*(p.x-axis)+5.0*eddies);
    col=mix(col,vec3(.105,.097,.088),clamp(1.4*deposit,0.0,.94));
    vec2 q=p-vec2(0,-.57);
    float plate=box(q,vec2(.50,.215),.035);
    col*=1.0-.27*exp(-22.0*max(box(q+vec2(-.013,.022),vec2(.5,.215),.035),0.0));
    col=mix(col,vec3(.28,.30,.29)*(.95+.1*plaster),coverage(plate));
    col+=vec3(.21)*coverage(abs(plate+.009)-.004);
    for(int i=0;i<5;i++){
        vec2 s=q-vec2(0,float(i-2)*.061);
        float slot=box(s,vec2(.393,.022),.013);
        col=mix(col,vec3(.06,.066,.058),coverage(slot));
        col+=vec3(.30,.30,.27)*coverage(box(s+vec2(0,.015),vec2(.383,.005),.004));
    }
    vec2 bolt=abs(q)-vec2(.453,.161);
    col=mix(col,vec3(.52),coverage(length(bolt)-.015));
    col*=1.0-.61*coverage(max(length(bolt)-.012,abs(bolt.x+bolt.y)-.003));

    fragColor=vec4(clamp(col,0.0,1.0),1.0);
}
