#version 300 es
// Satin stitch | a gold and persimmon feather on indigo linen.
// WebGL2: draw a fullscreen triangle and set uResolution to the framebuffer size in pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
float square(float x) { return x*x; }
const float TAU = 6.28318530718;
vec2 field() { return (2.0*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y)); }
mat2 turn(float a) { return mat2(cos(a),sin(a),-sin(a),cos(a)); }
float cover(float d) { float w=max(fwidth(d)*0.55,0.00015); return 1.0-smoothstep(-w,w,d); }
float hash(vec2 p) { vec3 v=fract(p.xyx*vec3(.1031,.11369,.13787)); v+=dot(v,v.yzx+19.19); return fract((v.x+v.y)*v.z); }
float wave(float a) { return cos(a)*exp(-0.14*square(min(fwidth(a),12.0))); }
float linen(vec2 p) {
    vec2 t=p*vec2(56.,68.);
    float over=mod(floor(t.x)+floor(t.y),2.);
    return .88+.075*mix(wave(t.x*TAU),wave(t.y*TAU),over)+.05*hash(floor(t));
}

void main() {
    vec2 p=turn(-.49)*field();
    vec3 c=vec3(.095,.17,.205)*linen(p)*(.97+.035*cos(p.x*6.));
    float t=clamp((p.y+.85)/1.70,0.,1.);
    float mid=.115*sin(t*TAU-.7);
    float x=p.x-mid;
    float width=.41*pow(max(0.,sin(t*3.14159)),.80)*(.83+.26*t);
    float direction=x<0.?-1.:1.;
    float barbPhase=6.*p.y+direction*.61;
    float cut=pow(max(0.,cos(TAU*barbPhase)),12.);
    width*=1.-.065*cut;
    float edge=max(abs(x)-width,abs(p.y)-.85);
    c*=1.-.36*exp(-max(edge,0.)*72.);
    // The mirrored stitch direction makes the central quill a raised ridge.
    float course=31.*(p.y-.61*abs(x)-.46*x*x+.016*sin(13.*p.y));
    float thread=.5+.5*wave(TAU*course);
    float span=clamp(abs(x)/max(width,.001),0.,1.);
    vec3 gold=mix(vec3(.76,.27,.095),vec3(.99,.69,.29),smoothstep(-.02,.02,x));
    float filament=.5+.5*wave(TAU*(course*3.+.11*sin(52.*x)));
    float glint=exp(-42.*(span-.38-.12*sin(t*9.))*(span-.38-.12*sin(t*9.)));
    gold*=.85+.10*filament+.08*hash(vec2(floor(course),direction));
    vec3 silk=vec3(.27,.21,.14)*glint*thread+gold*(.63+.23*thread+.24*sin(3.14159*span))
        +vec3(.19,.14,.07)*pow(thread,4.)*square(sin(3.14159*span));
    c=mix(c,silk,cover(edge));
    float shaft=max(abs(x)-.009*(1.4-t),max(p.y-.77,-.99-p.y));
    c=mix(c,vec3(.98,.75,.40)*(.87+.12*wave(p.y*400.)),cover(shaft));
    fragColor=vec4(c,1.);
}
