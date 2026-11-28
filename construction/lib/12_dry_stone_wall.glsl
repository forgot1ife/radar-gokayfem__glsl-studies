#version 300 es
// Dry-stone wall | fitted, cleft limestone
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
const vec2 JITTER=vec2(.8,.75);

// Distances to the nearest seed and its surrounding bisectors give each stone a fitted outline.
vec3 masonry(vec2 p){
    vec2 base=floor(p), winner=vec2(0), nearVec=vec2(0); float best=99.;
    for(int j=-2;j<=2;j++) for(int i=-2;i<=2;i++){
        vec2 id=base+vec2(i,j);
        vec2 seed=id+vec2(.5+.43*(mod(id.y,2.)-.5),.5)
                    +vec2(hash(id)-.5,hash(id+9.)-.5)*JITTER;
        vec2 v=seed-p; float d=dot(v,v);
        if(d<best){ best=d; winner=id; nearVec=v; }
    }
    float edge=9.;
    for(int j=-2;j<=2;j++) for(int i=-2;i<=2;i++){
        if(i==0 && j==0) continue;
        vec2 id=winner+vec2(i,j);
        vec2 v=id+vec2(.5+.43*(mod(id.y,2.)-.5),.5)
               +vec2(hash(id)-.5,hash(id+9.)-.5)*JITTER-p;
        edge=min(edge,dot((v+nearVec)*.5,normalize(v-nearVec)));
    }
    return vec3(edge,hash(winner),sqrt(best));
}

void main(){
    vec2 p=view()*5.; vec2 uv=p*vec2(1.,2.45);
    uv.x+=.16*sin(1.9*p.y); uv.y+=.12*sin(2.1*p.x+.3*p.y);
    float chips=grain(p*15.);
    vec3 s=masonry(uv+.14*vec2(chips,grain(p*10.+33.)));
    float e=s.x-.03;
    vec3 face=mix(vec3(.34,.32,.255),vec3(.63,.59,.465),s.y);
    float layers=grain(vec2(p.x*5.+p.y*4.,p.y*43.)+s.y*10.);
    face*=.78+.30*layers+.12*chips;
    float bevel=smoothstep(0.,.13+.035*chips,e);
    float light=clamp((dFdy(e)-dFdx(e))*min(uResolution.x,uResolution.y)*.08,-.65,.65);
    face*=.94+(1.-bevel)*light;
    float fissure=abs(fract(p.y*3.2+s.y*8.+.31*noise2(p*2.3))-.5);
    face*=1.-.24*(1.-smoothstep(.0,.023,fissure))*smoothstep(.38,.7,chips);
    face+=.08*smoothstep(.61,.8,layers);
    vec3 gap=vec3(.055,.053,.044)+.078*chips;
    fragColor=vec4(mix(gap,face,smoothstep(-.022,.026,e)),1.);
}
