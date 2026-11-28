#version 300 es
// Overlapping slate shingles | split Welsh blue slate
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

void main() {
    vec2 p=view()*5.5; p.y+=.045*p.x;
    vec3 col=vec3(.075,.084,.10);
    for(int k=-1;k<=1;k++){
        float row=floor(p.y/.67)+float(k);
        float x=p.x+.5*mod(row,2.); vec2 id=vec2(floor(x),row);
        float h=hash(id);
        vec2 q=vec2(fract(x)-.5,p.y-row*.67);
        q.y+=.065*(h-.5)+q.x*.04*(hash(id+1.)-.5);
        float bite=.047*max(0.,1.-abs(q.x-.64*(h-.5))*23.);
        q.y-=bite;
        float fracture=grain(vec2(q.x*27.+row,h*53.));
        float edge=box(q-vec2(0,.46),vec2(.496,.46),.035)+.065*(fracture-.48);
        float ridge=grain(vec2(q.x*2.+q.y*7.,q.y*37.)+id*7.);
        vec3 face=mix(vec3(.16,.21,.245),vec3(.405,.456,.48),h);
        face+=.095*(ridge-.45)+.032*(grain(p*94.)-.5);
        face+=.08*smoothstep(.69,.81,ridge);
        face=mix(face,face*.57+vec3(.025),1.-smoothstep(-.039,-.014,edge));
        face+=.027*exp(-abs(q.y-.075-.038*fracture)*125.);
        face+=.115*exp(-abs(edge+.038)*158.);
        float shadowEdge=box(q-vec2(.014,.418),vec2(.499,.46),.032);
        col*=1.-.56*exp(-max(shadowEdge,0.)*24.);
        col=mix(col,face,cover(edge));
    }
    fragColor=vec4(col,1);
}
