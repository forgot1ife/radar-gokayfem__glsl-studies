#version 300 es
// Lead came | amber and turquoise fanlights
// WebGL2: draw a fullscreen triangle and set uResolution to the viewport size in pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
const float PI = 3.14159265;
vec2 view() { return (gl_FragCoord.xy-.5*uResolution)/max(1.,min(uResolution.x,uResolution.y)); }
float hash(vec2 p) {
    vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
    vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float grain(vec2 p) { return noise2(p)*.55+noise2(p*2.11)*.29+noise2(p*4.37)*.16; }
float box(vec2 p, vec2 b, float r) {
    vec2 q=abs(p)-b+r;
    return length(max(q,0.))+min(max(q.x,q.y),0.)-r;
}
float cover(float d) { float w=max(.0002,fwidth(d)); return 1.-smoothstep(-.5*w,.5*w,d); }

void main(){
    vec2 p=view()*2.5;
    // Alternating fanlights meet a band of diamond-shaped panes.
    vec2 cell=floor((p+1.)/2.);
    vec2 q=mod(p+1.,2.)-1.;
    vec2 fan=vec2(q.x,q.y+.54);
    float r=length(fan), a=atan(fan.y,r<1e-7?1.:fan.x);
    float arc=abs(r-.88), inner=abs(r-.39);
    float spoke=r*abs(sin(a*6.))/6.;
    float lead=min(1.-max(abs(q.x),abs(q.y)),abs(fan.y));
    float pane; vec3 glass;
    if(fan.y>=0. && r<.88) {
        lead=min(lead,min(inner,spoke));
        pane=floor(a*6./PI)+cell.x;
        glass=r<.39 ? vec3(.98,.61,.16) : mix(vec3(.06,.53,.53),vec3(.13,.32,.56),mod(pane,2.));
    } else {
        float d1=fract((q.x+q.y)*1.55+.5),d2=fract((q.x-q.y)*1.55+.5);
        lead=min(lead,.456*min(min(d1,1.-d1),min(d2,1.-d2)));
        pane=floor((q.x+q.y)*1.55+.5)+floor((q.x-q.y)*1.55+.5);
        glass=mix(vec3(.69,.28,.14),vec3(.87,.69,.35),mod(pane,2.));
    }
    if(fan.y>0.) lead=min(lead,arc);
    lead+=.004*(grain(p*28.)-.5);
    float solder=exp(-dot(fan,fan)*530.)+exp(-dot(vec2(abs(fan.x)-.88,fan.y),vec2(abs(fan.x)-.88,fan.y))*540.);
    float ripple=grain(vec2(p.x*19.+2.*sin(p.y*9.),p.y*7.));
    glass*=.68+.42*ripple+.21*grain(p*2.);
    glass*=1.-.27*exp(-lead*24.);
    glass+=.11*smoothstep(.62,.79,ripple);
    vec3 metal=vec3(.078,.091,.102)+.22*exp(-pow(abs(lead-.008)/.004,2.))+.045*grain(p*75.);
    metal+=solder*vec3(.19,.175,.14);
    vec3 col=mix(metal,glass,smoothstep(.018-max(.0001,fwidth(lead)),.018+max(.0001,fwidth(lead)),lead));
    fragColor=vec4(col,1);
}
