#version 300 es
// Expanding capillary wave trains under an overcast sky.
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

void main() {
    vec2 p = sceneCoord()*vec2(1.15,1.72);
    vec2 cell = floor(p), slope = vec2(0);
    float splash = 0.0;
    for(int j=-2;j<=2;j++) for(int i=-2;i<=2;i++) {
        vec2 id = cell+vec2(i,j);
        vec2 center = id+.12+.76*vec2(hash(id+12.3),hash(id+4.2));
        float age = fract(.28*uTime+hash(id+8.1));
        vec2 delta = p-center;
        float r = length(delta), front = r-1.35*age;
        float envelope = exp(-78.0*(front+.11)*(front+.11))
                       *smoothstep(0.0,.09,age)*(1.0-smoothstep(.66,1.0,age));
        float phase = front*(46.0+12.0*hash(id+2.3));
        slope += .20*delta/max(r,.001)*sin(phase)*envelope
               /(1.0+.85*r)*(1.0-smoothstep(.65,2.8,fwidth(p.y)*64.0));
        splash += exp(-r*r*1600.0-age*16.0);
    }
    slope += .038*vec2(sin(p.y*7.0+uTime*.3),sin(p.x*5.0+p.y*3.0));
    vec3 n = normalize(vec3(-slope,1.0));
    vec3 reflection = reflect(normalize(vec3(.12,.72,-.68)),n);
    // Displaced reeds in the sky reflection, and silt visible through calmer water.
    vec2 mirror = p*.72+reflection.xy*1.8;
    float canopy = noise2(mirror*1.8)*.65+.35*noise2(mirror*4.7);
    vec2 bed = p+reflection.xy*.18;
    float sediment = .72*noise2(bed*4.0)+.28*noise2(bed*28.0);
    float sky = smoothstep(.24,.88,reflection.y+.16*noise2(p*1.4+reflection.xy));
    vec3 color = mix(vec3(.052,.145,.143),vec3(.62,.72,.69),sky);
    color = mix(color,vec3(.12,.20,.145),.62*smoothstep(.43,.69,canopy));
    color = mix(color,vec3(.13,.18,.12)+vec3(.22,.17,.095)*sediment,.41*(1.0-sky*.7));
    color += vec3(.72,.83,.78)*pow(max(dot(reflection,normalize(vec3(.18,.6,.78))),0.0),95.0)*.28;
    fragColor = vec4(color+splash*.45,1);
}
