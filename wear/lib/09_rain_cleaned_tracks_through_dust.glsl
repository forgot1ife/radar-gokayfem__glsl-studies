#version 300 es
// Rain rivulets cutting clear channels in dust-coated window glass.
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
    vec2 q=rot(-.042)*p;
    float grit=noise(q*395.), powder=cloud(q*17.);
    float panes=.5+.5*tanh(5.*sin(q.x*3.8+.4));
    vec3 glass=mix(vec3(.10,.185,.218),vec3(.22,.335,.37),panes);
    glass+=vec3(.18,.17,.12)*exp(-4.*abs(q.y-.28));
    vec3 dust=mix(vec3(.43,.345,.236),vec3(.71,.62,.46),.57*powder+.43*grit);
    vec3 col=mix(glass,dust,.89);
    for(int i=0;i<2;i++){
        float l=float(i);
        float spacing=.405-.195*l;
        float cell=floor(q.x/spacing+.5);
        float h=hash(vec2(cell,18.+l));
        float end=-1.1+1.93*hash(vec2(cell,31.+l));
        float y=max(q.y,end);
        float bend=.21*(hash(vec2(cell,49.+l))-.5)+.14*sin(y*4.6+16.*h)+.062*sin(10.*y+h*39.)+.2*(h-.5);
        float x=q.x-(cell+bend)*spacing;
        float collected=.68+.36*exp(-2.6*max(0.,q.y-end));
        float width=spacing*(.041+.119*h+.016*sin(y*9.+h))*collected;
        float dist=abs(x)-width+.005*(noise(q*95.)-.5);
        float trail=edge(dist)*smoothstep(end,end+.08,q.y);
        float bank=exp(-abs(dist-.007)/.009)*smoothstep(end,end+.07,q.y);
        col=mix(col,glass+.038*grit,trail*(.84-.17*l));
        float sediment=.5+.5*noise(vec2(y*32.,cell*7.));
        col=mix(col,dust*(.59+.19*grit),bank*sediment);
        float silt=exp(-abs(dist+.006)/.004)*trail;
        col+=vec3(.067,.074,.064)*silt;
        vec2 d=vec2(x,q.y-end)/vec2(width*1.17,width*1.52);
        float r=length(d);
        vec3 drop=glass*(.56+.42*clamp(-d.y,0.,1.))+.28*exp(-12.*abs(r-.88));
        drop+=vec3(.84,.89,.84)*exp(-14.*dot(d-vec2(-.32,.37),d-vec2(-.32,.37)));
        col=mix(col,drop,edge(r-1.));
    }
    return col;
}

void main() {
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y));
    fragColor=vec4(clamp(study(p),0.,1.),1.);
}
