#version 300 es
// Rafting pancake floes with slushy centers and rolled rims.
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

void main() {
    vec2 p = sceneCoord()*vec2(1.62,2.24);
    p.x += .13*p.y+.24*sin(p.y*1.6);
    p.y += .17*sin(p.x*1.8);
    float aa = fwidth(p.y);
    float chop = noise2(p*vec2(13,42));
    vec3 col = mix(vec3(.085,.18,.23),vec3(.32,.44,.46),chop*.68);
    for(int j=-1;j<=1;j++) {
        float row = floor(p.y)+float(j);
        float shift = hash(vec2(row,5.7));
        for(int i=-1;i<=1;i++) {
            vec2 id = vec2(floor(p.x-shift)+float(i),row);
            float s = hash(id+3.6);
            vec2 center = id+vec2(.5+shift,.5)+.46*(vec2(hash(id+.32),hash(id+4.2))-.5);
            vec2 d = p-center;
            d.x += .07*sin(id.y+4.0)*d.y;
            float radius = .19+.41*sqrt(s);
            d.x *= .87+.31*hash(id+8.3);
            float r = length(d)/radius+.13*(noise2(p*8.0)-.5)+.024*sin(d.x*33.0+d.y*12.0);
            float crest = .80+.10*noise2(p*17.0);
            float ridge = (r-crest)/.091;
            float height = exp(-ridge*ridge)*(.63+.37*noise2(p*16.0));
            float slope = -2.0*ridge*height;
            vec2 radial = d/max(.001,length(d));
            vec3 n = normalize(vec3(-radial*slope*1.9,1));
            float light = max(dot(n,normalize(vec3(-.56,.63,.54))),0.0);
            float slush = noise2(p*29.0)*.09+noise2(p*75.0)*.04;
            vec3 surface = mix(vec3(.42,.54,.57)+.08*noise2(p*7.0),vec3(.75,.81,.79),height)+slush;
            surface *= .68+.48*light;
            col *= 1.0-.22*(1.0-smoothstep(.96,1.11,r));
            col = mix(col,surface,1.0-smoothstep(1.0-aa/radius,1.0+aa/radius,r));
        }
    }
    fragColor = vec4(col,1);
}
