#version 300 es
// Clay roof tiles | weathered barrel and pan courses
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
    vec2 p=view()*5.5; p.x+=.09*p.y; p.y-=.08*p.x;
    float rib=floor(p.x+.5), x=fract(p.x+.5)-.5;
    float rowY=p.y+.08*hash(vec2(rib,2.))-.14*sqrt(max(0.,1.-pow(abs(x)/.31,2.)));
    float row=floor(rowY/.92), y=fract(rowY/.92);
    float width=mix(.32,.245,y), t=x/width;
    float z=sqrt(max(0.,1.-t*t));
    float h=hash(vec2(rib,row));
    vec3 clay=mix(vec3(.59,.227,.115),vec3(.83,.405,.218),h);
    float dirt=grain(p*13.+h);
    vec3 pan=clay*(.62+.20*cos((abs(x)-.5)*7.));
    vec3 cap=clay*(.61+.40*z-.29*clamp(t,-1.,1.));
    cap+=vec3(.09,.055,.025)*pow(max(0.,.9*z-.43*t),9.);
    pan*=1.-.53*exp(-max(abs(x)-width,0.)*17.);
    vec3 col=mix(pan,cap,cover(abs(x)-width));
    col*=.83+.25*dirt+.10*grain(vec2(p.x*26.,p.y*3.));
    float lip=clamp((.07-y)*17.,0.,1.);
    col=mix(col,col*vec3(.53,.43,.38),lip);
    col+=vec3(.052,.036,.022)*exp(-abs(y-.079)*85.);
    col+=.08*exp(-abs(y-.061)*100.);
    col*=1.-.43*smoothstep(.86,1.,y);
    col+=.065*smoothstep(.70,.82,dirt)*vec3(1.,.84,.62);
    fragColor=vec4(col,1.);
}
