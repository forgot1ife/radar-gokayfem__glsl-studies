#version 300 es
// A clear, uneven freezing-rain sheath around twisted steel.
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

vec3 backdrop(vec2 p) {
    float branch = .5+.5*sin(3.1*p.x-2.2*p.y+1.7*noise2(p*2.0));
    return mix(vec3(.20,.28,.29),vec3(.74,.78,.72),.65*branch+.30*noise2(p*3.0));
}
float square(float x) { return x*x; }

void main() {
    vec2 p = sceneCoord();
    float axis = .16*p.x+.043*p.x*p.x-.02;
    float y = p.y-axis;
    float bottom = -.18-.064*noise2(vec2(p.x*4.0,1));
    bottom -= .066*pow(.5+.5*cos(5.4*p.x),7.0);
    float top = .136+.019*noise2(vec2(p.x*7.0,5));
    float v = (2.0*y-top-bottom)/(top-bottom);
    float z = sqrt(max(.0001,1.0-v*v));
    float aa = fwidth(p.y);
    vec3 bg = backdrop(p);
    vec3 through = backdrop(p+vec2(.04*v,-.52*v*z));
    float wireY = y*.78+.016*sin(3.0*p.x)-.014*v;
    float phase = 66.0*p.x+2.8*asin(clamp(wireY/.046,-1.0,1.0));
    float twist = .5+.5*cos(phase);
    float metal = sqrt(max(0.0,1.0-square(wireY/.045)));
    vec3 steel = mix(vec3(.12,.15,.15),vec3(.55,.57,.55),(.24+.76*twist)*metal);
    through = mix(through,steel,1.0-smoothstep(.042-aa,.046+aa,abs(wireY)));
    through *= 1.0-.15*exp(-square((v+.46)*5.0));
    vec3 ice = mix(through,vec3(.64,.84,.85),.12+.20*(1.0-z));
    ice += .58*exp(-square((v-.76)*16.0))+.28*exp(-square((v+.89)*22.0));
    // Entrained bubbles cluster below the conductor.
    vec2 b = vec2(p.x*48.0,y*56.0);
    vec2 d = fract(b)-.5;
    float bubble = (1.0-smoothstep(.09,.09+48.0*aa,length(d)))*step(.90,hash(floor(b)));
    ice += bubble*smoothstep(.04,.14,-y)*.45;
    float edge = max(y-top,bottom-y);
    fragColor = vec4(mix(bg,ice,1.0-smoothstep(-aa,aa,edge)),1);
}
