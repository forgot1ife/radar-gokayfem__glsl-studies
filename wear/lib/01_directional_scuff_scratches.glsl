#version 300 es
// Cross-lit swipe marks on brushed blue-black sheet steel.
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
    vec2 q=rot(-.31)*p;
    float shine=exp(-3.*abs(q.x+.34*q.y+.26));
    vec3 col=vec3(.105,.16,.205)+shine*vec3(.22,.24,.25);
    col+=.028*(noise(q*vec2(8.,480.))-.5);
    for(int layer=0;layer<3;layer++){
        float l=float(layer);
        vec2 g=rot(.065*(l-1.))*q*vec2(1.8,53.+l*11.)+17.*l;
        float row=floor(g.y);
        g.x+=hash(vec2(row,13.+l))*5.3;
        vec2 id=floor(g), f=fract(g)-.5;
        float h=hash(id);
        float reach=.04+.44*h*h;
        float line=f.y-(hash(id+9.)-.5)*.46-.25*f.x-.11*f.x*f.x;
        float taper=smoothstep(0.,.13,reach-abs(f.x));
        float width=(.017+.072*h)*taper;
        float sweep=q.y-.15*sin(2.*q.x)-.12*q.x+.21;
        float band=exp(-6.*sweep*sweep)*(.31+.69*cloud(q*vec2(2.7,7.)));
        band+=.41*exp(-11.*abs(q.y-.48+.13*q.x))*smoothstep(-1.,.0,q.x);
        float coverage=taper*band*smoothstep(.14,.67,h);
        col-=vec3(.21)*coverage*edge(abs(line)-width);
        col+=vec3(.87,.82,.71)*coverage*edge(abs(line-.105)-width*.67);
    }
    return col;
}

void main() {
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y));
    fragColor=vec4(clamp(study(p),0.,1.),1.);
}
