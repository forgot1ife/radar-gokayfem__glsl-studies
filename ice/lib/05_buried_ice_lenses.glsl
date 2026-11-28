#version 300 es
// Cross-section of layered silt parted by segregated ice lenses.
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

float square(float x) { return x*x; }

void main() {
    vec2 p = sceneCoord();
    float aa = fwidth(p.y);
    float warp = .059*sin(2.7*p.x)+.037*sin(5.8*p.x+1.0);
    float y = p.y-warp;
    float layer = noise2(vec2(p.x*1.8,y*20.0));
    float grain = .41*noise2(p*33.0)+.29*noise2(p*98.0)+.3*layer;
    vec3 col = mix(vec3(.14,.105,.083),vec3(.59,.42,.28),grain);
    col *= .88+.12*sin(88.0*y+layer*3.0);
    for(int j=-3;j<=3;j++) {
        float k = float(j);
        float shifted = p.x*(.83+.35*hash(vec2(k,3)))+.62*k;
        float id = floor(shifted/2.0+.5);
        float seed = hash(vec2(id,k));
        float x = (shifted-2.0*id)/(.51+.47*seed);
        float taper = pow(max(0.0,1.0-x*x),1.35);
        float center = k*.31+.09*sin(k*12.9+5.1)+.045*sin(4.0*p.x+k)+.016*noise2(vec2(p.x*12.0,k));
        float thickness = (.033+.083*seed)*taper;
        float v = y-center;
        float d = max(abs(v)-thickness,(abs(x)-1.0)*.6);
        float depth = v/max(.001,thickness);
        vec3 ice = mix(vec3(.40,.58,.60),vec3(.86,.91,.85),smoothstep(-.88,.75,depth));
        ice += .065*(noise2(vec2(p.x*61.0+v*5.0,v*6.0))-.5);
        ice += .024*sin(depth*17.0+2.2*noise2(p*11.0));
        ice -= .14*exp(-square((depth+.35+.17*sin(p.x*19.0))*9.0));
        col *= 1.0-.32*(1.0-smoothstep(.0,.022,abs(d)))*taper;
        col = mix(col,ice,1.0-smoothstep(-aa,aa,d));
    }
    fragColor = vec4(col,1);
}
