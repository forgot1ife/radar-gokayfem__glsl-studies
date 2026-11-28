#version 300 es
// Filament bundles heaving loose clods above a dark soil bed.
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

vec3 earth(vec2 p) {
    float grain = .42*noise2(p*16.0)+.32*noise2(p*53.0)+.26*noise2(p*152.0);
    return mix(vec3(.075,.050,.040),vec3(.53,.36,.21),grain*grain*1.8);
}
float square(float x) { return x*x; }

void main() {
    vec2 p = sceneCoord();
    float aa = fwidth(p.x);
    vec3 col = mix(vec3(.21,.24,.21),vec3(.68,.63,.49),.63*noise2(p*2.0)+.17*p.y+.2);
    for(int j=-1;j<=1;j++) {
        float id = floor(p.x/.68+.5)+float(j);
        float seed = hash(vec2(id,4.3));
        float base = -.60+.05*sin(id*8.1);
        float height = .58+.55*hash(vec2(id,1.1));
        float t = clamp((p.y-base)/height,0.0,1.0);
        float lean = .13*sin(id*5.3+1.0);
        float origin = id*.68+.14*sin(id*9.1+1.2);
        float axis = origin+lean*t*t;
        float bundle = .14+.14*seed;
        float x = p.x-axis;
        // Each blade curves independently as the soil cap rises.
        for(int k=-11;k<=11;k++) {
            float f = float(k), s = hash(vec2(f,id));
            float center = (f+.82*(s-.5))*bundle/11.0*(.62+.38*t)
                         +(.025+.06*s)*sin(t*4.0+seed*3.4+s)*t;
            float rad = .004+.010*s;
            float d = max(abs(x-center)-rad,max(base-p.y,p.y-base-height+.029*abs(f/11.0)));
            float side = clamp((x-center)/rad,-1.0,1.0);
            vec3 blade = mix(vec3(.25,.35,.33),vec3(.86,.91,.81),.48-.40*side+.12*s);
            blade += .19*exp(-square((side+.45)*4.0));
            col = mix(col,blade,1.0-smoothstep(-aa,aa,d));
        }
        float capY = base+height+.035;
        float crust = length(vec2((p.x-origin-lean)/(bundle*1.24),(p.y-capY)/(.11+.05*seed)))-1.0;
        crust += .31*(noise2(p*31.0)-.5)+.18*sin(p.x*38.0+id);
        vec3 cap = earth(p)*(.73+.48*smoothstep(capY-.08,capY+.08,p.y));
        col = mix(col,cap,1.0-smoothstep(-aa*7.0,aa*7.0,crust));
    }
    float ground = -.57+.10*(noise2(vec2(p.x*9.0,0))-.5)+.03*noise2(p*52.0);
    fragColor = vec4(mix(col,earth(p),1.0-smoothstep(ground-aa,ground+aa,p.y)),1);
}
