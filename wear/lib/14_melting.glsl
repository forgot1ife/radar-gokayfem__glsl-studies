#version 300 es
// Thawing ice cube resting in its own spreading meltwater.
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

float ice(vec3 x,float thaw) {
    float height=.73-.15*thaw;
    x.y-=height*.5;
    x.x+=.025*sin(x.z*5.0+x.y*3.0);
    float radius=.105+.065*thaw;
    vec3 d=abs(x)-vec3(.44,height*.5,.39)+radius;
    return length(max(d,0.0))+min(max(d.x,max(d.y,d.z)),0.0)-radius;
}

void main() {
    vec2 p=(2.0*gl_FragCoord.xy-uResolution)/max(1.0,min(uResolution.x,uResolution.y));

    float thaw=.5+.48*(1.0-exp(-.17*max(uTime,0.0)));
    vec3 eye=vec3(2.7,1.85,3.8);
    vec3 aim=normalize(vec3(0,.34,0)-eye);
    vec3 right=normalize(cross(aim,vec3(0,1,0)));
    vec3 ray=normalize(aim+(.265*p.x)*right+(.265*p.y)*cross(right,aim));
    float floorT=-eye.y/min(ray.y,-.0001);
    vec3 ground=eye+ray*floorT;
    float frost=grain(ground.xz*24.0);
    vec3 col=vec3(.25,.315,.35)*(.9+.19*frost);
    vec2 puddle=ground.xz-vec2(.12,-.03);
    float a=atan(puddle.y,puddle.x);
    float rim=length(puddle*vec2(.87,1.1))-.78-.11*thaw-.09*cos(3.0*a)-.05*sin(5.0*a);
    col=mix(col,vec3(.36,.53,.57)*(.94+.08*frost),coverage(rim));
    col+=vec3(.29,.36,.38)*coverage(abs(rim)-.005)*(.50+.43*sin(a));
    // The submerged footprint occludes light, with a thin meniscus at its edge.
    float footprint=box(ground.xz,vec2(.42,.37),.13);
    col*=1.0-.57*exp(-max(footprint,0.0)*24.0);
    col+=vec3(.14,.21,.21)*exp(-abs(footprint-.023)*78.0)*(.5+.4*cos(a));
    col*=1.0-.48*exp(-2.4*length((ground.xz-vec2(.18,-.14))*vec2(1,1.5)));
    float t=0.0;
    for(int i=0;i<80;i++){
        float dist=ice(eye+ray*t,thaw);
        t+=dist;
        if(dist<.0006 || t>min(floorT,8.0)) break;
    }
    if(t<min(floorT,8.0) && abs(ice(eye+t*ray,thaw))<.002){
        vec3 x=eye+t*ray;
        vec2 e=vec2(.001,0);
        vec3 n=normalize(vec3(ice(x+e.xyy,thaw)-ice(x-e.xyy,thaw),
                              ice(x+e.yxy,thaw)-ice(x-e.yxy,thaw),
                              ice(x+e.yyx,thaw)-ice(x-e.yyx,thaw)));
        vec3 reflected=reflect(ray,n);
        float fres=pow(1.0-max(dot(n,-ray),0.0),3.0);
        vec2 interior=x.xz+vec2(.72,.43)*x.y+.115*refract(ray,n,.75).xz;
        float cloud=grain(interior*8.0);
        col=mix(vec3(.16,.43,.51),vec3(.68,.85,.85),.24+.47*cloud+.13*n.y+.14*n.x);
        float fissure=abs(interior.x+.37*interior.y+.065*grain(interior*17.0)-.19);
        col+=vec3(.17)*exp(-220.0*fissure);
        col*=.69+.31*smoothstep(.0,.10,x.y);
        col+=vec3(.13,.19,.19)*exp(-abs(x.y-.023)*95.0)*max(n.z,0.0);
        col+=vec3(.31,.35,.34)*(fres+.70*pow(max(dot(reflected,normalize(vec3(-.6,.9,.66))),0.0),16.0));
    }

    fragColor=vec4(clamp(col,0.0,1.0),1.0);
}
