#version 300 es
// Glass curtain wall | anodized mullions and skyline reflections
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
    vec2 v=view(); vec2 p=vec2(v.x+.16*v.y,v.y-.13*v.x)*5.;
    p.x*=1.+.075*clamp(v.y,-2.,2.); p.y*=1.48;
    vec2 id=floor(p), q=fract(p);
    float h=hash(id);
    vec2 sky=v+vec2(.018*(h-.5)+.035*sin(q.y*3.14)*(q.x-.5),.030*(hash(id+3.)-.5));
    vec3 col=mix(vec3(.31,.48,.56),vec3(.125,.33,.49),smoothstep(-.45,.58,sky.y));
    float cloud=grain(vec2(sky.x*4.+3.*sky.y,sky.y*11.));
    col+=vec3(.48,.44,.365)*smoothstep(.36,.79,cloud);
    float sx=sky.x*8.+1.6*sky.y;
    float top=-.22+.34*hash(vec2(floor(sx),3.));
    vec3 building=mix(vec3(.14,.235,.30),vec3(.21,.34,.39),fract(sx));
    vec2 wuv=vec2(sx*6.,sky.y*65.);
    vec2 win=fract(wuv), fw=max(fwidth(wuv),vec2(.001));
    building+=.095*smoothstep(.25-fw.x,.25+fw.x,win.x)*smoothstep(.30-fw.y,.30+fw.y,win.y)*grain(sky*13.);
    col=mix(col,building,1.-smoothstep(top-.005,top+.005,sky.y));
    col*=.90+.19*h;
    col+=vec3(.04,.068,.075)*exp(-11.*q.y)*smoothstep(.05,.18,q.x);
    vec2 edge=min(q,1.-q);
    vec2 w=max(.5*fwidth(p),vec2(.0001));
    vec2 gasket=smoothstep(vec2(.038,.048)-w,vec2(.038,.048)+w,edge);
    col=mix(vec3(.053,.082,.092),col,min(gasket.x,gasket.y));
    vec2 bars=1.-smoothstep(vec2(.022,.029)-w,vec2(.022,.029)+w,edge);
    vec2 signedEdge=fract(p+.5)-.5;
    vec2 shine=1.-smoothstep(vec2(.004)-w,vec2(.008)+w,abs(signedEdge+vec2(.012,.016)));
    col=mix(col,mix(vec3(.11,.145,.163),vec3(.65,.70,.68),shine.y),bars.y);
    col=mix(col,mix(vec3(.18,.23,.25),vec3(.75,.79,.78),shine.x),bars.x);
    fragColor=vec4(col,1.);
}
