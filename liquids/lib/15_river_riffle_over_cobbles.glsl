#version 300 es
// Shallow current bending over a bed of rounded cobbles.
// uResolution is the viewport size in pixels. Optional uTime is elapsed seconds (default 0).
precision highp float;
uniform vec2 uResolution;
uniform float uTime;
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

vec3 bed(vec2 p) {
    vec3 col = vec3(.12,.15,.12);
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++) {
        vec2 id = floor(p)+vec2(i,j);
        float seed = hash(id);
        vec2 d = p-(id+.5+.45*(vec2(seed,hash(id+5.1))-.5));
        d.x += .19*d.y*sin(seed*21.0);
        d /= vec2(.31+.29*seed,.29+.19*hash(id+3.0));
        float r = length(d);
        vec3 n = normalize(vec3(d,sqrt(max(.001,1.0-r*r))));
        vec3 rock = mix(vec3(.28,.32,.29),vec3(.55,.41,.28),seed);
        float grain = noise2(p*31.0)*.12+noise2(p*8.0)*.14;
        col = mix(col,rock*(.47+.64*max(dot(n,normalize(vec3(-.5,.66,.62))),0.0))+grain*.48,
                  1.0-smoothstep(.94,.94+max(.04,fwidth(p.x)*2.0),r));
    }
    return col;
}
float surface(vec2 p) {
    float current = p.y*18.0+1.9*sin(p.x*5.0+p.y*1.5)+3.0*noise2(p*3.0)-uTime*3.2;
    return .012*sin(current)*(.35+noise2(p*2.7))+.006*sin(current*1.53+p.x*8.0)
           +.020*noise2(p*vec2(5.0,9.0)-vec2(0,uTime*.9))
           +.012*sin(11.0*p.x+8.0*p.y+2.0*noise2(p*4.0)+uTime*.7);
}
void main() {
    vec2 p = sceneCoord();
    p.x += .28*p.y;
    float h = surface(p), e = max(.002,fwidth(p.y));
    vec2 tilt = (vec2(surface(p+vec2(e,0)),surface(p+vec2(0,e)))-h)/e;
    vec3 n = normalize(vec3(-tilt,1));
    float depth = .4+.6*noise2(p*1.3);
    vec3 stone = bed((p+(.075+.065*depth)*tilt)*vec2(3.2,4.2));
    stone = mix(stone,vec3(.12,.24,.22),.38*depth);
    float caustic = exp(-10.0*abs(sin(17.0*p.y+8.0*tilt.y+2.0*p.x)));
    stone += vec3(.12,.12,.065)*caustic*(1.0-depth*.6);
    float sheen = smoothstep(.08,.82,-tilt.y);
    vec3 water = mix(stone*vec3(.72,.94,.85),vec3(.55,.73,.74),.09+.58*sheen);
    float glint = pow(max(dot(n,normalize(vec3(.12,.54,.83))),0.0),105.0);
    fragColor = vec4(water+vec3(.72,.79,.77)*glint*.44,1);
}
