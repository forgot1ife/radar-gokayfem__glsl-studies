#version 300 es
// Zipper | partly open brass fastener in petrol canvas.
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
float box(vec2 p,vec2 size,float r) {
    vec2 q=abs(p)-size+r;
    return length(max(q,0.))+min(max(q.x,q.y),0.)-r;
}

vec3 brass(vec2 q,float d) {
    float bevel=exp(-abs(d)*98.);
    return mix(vec3(.59,.34,.145)*(.93+.16*cos(q.y*18.+q.x*4.)),vec3(.98,.80,.46),bevel)
      +vec3(.18,.14,.08)*exp(-square(10.*(q.x+.075)));
}
void main(){
    vec2 p=turn(.22)*field();
    float spread=.052+.48*pow(max(p.y-.07,0.),1.35);
    float side=abs(p.x)-spread;
    vec3 c=mix(vec3(.035,.045,.047),vec3(.12,.285,.29)*linen(p)*(.94+.06*wave((side+.17*p.y)*480.)),smoothstep(-.028,-.01,side));
    c*=.83+.17*smoothstep(.18,.21,side);
    float thread=box(vec2(side-.161,mod(p.y,.077)-.0385),vec2(.005,.024),.004);
    c=mix(c,vec3(.56,.61,.50),cover(thread));
    for(int i=0;i<2;i++){
        float s=float(i)*2.-1.;
        vec2 q=vec2(s*p.x-spread,mod(p.y+.046*float(i),.092)-.046);
        float tooth=min(box(q-vec2(.018,0.),vec2(.063,.022),.009),
                       box(q+vec2(.039,.009),vec2(.022,.029),.012));
        float slit=box(q-vec2(.037,0.),vec2(.010,.0028),.0025);
        c*=1.-.40*exp(-max(tooth,0.)*62.);
        c=mix(c,(1.-.30*cover(slit))*brass(q,tooth)*(.8+.19*smoothstep(-.022,.02,q.y)),cover(tooth));
    }
    vec2 q=p-vec2(0.,.055);
    float body=box(vec2(q.x/(1.+.95*clamp(q.y,-.16,.16)),q.y),vec2(.135,.188),.065);
    c*=1.-.43*exp(-max(body,0.)*55.);
    c=mix(c,brass(q,body),cover(body));
    vec2 tab=turn(-.26)*(q-vec2(-.041,-.181));
    float hole=box(tab+vec2(0.,.085),vec2(.034,.068),.022);
    float pull=max(box(tab,vec2(.066,.197),.045),-hole);
    c*=1.-.3*exp(-max(pull,0.)*75.);
    c=mix(c,brass(tab,pull)*1.06,cover(pull));
    float lip=abs(box(tab,vec2(.057,.184),.039))-.0019;
    c=mix(c,vec3(.96,.78,.48),cover(lip)*cover(pull));
    float hinge=box(q-vec2(0.,.03),vec2(.042,.064),.03);
    c=mix(c,brass(q,hinge)*.91,cover(hinge));
    fragColor=vec4(c,1.);
}
