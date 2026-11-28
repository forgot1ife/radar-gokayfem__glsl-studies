#version 300 es
// Exposed plywood plies | stair-stepped birch samples
// WebGL2 fullscreen fragment shader. Set uResolution to the framebuffer size in pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;

vec3 ro, rd, normalHit;
float nearest, material, edge, label;
const vec3 lamp = vec3(-0.48,-0.56,0.675);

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

void sheet(vec2 origin,vec2 size,float z,float id){
    vec2 b=origin+size;
    // A 45-degree corner cut reveals a third orientation of the veneer.
    float cut=.42;
    prism(origin,vec2(b.x-cut,origin.y),vec2(b.x-cut,b.y),vec2(origin.x,b.y),z,z+.42,0,1.,id);
    prism(vec2(b.x-cut,origin.y),vec2(b.x,origin.y+cut),b,vec2(b.x-cut,b.y),z,z+.42,0,1.,id);
}
void scene(){
    sheet(vec2(-1.82,-1.34),vec2(3.57,2.48),0.,0.);
    sheet(vec2(-1.58,-.96),vec2(3.16,2.18),.428,1.);
    sheet(vec2(-1.35,-.55),vec2(2.79,1.84),.856,2.);
}


vec3 surface(vec3 p,vec3 n){
    float h=p.z-.428*label;
    if(abs(n.z)>.8){
        float figure=p.y*19.+1.8*sin(1.7*p.x+label)+2.*noise2(p.xy*1.1);
        return vec3(.84,.61,.34)*(.90+.031*sin(figure)+.025*cos(figure*2.8)+.085*noise2(p.xy*vec2(2,64)));
    }
    float layers=h/.060+.04*sin(p.x*4.)+.025*sin(p.y*6.);
    float veneer=floor(layers);
    vec3 pale=vec3(.83,.62,.36), amber=vec3(.61,.39,.20);
    vec3 base=mix(pale,amber,mod(veneer,2.));
    float glue=smoothstep(0.,.14,fract(layers));
    float endPores=noise2(vec2((p.x+p.y)*64.,floor(layers)*3.));
    base*=1.-.10*step(.5,mod(veneer,2.))*smoothstep(.69,.82,endPores);
    return base*(.62+.38*glue)*(.91+.13*noise2(vec2((p.x+p.y)*(mod(veneer,2.)<.5?6.:76.),p.z*97.)));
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
    vec3 view=normalize(vec3(4.,-7.,6.)), right=normalize(cross(vec3(0,0,1),view));
    vec3 up=cross(view,right);
    rd=-view; ro=vec3(0.,0.,.35)+view*12.+2.5*(screen.x*right+screen.y*up);
    nearest=1e5; scene();
    vec3 color;
    if(nearest<1e4){
        vec3 p=ro+rd*nearest,n=normalHit;
        vec3 base=surface(p,n);
        float bevel=1.-smoothstep(0.,.021,edge);
        color=base*(.54+.53*max(dot(n,lamp),0.))+.018*bevel;
        color*=mix(.67,1.,visibility(p+.003*n));
    }else{
        vec3 p=ro+rd*((-.06-ro.z)/rd.z);
        color=vec3(.124,.154,.159)*(.89+.11*noise2(p.xy*.45)+.20*exp(-.24*dot(p.xy,p.xy)));
        color*=mix(.68,1.,visibility(p));
    }
    fragColor=vec4(pow(max(color,0.),vec3(.82)),1.);
}
