#version 300 es
// Peacock sequins stitched in overlapping rows on a dark knit.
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
    vec2 uv=rot(.16)*p*5.0;
    float weave=sin(80.*uv.x)*sin(75.*uv.y);
    vec3 col=vec3(.025,.052,.062)+.014*weave;
    for(int j=-1;j<=1;j++){
        float row=floor(uv.y)+float(j);
        float off=.5*mod(row,2.);
        for(int k=-1;k<=1;k++){
            float x=floor(uv.x-off)+float(k);
            vec2 id=vec2(x,row);
            float seed=hash(id);
            vec2 d=uv-id-vec2(off+.5,.5)+.08*(vec2(seed,hash(id+7.))-.5);
            vec2 q=rot(.32*(seed-.5))*d/vec2(.595,.69);
            float r=length(q);
            float angle=atan(q.y,q.x+.00001);
            float facet=floor((angle+3.14159)*1.27324);
            float fold=sin(id.x*.44+id.y*.28)*.8;
            float glint=pow(max(0.,cos(facet*.7854+fold+1.4*seed)),9.);
            float broad=.5+.5*cos(angle+.7+fold);
            vec3 dye=mix(vec3(.018,.48,.45),vec3(.45,.14,.39),smoothstep(.36,.76,cloud(id*.13)+.08*seed));
            vec3 metal=dye*(.48+.65*seed)+glint*vec3(.75,.70,.46)*smoothstep(.22,.66,r);
            metal+=dye*.25*broad+.14*vec3(.6,.85,1.)*exp(-16.*abs(r-.58))*broad;
            metal+=.38*exp(-55.*abs(r-.94))*(.5+.5*cos(angle-2.));
            float hole=length(q-vec2(.0,.13));
            metal=mix(metal,vec3(.018,.03,.044),edge(hole-.15));
            float stitch=length((q-vec2(.015,.34))*vec2(1.,.24));
            metal=mix(metal,vec3(.19,.24,.18),edge(stitch-.034));
            col*=1.-.55*edge(length(q+vec2(.04,.09))-1.03);
            col=mix(col,metal,edge(r-1.));
        }
    }
    return col;
}

void main() {
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y));
    fragColor=vec4(clamp(study(p),0.,1.),1.);
}
