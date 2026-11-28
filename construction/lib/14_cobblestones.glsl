#version 300 es
// Cobblestones | fan-laid granite setts after rain
// WebGL2: draw a fullscreen triangle and set uResolution to the viewport size in pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
const float PI = 3.14159265;
vec2 view() { return (gl_FragCoord.xy-.5*uResolution)/max(1.,min(uResolution.x,uResolution.y)); }
float hash(vec2 p) {
    vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
    vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float grain(vec2 p) { return noise2(p)*.55+noise2(p*2.11)*.29+noise2(p*4.37)*.16; }
float box(vec2 p, vec2 b, float r) {
    vec2 q=abs(p)-b+r;
    return length(max(q,0.))+min(max(q.x,q.y),0.)-r;
}
float cover(float d) { float w=max(.0002,fwidth(d)); return 1.-smoothstep(-.5*w,.5*w,d); }

void main(){
    vec2 p=view()*6.3;
    // Each ring has a whole number of setts. Matching the count to its
    // circumference keeps the wedge width consistent all the way around.
    vec2 ray=p-vec2(-.85,-2.55);
    float radius=length(ray), theta=atan(ray.y,abs(ray.x)+abs(ray.y)<1e-7?1.:ray.x);
    float ring=max(0.,floor((radius-.47)/.49));
    float mid=.715+.49*ring;
    float count=max(6.,floor(2.*PI*mid/.72+.5));
    float turn=(theta/(2.*PI)+.5)*count+.5*mod(ring,2.);
    vec2 id=vec2(mod(floor(turn),count),ring);
    vec2 q=vec2(fract(turn)-.5,(radius-mid)/.49);
    float h=hash(id), rough=grain(p*24.);
    float e=-box(q,vec2(.479,.47),.17)+.038*(rough-.5);
    if(radius<.47){ e=(.455-radius)/.49; h=.31; }
    float b=smoothstep(0.,.18,e);
    float n=clamp((dFdy(e)-dFdx(e))*min(uResolution.x,uResolution.y)*.075,-1.,1.);
    vec3 rock=mix(vec3(.236,.252,.268),vec3(.55,.48,.416),h);
    rock*=.83+.22*rough+.22*grain(p*5.+h);
    rock*=.94+.43*n*(1.-b);
    rock+=vec3(.19,.22,.23)*pow(max(n,0.),4.)*(1.-b);
    rock+=.12*smoothstep(.68,.82,rough);
    vec3 sand=vec3(.095,.094,.088)+.095*rough;
    fragColor=vec4(mix(sand,rock,smoothstep(-.018,.022,e)),1.);
}
