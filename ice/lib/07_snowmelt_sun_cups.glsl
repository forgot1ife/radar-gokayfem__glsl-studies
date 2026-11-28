#version 300 es
// Hollow ablation bowls linked by narrow saddles of granular snow.
// uResolution is the viewport size in pixels. No optional uniforms.
precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;

float hash(vec2 p) {
    vec3 q = fract(p.xyx * vec3(.1031,.11369,.13787));
    q += dot(q,q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
vec2 sceneCoord() {
    return (2.0*gl_FragCoord.xy-uResolution)/max(1.0,min(uResolution.x,uResolution.y));
}

// A smooth blend near the divides rounds the rims between neighboring bowls.
float relief(vec2 p) {
    float nearest = 3.0;
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++) {
        vec2 id = floor(p)+vec2(i,j);
        vec2 d = p-id-.5-.81*(vec2(hash(id+3.2),hash(id+9.2))-.5);
        d.x += .14*d.y*sin(id.y+id.x);
        float bowl = dot(d,d)*(.68+.69*hash(id+1.8));
        float blend = max(.0,.24-abs(nearest-bowl))/.24;
        nearest = min(nearest,bowl)-.06*blend*blend;
    }
    return .56*(1.0-exp(-nearest*3.2));
}
void main() {
    vec2 p = sceneCoord()*vec2(1.86,2.95);
    p.x += .19*p.y;
    p += .48*vec2(noise2(p*.77),noise2(p*.77+17.3));
    p += .16*vec2(noise2(p*1.7),noise2(p*1.7+6.2));
    float h = relief(p);
    vec2 grad = vec2(dFdx(h),dFdy(h))*min(uResolution.x,uResolution.y)/vec2(3.72,5.90);
    vec3 n = normalize(vec3(-grad*1.45,1));
    float diffuse = max(dot(n,normalize(vec3(-.78,.40,.31))),0.0);
    float occlusion = smoothstep(.0,.35,h);
    vec3 shade = mix(vec3(.46,.61,.73),vec3(.64,.73,.78),occlusion);
    vec3 snow = mix(shade,vec3(.99,.956,.87),smoothstep(.0,.89,diffuse));
    snow += .027*(noise2(p*48.0)-.5);
    float grit = smoothstep(.81,.97,noise2(p*27.0))*(1.0-smoothstep(.035,.11,h));
    fragColor = vec4(snow*(1.0-.34*grit),1);
}
