#version 300 es
// Crystalline salt blooms climbing terracotta brick and mortar.
// WebGL2 fullscreen pass. Set uResolution to the drawing-buffer size in pixels.

precision highp float;
precision highp int;
uniform vec2 uResolution;
out vec4 fragColor;

float hash(vec2 p) {
    uvec2 cell=uvec2(ivec2(p));
    uint bits=(cell.x+731u)*15485863u ^ (cell.y+1871u)*32452843u;
    bits=(bits^(bits>>13u))*49979687u;
    bits=(bits^(bits>>16u))*67867967u;
    return float((bits^(bits>>11u))>>8u)/16777216.;
}
float noise(vec2 p) {
    vec2 i=floor(p), f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float cloud(vec2 p) {
    return .54*noise(p)+.27*noise(p*2.07+4.)+.13*noise(p*4.21)+.06*noise(p*8.61);
}
mat2 rot(float a) { return mat2(cos(a),sin(a),-sin(a),cos(a)); }
float edge(float x) { float w=max(.0001,fwidth(x)); return 1.-smoothstep(-w,w,x); }

vec3 study(vec2 p) {
    vec2 q=rot(.045)*p;
    float grain=noise(q*330.), weather=cloud(q*8.);
    vec2 g=q/vec2(.81,.329);
    g.x+=.5*mod(floor(g.y),2.);
    vec2 id=floor(g), f=fract(g);
    vec2 border=min(f,1.-f)*vec2(.81,.329);
    float joint=min(border.x,border.y)+.013*(noise(q*89.)-.5);
    vec3 brick=mix(vec3(.42,.18,.105),vec3(.62,.295,.19),hash(id))*(.79+.42*weather)+.085*(grain-.5);
    vec3 col=mix(vec3(.42,.39,.32)*(.74+.46*grain),brick,smoothstep(.008,.023,joint));
    col*=1.-.19*exp(-190.*abs(joint-.019));
    float tide=.05+.27*sin(q.x*2.3)+.56*(cloud(q*3.4)-.5);
    float damp=tide-q.y;
    float feed=exp(-12.*max(0.,joint-.015));
    float moisture=.48*exp(-3.8*abs(damp))+.31*feed+.45*weather+.18*cloud(q*38.);
    float crystal=noise(q*143.);
    float salt=smoothstep(.73,.99,moisture+.16*(crystal-.5));
    float fringe=exp(-15.*abs(moisture-.77))*smoothstep(.56,.77,crystal);
    col*=1.-.16*smoothstep(.0,.4,damp);
    vec3 mineral=mix(vec3(.68,.655,.57),vec3(.98,.96,.88),.58*grain+.42*weather);
    return mix(col,mineral,clamp(salt*.94+.29*fringe,0.,1.));
}

void main() {
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y));
    fragColor=vec4(clamp(study(p),0.,1.),1.);
}
