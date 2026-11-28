#version 300 es
// A flaking painted steel plate corroding from a bolted joint.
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

    float grit=grain(p*64.0);
    float seam=p.x+.37+.09*p.y;
    vec2 bolt=p-vec2(-.38,.12);
    float age=.045*(1.0-exp(-.24*max(uTime,0.0)));
    float islands=grain(p*4.4)+.22*grain(p*18.0);
    float front=min(abs(seam)*.98,length(bolt)*.68)-.15-age+.65*(islands-.56);
    vec3 col=vec3(.33,.52,.53)*(.83+.27*grit);
    float run=exp(-7.0*abs(seam-.085*sin(p.y*2.0)))*(1.0-smoothstep(-.9,.16,p.y));
    col=mix(col,vec3(.58,.32,.17),run*.55);
    vec3 oxide=mix(vec3(.235,.102,.057),vec3(.70,.305,.103),smoothstep(.23,.77,grain(p*19.0)+.25*grit));
    oxide*=.52+.49*grit+.22*smoothstep(-.11,0.0,front);
    col=mix(col,vec3(.15,.17,.15),coverage(front-.013));
    col=mix(col,oxide,coverage(front));
    col+=vec3(.18,.16,.095)*coverage(abs(front-.019)-.004);
    col*=1.0-.58*exp(-abs(seam)*161.0);
    float a=atan(bolt.y,bolt.x);
    float hex=length(bolt)*cos(mod(a+.524,1.0472)-.5236)-.089;
    col*=1.0-.55*coverage(length(bolt-vec2(.008,-.012))-.127);
    col=mix(col,oxide*.72,coverage(length(bolt)-.121));
    col=mix(col,oxide*(.84+.23*cos(floor((a+.524)/1.0472)*1.0472-1.9)),coverage(hex));
    col+=vec3(.23,.15,.078)*coverage(abs(hex+.005)-.0045);
    // A recessed drive remains visible through the corroded bolt head.
    float drive=box(mat2(.94,-.342,.342,.94)*bolt,vec2(.049,.009),.005);
    col=mix(col,vec3(.14,.098,.068),coverage(drive));
    col+=vec3(.11,.068,.03)*coverage(abs(drive-.003)-.002);

    fragColor=vec4(clamp(col,0.0,1.0),1.0);
}
