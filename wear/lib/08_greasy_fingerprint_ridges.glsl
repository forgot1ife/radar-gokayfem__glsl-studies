#version 300 es
// Oily whorl and partial fingertip impressions on smoked glass.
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

vec3 impression(vec3 col,vec2 q,float strength){
    float env=length(q*vec2(1.03,.79));
    vec2 v=q-vec2(.02,.115);
    v.x+=.19*sin(2.8*v.y+.24)+.09*v.y;
    v.y*=.83;
    float r=length(v);
    float a=atan(v.y,v.x+.00001);
    float pores=noise(q*143.);
    float phase=103.*r+2.*a+.85*sin(4.*a)*smoothstep(.07,.32,r)+.59*noise(q*15.);
    float footprint=103.*fwidth(r);
    float ridge=mix(smoothstep(-.34,.64,cos(phase)),.48,smoothstep(1.5,3.14,footprint));
    // Small discontinuities in oil transfer follow individual ridge crests.
    float poresAlong=.5+.5*cos(84.*a+12.*r);
    ridge*=1.-.39*poresAlong*smoothstep(.52,.80,pores);
    float mask=(1.-smoothstep(.69,.99,env+.13*(cloud(q*7.)-.5)))*smoothstep(.018,.08,r);
    float transfer=smoothstep(.17,.73,cloud(q*9.)+.18*pores);
    float oil=mask*ridge*transfer*(1.-.78*smoothstep(.76,.92,pores))*strength;
    vec3 sheen=mix(vec3(.34,.41,.46),vec3(.74,.61,.45),smoothstep(-.6,.7,q.x+.4*q.y));
    float grazing=exp(-3.2*abs(q.y+.41*q.x-.14));
    sheen+=vec3(.14,.15,.13)*grazing;
    return mix(col,sheen,oil*.89);
}
vec3 study(vec2 p) {
    vec2 q=rot(-.32)*(p-vec2(-.13,.02));
    float reflection=exp(-2.7*abs(p.x-.55*p.y+.29));
    vec3 col=vec3(.045,.065,.092)+reflection*vec3(.12,.14,.17)+.018*noise(p*360.);
    col=impression(col,rot(.48)*(p-vec2(1.05,.85))*2.,.45);
    return impression(col,q*1.4,1.);
}

void main() {
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y));
    fragColor=vec4(clamp(study(p),0.,1.),1.);
}
