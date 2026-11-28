#version 300 es
// One-sided opaque rime feathers accreted on a slender stem.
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

float stem(float y) { return .20+.17*y+.053*sin(3.1*y); }
void main() {
    vec2 p = sceneCoord();
    float aa = max(.001,fwidth(p.x));
    vec3 col = mix(vec3(.105,.18,.20),vec3(.42,.52,.49),noise2(p*2.1)*.76+.11*p.y+.12);
    float x = p.x-stem(p.y);
    float r = .045+.009*noise2(vec2(p.y*26.0,1));
    vec3 bark = mix(vec3(.13,.104,.089),vec3(.41,.35,.26),noise2(vec2(x*130.0,p.y*15.0)));
    col = mix(col,bark,1.0-smoothstep(r-aa,r+aa,abs(x)));
    // Overlapping tapered crystal blades grow into the prevailing wind.
    for(int j=-13;j<=5;j++) {
        float k = floor(p.y/.038)+float(j);
        float seed = hash(vec2(k,3.0));
        float y = .038*(k+.85*seed);
        float len = .065+.21*seed+.62*pow(noise2(vec2(y*5.0,8)),1.5);
        float along = (stem(y)-p.x+.012)/len;
        float t = clamp(along,0.0,1.0);
        float mid = y+(.055+.21*noise2(vec2(y*6.0,2))+.11*seed)*t+.068*t*t;
        float halfWidth = (.032+.045*seed)*pow(1.0-t,.51)+.001;
        // Jagged crystal terminations split the lee edges of the broad fans.
        halfWidth *= .63+.37*noise2(vec2(t*(13.0+12.0*seed),k));
        float across = p.y-mid;
        float d = max(abs(across)-halfWidth,max(-along,along-1.0)*len);
        float ridge = smoothstep(-.85,.65,across/halfWidth);
        vec3 frost = mix(vec3(.40,.55,.58),vec3(.87,.94,.91),ridge);
        float striae = noise2(vec2(t*3.0,across*138.0+t*4.0+k));
        frost += .17*(striae-.5)+.08*t+.055*(noise2(p*131.0)-.5);
        col = mix(col,frost,1.0-smoothstep(-aa,aa,d));
    }
    fragColor = vec4(col,1);
}
