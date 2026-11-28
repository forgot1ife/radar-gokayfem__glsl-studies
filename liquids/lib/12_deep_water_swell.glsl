#version 300 es
// Long open-ocean swells under a low amber sun.
// Set uResolution to the framebuffer size. Optional uTime is elapsed seconds.
precision highp float;
uniform vec2 uResolution;
uniform float uTime;
out vec4 fragColor;
vec2 viewPlane() {
    return (2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
}

float waves(vec2 p,float t) {
    float mainPhase=.81*p.y+.30*p.x-.93*t+.24*sin(.32*p.x+.11*p.y);
    float mainWave=.49*sin(mainPhase)+.074*sin(2.*mainPhase-1.57);
    return mainWave+.17*sin(.56*p.y-.52*p.x-.78*t)+.064*sin(1.9*p.y+.70*p.x-1.6*t);
}
vec3 skyColor(vec3 d,vec3 sun) {
    float up=max(d.y,0.);
    vec3 sky=mix(vec3(.95,.71,.48),vec3(.28,.47,.66),smoothstep(0.,.66,up));
    float disk=length(d-sun);
    sky+=vec3(.75,.74,.54)*(1.-smoothstep(.030,.033,disk));
    return sky+vec3(.17,.10,.045)*exp(-5.*disk);
}
void main() {
    vec2 uv=viewPlane(); float t=uTime+7.63;
    vec3 ro=vec3(0.,1.58+.085*sin(.7*t),-.4);
    vec3 rd=normalize(vec3(uv.x,uv.y-.34,1.83));
    vec3 sun=normalize(vec3(-.40,.16,1.));
    vec3 col=skyColor(rd,sun);
    float travel=.1, prev=.0; bool hit=false;
    for(int i=0;i<120;i++) {
        vec3 pos=ro+rd*travel;
        float gap=pos.y-waves(pos.xz,t);
        if(gap<=.001) { hit=true; break; }
        if(travel>115. || (pos.y>.82 && rd.y>=0.)) break;
        prev=travel;
        travel+=max(.012,gap/max(.17,.77*length(rd.xz)-rd.y));
    }
    if(hit) {
        for(int j=0;j<5;j++) {
            float mid=.5*(prev+travel); vec3 q=ro+rd*mid;
            if(q.y>waves(q.xz,t)) prev=mid; else travel=mid;
        }
        vec2 p=(ro+rd*travel).xz, e=vec2(.012,0);
        vec2 slope=vec2(waves(p+e,t)-waves(p-e,t),waves(p+e.yx,t)-waves(p-e.yx,t))/.024;
        float detail=exp(-.034*travel);
        slope+=detail*(.057*vec2(.72,1.)*cos(dot(p,vec2(6.2,8.6))-2.5*t)+
                       .034*vec2(-1.,.65)*cos(dot(p,vec2(-11.,7.15))-3.2*t));
        vec3 n=normalize(vec3(-slope.x,1.,-slope.y));
        vec3 refl=reflect(rd,n);
        vec2 windDir=vec2(.60,.80);
        float windWave=sin(13.*dot(p,windDir)-3.7*t+1.3*sin(1.9*p.x));
        n=normalize(n+vec3(-windDir.x,0.,-windDir.y)*windWave*.042*detail);
        refl=reflect(rd,n);
        float fres=.033+.93*pow(1.-clamp(dot(n,-rd),0.,1.),4.);
        vec3 ocean=mix(vec3(.024,.15,.21),vec3(.064,.32,.37),
                       smoothstep(-.45,.58,waves(p,t)));
        col=mix(ocean,skyColor(refl,sun),fres);
        col+=vec3(.95,.67,.34)*pow(max(dot(refl,sun),0.),180.)*.85*exp(-.038*travel);
        col=mix(col,vec3(.75,.64,.52),1.-exp(-.012*travel));
        col=mix(col,skyColor(rd,sun),smoothstep(65.,115.,travel));
    }
    fragColor=vec4(col,1.);
}
