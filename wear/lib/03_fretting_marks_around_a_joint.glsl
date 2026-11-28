#version 300 es
// Oxide fretting arcs around a loaded hex bolt and washer.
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
    vec2 q=p-vec2(-.12,.06);
    float r=length(q), a=atan(q.y,q.x+.00001);
    float grit=noise(q*220.), m=cloud(q*16.);
    vec3 steel=vec3(.39,.415,.42);
    vec3 col=steel*(.75+.28*m+.13*q.y)+.04*noise(p*vec2(3.,260.));
    float seam=abs(q.y+.12*q.x);
    col*=.75+.25*smoothstep(.006,.021,seam);
    float lobes=.45+.55*pow(abs(cos(a-.45)),2.);
    float haloDistance=(r-.53)/(.13*lobes+.014);
    float halo=exp(-haloDistance*haloDistance)*smoothstep(.2,.69,m+.22*grit);
    col=mix(col,mix(vec3(.19,.085,.044),vec3(.62,.27,.095),m),halo*.94);
    float slip=length(q-vec2(.056,-.023));
    float arcs=pow(max(0.,.5+.5*cos(195.*slip+2.*m)),5.)*
        smoothstep(.30,.58,cloud(q*10.))*lobes;
    float crescent=exp(-68.*abs(slip-.518))*smoothstep(.36,.7,lobes);
    col=mix(col,vec3(.19,.10,.065),crescent*.7);
    col=mix(col,vec3(.77,.56,.37),clamp(halo*arcs*1.4,0.,1.));
    float lamp=.5+.5*cos(a-2.2);
    col*=1.-.42*edge(length(q-vec2(.022,-.032))-.497);
    vec3 washer=steel*(.58+.47*lamp+.10*cos(400.*r)+.15*grit);
    washer+=.35*exp(-130.*abs(r-.475))*lamp;
    col=mix(col,washer,edge(r-.491));
    float sector=mod(a+.523599,1.047198)-.523599;
    float hex=r*cos(sector);
    vec3 head=steel*(.44+.75*(.5+.5*cos(a-sector-2.2)));
    head=mix(steel*(.96+.26*m+.14*q.y),head,smoothstep(.273,.28,hex));
    head+=.25*exp(-170.*abs(hex-.278))*lamp;
    return mix(col,head,edge(hex-.327));
}

void main() {
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y));
    fragColor=vec4(clamp(study(p),0.,1.),1.);
}
