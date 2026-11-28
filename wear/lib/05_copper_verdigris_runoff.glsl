#version 300 es
// Turquoise runoff below a riveted copper flashing seam.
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
    vec2 q=rot(-.065)*p;
    float stain=cloud(q*3.2), grain=noise(q*360.);
    vec3 col=mix(vec3(.27,.112,.068),vec3(.72,.38,.21),stain)+.036*(grain-.5);
    float lip=.55, depth=lip-q.y;
    float cell=floor(q.x/.56+.5);
    float x=q.x-cell*.56-.066*(hash(vec2(cell,8.))-.5);
    float seed=hash(vec2(cell,4.));
    float center=.035*sin(3.7*depth+seed*10.)+.034*(cloud(q*7.)-.5);
    float warp=noise(q*vec2(26.,5.));
    float reach=.38+1.48*seed;
    float taper=1.-.78*smoothstep(.03,reach,max(0.,depth));
    float width=(.056+.095*seed+.035*warp)*taper;
    float stream=exp(-((x-center)/width)*((x-center)/width))*(.55+.45*noise(vec2(130.*(x-center),q.y*3.)));
    stream*=smoothstep(-.02,.06,depth)*(1.-smoothstep(reach-.13,reach+.17,depth+.12*warp));
    float bloom=.8*exp(-4.*abs(depth))*(.35+.65*cloud(q*13.));
    float fringe=exp(-abs(abs(x-center)-width*.86)/.016)*stream;
    col=mix(col,vec3(.20,.23,.15),smoothstep(.07,.38,stream+bloom)*.76);
    float oxide=smoothstep(.19,.53,stream+bloom+.18*(warp-.4));
    vec3 turquoise=mix(vec3(.08,.30,.23),vec3(.49,.78,.62),.67*warp+.33*grain);
    col=mix(col,turquoise+vec3(.19,.17,.105)*fringe,oxide);
    col*=1.-.48*exp(-65.*abs(depth));
    col+=vec3(.25,.15,.076)*exp(-160.*abs(depth+.027));
    vec2 rivet=vec2(x,q.y-lip-.065);
    float rr=length(rivet)/.046;
    col*=1.-.45*edge(length(rivet-vec2(.009,-.009))-.049);
    return mix(col,vec3(.52,.29,.16)*(.72+.49*clamp((rivet.y-rivet.x)/.045,-1.,1.)),edge(rr-1.));
}

void main() {
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y));
    fragColor=vec4(clamp(study(p),0.,1.),1.);
}
