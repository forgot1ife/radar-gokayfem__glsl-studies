#version 300 es
// Two sessile droplets draw together on a brushed copper surface.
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

float dropField(vec2 q,float stage) {
    // Smooth union of spherical-cap footprints gives a saddle in the bridge.
    float left=.36-length(q-vec2(-.359,.025));
    float right=.292-length(q-vec2(.304,-.022));
    float blend=.070+.51*stage;
    float t=clamp(.5+.5*(left-right)/blend,0.0,1.0);
    return mix(right,left,t)+blend*t*(1.0-t);
}
float dropHeight(vec2 q,float stage) {
    float d=max(dropField(q,stage),0.0);
    float radius=mix(.292,.36,smoothstep(-.10,.25,-q.x));
    return .83*sqrt(max(d*(2.0*radius-d),0.0));
}

void main() {
    vec2 p=(2.0*gl_FragCoord.xy-uResolution)/max(1.0,min(uResolution.x,uResolution.y));

    float stage=.34+.65*(1.0-exp(-.89*max(uTime,0.0)));
    vec2 q=vec2(p.x,p.y*1.19);
    float h=dropHeight(q,stage);
    float polish=grain(p*vec2(4.0,135.0));
    vec3 metal=mix(vec3(.39,.211,.136),vec3(.74,.47,.31),.35+.4*polish+.16*sin(p.y*3.0));
    vec3 col=metal;
    float field=dropField(q,stage);
    float contact=exp(-max(-dropField(q+vec2(.018,-.025),stage),0.0)*36.0);
    col*=1.0-.31*contact;
    float e=max(.001,1.0/min(uResolution.x,uResolution.y));
    vec2 grad=vec2(dropHeight(q+vec2(e,0),stage)-dropHeight(q-vec2(e,0),stage),
                   dropHeight(q+vec2(0,e),stage)-dropHeight(q-vec2(0,e),stage))/(2.0*e);
    vec3 n=normalize(vec3(-grad,1.0));
    vec3 ray=reflect(vec3(0,0,-1),n);
    float fresnel=.035+.87*pow(1.0-n.z,4.0);
    vec3 water=metal*vec3(.89,.94,.93)*(.86+.24*n.z);
    water+=vec3(.10,.084,.045)*sin(4.1*q.x+.6)*h;
    vec3 env=mix(vec3(.082,.099,.108),vec3(.77,.85,.86),smoothstep(.13,.87,ray.y));
    water=mix(water,env,.17+.77*fresnel);
    float window=box((ray.xy-vec2(-.36,.53))*vec2(1,1.4),vec2(.29,.087),.044);
    water+=vec3(.79,.82,.79)*(1.0-smoothstep(-.026,.05,window))*smoothstep(-.20,.26,ray.z);
    water+=vec3(.17,.19,.18)*exp(-pow(abs(ray.x+.62*ray.y-.80)/.064,2.0));
    col=mix(col,water,coverage(-field));

    fragColor=vec4(clamp(col,0.0,1.0),1.0);
}
