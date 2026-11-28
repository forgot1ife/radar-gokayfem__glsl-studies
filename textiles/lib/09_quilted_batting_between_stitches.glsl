#version 300 es
// Quilt | padded diamonds with recessed running stitches.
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
float capsule(vec2 p,vec2 a,vec2 b) {
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
}

void main(){
    vec2 p=turn(.09)*field();
    p+=.017*sin(p.yx*3.5);
    vec2 g=turn(.785398)*p*1.72;
    vec2 cell=floor(g), f=fract(g);
    vec2 s=sin(3.141593*f);
    float h=pow(max(.00001,s.x*s.y),.63);
    vec2 slope=.63*h*cos(3.141593*f)/max(s,vec2(.055));
    vec3 n=normalize(vec3(-slope*.96,1.));
    // Fine gathers fan away from the compressed seam into the filled pocket.
    vec2 edge=min(f,1.-f);
    float nearEdge=min(edge.x,edge.y);
    float longitudinal=edge.x<edge.y?g.y:g.x;
    float gather=sin(52.*longitudinal+13.*nearEdge+1.7*sin(14.*longitudinal));
    vec2 transverse=edge.x<edge.y?vec2(1.,0.):vec2(0.,1.);
    n=normalize(n+vec3(transverse*.27*gather*exp(-nearEdge*10.),0.));
    float light=dot(n,normalize(vec3(-.53,.48,.75)));
    vec3 dye=mix(vec3(.72,.325,.235),vec3(.82,.435,.285),hash(cell)*.82);
    vec3 c=dye*(.52+.55*light+.10*h)*linen(p*1.28);
    vec2 dist=min(f,1.-f);
    float seam=min(dist.x,dist.y);
    float threadPhase=fract((dist.x<dist.y?g.y:g.x)/.075);
    float pucker=cos(TAU*threadPhase+16.*seam)*exp(-seam*26.);
    c*=1.+.105*pucker+.026*wave(321.*p.x+2.5*h)*wave(243.*p.y+h);
    c+=vec3(.043,.024,.014)*h*h;
    c*=1.-.34*exp(-seam*70.);
    float along=dist.x<dist.y?g.y:g.x;
    float dash=capsule(vec2(mod(along+.0375,.075)-.0375,seam),
                       vec2(-.017,0.),vec2(.017,0.));
    c=mix(c,vec3(.96,.72,.52)*(.87+.12*wave(along*655.)),cover(dash-.0057));
    fragColor=vec4(c,1.);
}
