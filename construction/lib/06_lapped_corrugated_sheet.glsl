#version 300 es
// Lapped corrugated sheet | galvanized waves and raised side lap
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

float wave(float x){return .23+.17*cos(8.4*x);}
void panel(float start,float end,float front,float back,float lift,float mat){
    // Only test corrugations reachable by this ray in the sheet height range.
    float x0=ro.x+rd.x*((.01+lift-ro.z)/rd.z);
    float x1=ro.x+rd.x*((.42+lift-ro.z)/rd.z);
    const int count=56;
    float dx=(end-start)/float(count);
    int first=clamp(int(floor((min(x0,x1)-start)/dx)),0,count-1);
    int last=clamp(int(floor((max(x0,x1)-start)/dx)),0,count-1);
    for(int i=first;i<=last;i++){
        float a=start+float(i)*dx,b=a+dx,za=wave(a)+lift,zb=wave(b)+lift;
        float previous=nearest;
        prism(vec2(a,za-.036),vec2(b,zb-.036),vec2(b,zb),vec2(a,za),-back,-front,1,mat,0.);
        if(nearest<previous && normalHit.z>.42){
            vec3 p=ro+rd*nearest;
            normalHit=normalize(vec3(.17*8.4*sin(8.4*p.x),0.,1.));
            edge=min(abs(p.y-front),abs(p.y-back));
        }
    }
}
void fixing(float y){
    // A six-sided head and a wider sealing washer sit over the crest of the lap.
    float top=.482;
    vec2 c=vec2(0.,y);
    for(int j=0;j<2;j++){
        float r=j==0?.089:.061;
        float z0=j==0?top-.026:top+.005,z1=j==0?top+.005:top+.054;
        vec2 a=vec2(r,0.),b=vec2(.5*r,.866*r),d=vec2(-.5*r,.866*r);
        prism(c-a,c-d,c-b,c+a,z0,z1,0,3.,0.);
        prism(c+a,c+b,c+d,c-a,z0,z1,0,3.,0.);
    }
}
void scene(){
    panel(-1.88,.36,-1.10,1.42,0.,3.);
    panel(-.39,1.86,-1.40,1.12,.065,1.);
    fixing(-.79);fixing(.72);
}


vec3 surface(vec3 p,vec3 n){
    vec3 base=material<1.5?vec3(.29,.47,.49):material<2.5?vec3(.61,.38,.15):vec3(.37,.47,.53);
    if(material<1.5)base=vec3(.37,.51,.53);
    float spangle=noise2(p.xy*33.)+.5*noise2(p.xy*87.);
    base*=.91+.11*spangle;
    float brushing=noise2(vec2((p.x+p.z)*145.,p.y*3.));
    vec3 reflection=reflect(rd,n);
    float strip=exp(-4.*abs(reflection.x+.31*reflection.z));
    return base*(.72+.15*brushing+.70*strip)+vec3(.36,.355,.32)*pow(strip,6.)+vec3(.12,.14,.15)*exp(-11.*abs(reflection.y-.72));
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
    vec3 view=normalize(vec3(3.,-8.,5.4)), right=normalize(cross(vec3(0,0,1),view));
    vec3 up=cross(view,right);
    rd=-view; ro=vec3(0.,0.,.35)+view*12.+2.5*(screen.x*right+screen.y*up);
    nearest=1e5; scene();
    vec3 color;
    if(nearest<1e4){
        vec3 p=ro+rd*nearest,n=normalHit;
        vec3 base=surface(p,n);
        float bevel=1.-smoothstep(0.,.021,edge);
        color=base*(.54+.53*max(dot(n,lamp),0.))+.085*bevel;
        color*=mix(.67,1.,visibility(p+.003*n));
    }else{
        vec3 p=ro+rd*((-.06-ro.z)/rd.z);
        color=vec3(.124,.154,.159)*(.89+.11*noise2(p.xy*.45)+.20*exp(-.24*dot(p.xy,p.xy)));
        color*=mix(.68,1.,visibility(p));
    }
    fragColor=vec4(pow(max(color,0.),vec3(.82)),1.);
}
