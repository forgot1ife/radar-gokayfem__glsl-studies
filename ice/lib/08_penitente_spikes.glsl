#version 300 es
// Aligned snow blades on a high, arid Andean snowfield.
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

float mountains(float x) {
    return .49+.13*sin(x*2.8)+.095*noise2(vec2(x*7.0,3))+.052*noise2(vec2(x*17.0,3));
}
void main() {
    vec2 p = sceneCoord();
    float aa = fwidth(p.y);
    vec3 col = mix(vec3(.65,.78,.82),vec3(.16,.38,.59),smoothstep(.43,1.22,p.y));
    float horizon = mountains(p.x);
    vec3 rock = mix(vec3(.33,.42,.47),vec3(.75,.79,.78),
                    smoothstep(.14,.55,noise2(vec2(p.x*13.0,p.y*25.0))+.22*sin(31.0*p.x+40.0*p.y)));
    col = mix(col,rock,1.0-smoothstep(horizon-aa,horizon+aa,p.y));
    // Successive ranks enlarge toward the viewer. Each blade has a tilted crest
    // and two steep faces meeting along a curved longitudinal arris.
    for(int row=0;row<8;row++) {
        float depth = float(row)/7.0;
        float width = mix(.065,.60,depth*depth);
        float base = .45-1.62*depth*depth;
        float grid = p.x/width+.427*float(row)+.39*sin(p.x*2.2+float(row));
        for(int j=-1;j<=1;j++) {
            float id = floor(grid)+float(j);
            float s = hash(vec2(id,float(row)));
            float x = grid-id-.49-.36*(hash(vec2(id+3.0,float(row)))-.5);
            float ht = width*(.68+1.69*s);
            float v = clamp((p.y-base)/ht,0.0,1.0);
            float center = (.18+.39*s)*v*v+.07*sin(id*4.0)*v;
            float radius = (.45+.32*s)*pow(1.0-v,.81)+.006;
            float edge = max((abs(x-center)-radius)*width,p.y-base-ht);
            float crest = center+(.12+.11*sin(id+3.0*v))*(1.0-v);
            float face = (x-crest)/max(.01,radius);
            float light = 1.0-smoothstep(-.08,.12,face);
            float grooves = noise2(vec2(face*7.0+1.6*sin(v*4.0+id),v*3.0+id))*2.0-1.0;
            vec3 snow = mix(vec3(.35,.53,.68),vec3(.98,.95,.84),.13+.77*light+.06*sin(7.0*v+id));
            snow *= .80+.18*v+.053*grooves*(1.0-v);
            snow = mix(snow,vec3(.74,.82,.85),.36*(1.0-depth));
            col = mix(col,snow,1.0-smoothstep(-aa,aa,edge));
        }
    }
    fragColor = vec4(col,1);
}
