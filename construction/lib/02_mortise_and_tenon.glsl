#version 300 es
// Mortise and tenon | withdrawn rail with square shoulders
// WebGL2 fullscreen fragment shader. Set uResolution to the framebuffer size in pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;

vec3 ro, rd, normalHit;
float nearest, material, edge, label;
const vec3 lamp = vec3(0.60,-0.39,0.70);

// Clip a viewing ray against the supporting planes of a convex solid.
void clipPlane(vec3 o, vec3 d, vec3 n, float h, inout float enter,
               inout float leave, inout vec3 facing) {
    float delta=h-dot(n,o), slope=dot(n,d);
    if(abs(slope)<0.00001){ if(delta<0.) leave=-1.; return; }
    float t=delta/slope;
    if(slope<0.){ if(t>enter){enter=t; facing=n;} }
    else leave=min(leave,t);
}
// Four counterclockwise section vertices. mode 1 extrudes an XZ section along Y.
void prism(vec2 a,vec2 b,vec2 c,vec2 e,float low,float high,int mode,float mat,float id){
    vec3 o=ro,d=rd;
    if(mode==1){o=vec3(ro.x,ro.z,-ro.y); d=vec3(rd.x,rd.z,-rd.y);}
    vec2 pts[4]=vec2[4](a,b,c,e);
    float t=-1e5,v=1e5; vec3 n=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 s=pts[(i+1)%4]-pts[i];
        vec3 m=vec3(normalize(vec2(s.y,-s.x)),0.);
        clipPlane(o,d,m,dot(m.xy,pts[i]),t,v,n);
    }
    clipPlane(o,d,vec3(0,0,-1),-low,t,v,n);
    clipPlane(o,d,vec3(0,0,1),high,t,v,n);
    if(t<0.||t>v||t>=nearest)return;
    vec3 p=o+t*d;
    float rim=1e4;
    for(int i=0;i<4;i++){
        vec2 s=pts[(i+1)%4]-pts[i];
        vec2 inward=normalize(vec2(-s.y,s.x));
        if(dot(inward,n.xy)>-0.99)rim=min(rim,dot(inward,p.xy-pts[i]));
    }
    if(abs(n.z)<0.5)rim=min(rim,min(p.z-low,high-p.z));
    nearest=t;normalHit=mode==1?vec3(n.x,-n.z,n.y):n;
    edge=rim; material=mat;label=id;
}
void box(vec3 a,vec3 b,float mat,float id){
    prism(a.xy,vec2(b.x,a.y),b.xy,vec2(a.x,b.y),a.z,b.z,0,mat,id);
}
float hash(vec2 p){return fract(sin(dot(mod(p,191.),vec2(41.71,73.51)))*4375.31);}
float noise2(vec2 p){
    vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}

void scene(){
    // Stile in four continuous-grain sections around a blind mortise.
    box(vec3(-1.65,-1.65,0),vec3(-1.25,1.65,1.05),2.,0.);
    box(vec3(-1.25,-1.65,0),vec3(-.55,-.35,1.05),2.,0.);
    box(vec3(-1.25,.35,0),vec3(-.55,1.65,1.05),2.,0.);
    box(vec3(-1.25,-.35,0),vec3(-.55,.35,.30),2.,0.);
    box(vec3(-1.25,-.35,.75),vec3(-.55,.35,1.05),2.,0.);
    box(vec3(.90,-.91,.06),vec3(2.27,.21,.99),1.,1.);
    box(vec3(.14,-.684,.313),vec3(.90,-.016,.736),1.,1.);
}



vec3 surface(vec3 p,vec3 n){
    bool longY=material>1.5;
    vec3 g=longY?p.yxz:p.xyz;
    float end=abs(longY?n.y:n.x);
    vec2 crossGrain=(g.yz-vec2(.44+label*.18,-.27))*vec2(.88,1.28);
    crossGrain.x+=.09*sin(1.4*g.x+.4*label);
    float radius=length(crossGrain);
    float warp=noise2(vec2(g.x*.49,g.y*.95))*1.5;
    float phase=radius*49.+warp+.45*sin(radius*17.)+.22*sin(crossGrain.x*18.);
    float footprint=76./max(1.,min(uResolution.x,uResolution.y));
    float growth=.5+.5*cos(phase);
    float latewood=smoothstep(.58,.96,growth)*clamp(1.-footprint,0.,1.);
    float fleck=noise2(vec2(g.x*6.+g.z*2.,radius*91.));
    float rayAngle=atan(crossGrain.y,crossGrain.x+.00001);
    float rays=smoothstep(.88,.99,.5+.5*sin(rayAngle*63.+radius*1.8));
    vec3 blond=vec3(.75,.515,.277),walnut=vec3(.44,.236,.131);
    vec3 base=material<1.5?walnut:blond;
    float figure=.92-.103*latewood+.105*(fleck-.5)+.055*sin(phase*.28);
    figure*=mix(1.,.84+.065*rays-.09*latewood,end);
    float depth=clamp((-.55-p.x)/.70,0.,1.);
    bool pocket=p.x<-.5501 && abs(p.y)<.352 && p.z>.297 && p.z<.753;
    if(pocket)figure*=mix(.47,.24,depth);
    if(abs(p.x+.55)<.0005 && n.x>.9){
        vec2 rim=abs(vec2(p.y,p.z-.525))-vec2(.35,.225);
        float d=length(max(rim,0.));
        figure+=.22*(1.-smoothstep(.005,.022,d));
    }
    return base*figure;
}
float visibility(vec3 p){
    float visible=0.;
    const vec2 corners[4]=vec2[4](vec2(-.12,-.05),vec2(.045,-.14),vec2(.13,.08),vec2(-.055,.15));
    float angle=6.2831853*hash(gl_FragCoord.xy);
    mat2 rotation=mat2(cos(angle),sin(angle),-sin(angle),cos(angle));
    for(int i=0;i<4;i++){
        ro=p;
        rd=normalize(lamp+vec3(rotation*corners[i],0.));
        nearest=1e5;
        scene();
        visible+=nearest>1e4?.25:0.;
    }
    return visible;
}
void main(){
    vec2 screen=(2.*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y));
    vec3 view=normalize(vec3(6.2,-6.8,4.3)), right=normalize(cross(vec3(0,0,1),view));
    vec3 up=cross(view,right);
    rd=-view; ro=vec3(-.11,-.14,.41)+view*12.+2.55*(screen.x*right+screen.y*up);
    nearest=1e5; scene();
    vec3 color;
    if(nearest<1e4){
        vec3 p=ro+rd*nearest,n=normalHit;
        vec3 base=surface(p,n);
        float bevel=1.-smoothstep(0.,.021,edge);
        color=base*(.54+.53*max(dot(n,lamp),0.))+.019*bevel;
        color*=mix(.67,1.,visibility(p+.003*n));
    }else{
        vec3 p=ro+rd*((-.06-ro.z)/rd.z);
        color=vec3(.124,.154,.159)*(.89+.11*noise2(p.xy*.45)+.20*exp(-.24*dot(p.xy,p.xy)));
        color*=mix(.68,1.,visibility(p));
    }
    fragColor=vec4(pow(max(color,0.),vec3(.82)),1.);
}
