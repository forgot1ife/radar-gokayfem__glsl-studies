#version 300 es
// Velvet | garnet pile brushed across folds in raking light.
// WebGL2: draw a fullscreen triangle and set uResolution to the framebuffer size in pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
const float TAU = 6.28318530718;
vec2 field() { return (2.0*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y)); }
mat2 turn(float a) { return mat2(cos(a),sin(a),-sin(a),cos(a)); }
float hash(vec2 p) { vec3 v=fract(p.xyx*vec3(.1031,.11369,.13787)); v+=dot(v,v.yzx+19.19); return fract((v.x+v.y)*v.z); }

float fold(vec2 p) {
    float phase=4.8*p.x+2.*p.y+1.22*sin(2.35*p.y-.65*p.x);
    return .125*cos(phase)+.031*cos(2.*phase+.45)+.042*sin(3.*p.y-p.x);
}
void main(){
    vec2 p=turn(-.24)*field();
    vec2 grad=vec2(fold(p+vec2(.001,0.))-fold(p-vec2(.001,0.)),
                   fold(p+vec2(0.,.001))-fold(p-vec2(0.,.001)))*500.;
    vec3 n=normalize(vec3(-grad,1.));
    // Broad hand marks bend the pile continuously across the drape.
    float mark=p.y+.24*sin(2.5*p.x+.7*p.y)+.16*p.x*p.x;
    float stroke=.5+.5*sin(mark*6.+1.8*sin(2.3*p.x+mark));
    float wind=sin(3.4*p.x+2.7*p.y)+.45*sin(6.7*p.y-1.2*p.x);
    float lay=.7+1.25*stroke+.42*wind+.15*sin(12.*p.x+3.*mark);
    vec2 tangent=vec2(cos(lay),sin(lay));
    float nap=dot(tangent,normalize(vec2(-.76,.65)));
    float grazing=pow(clamp(.40+.80*dot(n,normalize(vec3(-.88,.18,.43))),0.,1.),2.6);
    float diffuse=.57+.43*max(0.,dot(n,normalize(vec3(-.73,.34,.59))));
    float streak=.5+.5*sin(31.*mark+2.5*sin(9.*p.y)+sin(17.*p.x));
    float brushLight=(.75+.25*nap)*(.94+.06*streak);
    vec3 c=vec3(.265,.020,.064)*diffuse*brushLight
          +vec3(.52,.159,.236)*grazing*(.72+.26*nap);
    // Short, overlapping tufts: each has a shaded root and a light-catching tip.
    vec2 grid=p*60.;
    vec2 cell=floor(grid);
    float pixel=120./max(min(uResolution.x,uResolution.y),1.);
    float relief=0.;
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
        vec2 id=cell+vec2(i,j);
        float seed=hash(id);
        vec2 start=id+vec2(seed,hash(id+37.));
        float a=lay+.65*(seed-.5);
        vec2 axis=vec2(cos(a),sin(a));
        vec2 rel=grid-start;
        float extent=.57+.57*hash(id+14.);
        float t=clamp(dot(rel,axis)/extent,0.,1.);
        float dist=length(rel-axis*t*extent);
        float w=.055+.045*(1.-t);
        float strand=1.-smoothstep(max(0.,w-.48*pixel),w+.48*pixel,dist);
        relief+=strand*mix(-.29,.61,t)*(.6+.55*seed);
    }
    c*=1.+relief*(1.-smoothstep(.6,1.3,pixel));
    c+=vec3(.054,.018,.028)*max(relief,0.)*(.6+grazing);
    fragColor=vec4(c,1.);
}
