#version 300 es
// Blackened brass knob with hand-polished flutes and crown.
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
    vec2 q=p-vec2(-.04,.03);
    float r=length(q), a=atan(q.y,q.x+.00001);
    float tooth=.5+.5*cos(24.*a);
    float rad=.628+.034*tooth;
    float m=cloud(p*11.);
    vec3 brass=vec3(.75,.48,.21);
    vec3 col=vec3(.095,.155,.15)*(.72+.54*m);
    col*=1.-.62*exp(-5.*max(0.,length(q-vec2(.07,-.09))-.65));
    float lamp=.5+.5*cos(a-2.15);
    col=mix(col,vec3(.21,.18,.12)*(.5+lamp)+brass*.64*exp(-150.*abs(r-.808))*lamp,edge(r-.82));
    for(int i=0;i<4;i++){
        vec2 d=rot(float(i)*1.5708+.65)*q-vec2(.748,0.);
        float screw=edge(length(d)-.043);
        col=mix(col,brass*(.5+3.*d.y)*(1.-.8*edge(abs(d.x+d.y*.7)-.006)),screw);
    }
    float nick=cloud(q*58.);
    float handling=.5+.5*cos(2.*a-.65);
    float wear=smoothstep(.57,.87,.61*tooth+.35*nick+.18*handling);
    vec3 side=mix(vec3(.105,.088,.062),brass,wear)*(.48+.62*lamp+.29*sin(24.*a));
    col=mix(col,side,edge(r-rad));
    float rim=exp(-55.*abs(r-.526));
    float topWear=smoothstep(.43,.72,rim*(.64+.33*handling)+.43*m+.35*exp(-5.*length(q-vec2(-.18,.16))));
    vec3 face=mix(vec3(.16,.142,.098),brass,topWear)*(.78+.38*m+.22*q.y);
    face+=brass*rim*(.21+.72*lamp)*(.67+.33*nick);
    float turning=.5+.5*cos(r*445.+5.*m);
    face+=brass*.065*turning*topWear;
    face-=.085*exp(-170.*abs(r-.395));
    return mix(col,face,edge(r-.547));
}

void main() {
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y));
    fragColor=vec4(clamp(study(p),0.,1.),1.);
}
