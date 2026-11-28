#version 300 es
// An oblique view into a rotating free-surface depression over a drain.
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

float surface(vec2 p,float t) {
    float r=length(p), a=atan(p.y,p.x);
    float bowl=-.72/(1.+pow(r/.215,2.));
    float spiral=sin(4.*a+16.*log(r+.10)+2.7*t);
    return bowl+.017*spiral*smoothstep(.055,.24,r)*exp(-.9*r)+.006*sin(27.*r-t);
}
void main() {
    vec2 uv=viewPlane(); float t=uTime+6.13;
    vec2 plane=vec2(uv.x,(uv.y-.15)/.78);
    // Intersect an oblique view ray with the depressed free surface.
    vec2 p=plane; float last=0., z=0.;
    for(int i=0;i<38;i++) {
        z=.09-.023*float(i);
        p=plane-vec2(0.,z*.70);
        if(z<=surface(p,t)) {
            float hi=last,lo=z;
            for(int j=0;j<5;j++) {
                float m=.5*(hi+lo);
                if(m>surface(plane-vec2(0.,m*.70),t)) hi=m; else lo=m;
            }
            z=.5*(hi+lo); break;
        }
        last=z;
    }
    p=plane-vec2(0.,z*.70);
    vec2 e=vec2(.002,0.);
    vec2 grad=vec2(surface(p+e,t)-surface(p-e,t),surface(p+e.yx,t)-surface(p-e.yx,t))/.004;
    vec3 n=normalize(vec3(-grad,1.));
    vec3 ray=reflect(normalize(vec3(0.,.54,-.84)),n);
    float r=length(p), a=atan(p.y,p.x);
    vec2 bottom=p-.11*n.xy;
    float brush=noise2(bottom*vec2(4.,160.));
    vec3 water=mix(vec3(.034,.18,.19),vec3(.23,.55,.55),smoothstep(.04,.69,r));
    water+=.045*brush;
    float glint=exp(-11.*abs(ray.x+.49))*smoothstep(-.1,.62,ray.z);
    water+=vec3(.46,.62,.62)*glint;
    // Suspended flecks trace the spiral against the brushed basin floor.
    float turn=a+3.4*log(r+.1)+.69*t;
    vec2 advected=vec2(cos(turn),sin(turn))*r;
    float sampleWidth=max(length(dFdx(advected)),length(dFdy(advected)))*48.;
    float flecks=smoothstep(.78,.93,noise2(advected*48.))/
                 (1.+sampleWidth*sampleWidth);
    water+=vec3(.12,.15,.13)*flecks*smoothstep(.07,.26,r);
    float caustic=pow(.5+.5*cos(33.*r+4.*sin(a*3.-t)+2.*noise2(bottom*7.)),8.);
    water+=.025*caustic*smoothstep(.38,.82,r);
    float helix=.5+.5*cos(4.*a+16.*log(.10+r)+2.7*t);
    water+=.11*pow(helix,10.)*exp(-2.*r)*smoothstep(.05,.16,r);
    float throat=1.-smoothstep(.040,.078,r);
    water=mix(water,vec3(.024,.057,.064),throat);
    fragColor=vec4(water,1.);
}
