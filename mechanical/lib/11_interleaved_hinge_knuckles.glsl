#version 300 es
// Interleaved hinge knuckles | brushed bronze and patinated steel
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

// Finite Y-axis barrel with flat end caps.
void barrel(float y0,float y1,float radius,float mat,float id){
    vec2 o=ro.xz-vec2(0.,.35),d=rd.xz;
    float a=dot(d,d),b=dot(d,o),disc=b*b-a*(dot(o,o)-radius*radius);
    if(disc>=0. && a>.00001){
        float t=(-b-sqrt(disc))/a,y=ro.y+t*rd.y;
        if(t>0. && t<nearest && y>=y0 && y<=y1){
            vec2 q=normalize(o+t*d); nearest=t;normalHit=vec3(q.x,0,q.y);
            material=mat;label=id;edge=min(y-y0,y1-y);
        }
    }
    if(abs(rd.y)>.00001)for(int i=0;i<2;i++){
        float y=i==0?y0:y1,t=(y-ro.y)/rd.y,dist=length(o+t*d);
        if(t>0. && t<nearest && dist<radius){
            nearest=t;normalHit=vec3(0,i==0?-1.:1.,0);material=mat;label=id;edge=radius-dist;
        }
    }
}
void scene(){
    box(vec3(-1.68,-1.52,.04),vec3(-.38,1.52,.19),1.,1.);
    box(vec3(.38,-1.52,.04),vec3(1.68,1.52,.19),2.,2.);
    for(int i=0;i<5;i++){
        float a=-1.52+float(i)*.61,b=a+.593;bool left=i%2==0;
        box(vec3(left?-.40:0.,a,.045),vec3(left?0.:.40,b,.19),left?1.:2.,0.);
        barrel(a,b,.30,left?1.:2.,0.);
    }
    barrel(-1.64,1.60,.116,3.,0.);
    barrel(-1.61,-1.56,.168,3.,0.);
    barrel(1.535,1.57,.181,3.,0.);
}


vec3 surface(vec3 p,vec3 n){
    vec3 base=material<1.5?vec3(.29,.47,.49):material<2.5?vec3(.61,.38,.15):vec3(.37,.47,.53);
    float brushing=noise2(vec2((p.x+p.z)*145.,p.y*3.));
    vec3 reflection=reflect(rd,n);
    float strip=exp(-4.*abs(reflection.x+.31*reflection.z));

    if(n.z>.99 && abs(p.x)>.5){
        // Flush slotted fasteners with turned rims in each leaf.
        vec2 q=vec2(abs(p.x)-1.13, p.y-clamp(round(p.y/1.02),-1.,1.)*1.02);
        float r=length(q);
        if(r<.145){
            float ring=smoothstep(.107,.119,r)*(1.-smoothstep(.133,.145,r));
            float slot=(1.-smoothstep(.010,.021,abs(dot(q,normalize(vec2(-.52,.85))))))*(1.-smoothstep(.077,.092,r));
            vec3 steel=vec3(.60,.58,.48)*(.91+.10*cos(r*205.));
            return mix(steel,vec3(.07,.065,.055),max(ring*.82,slot));
        }
    }
    if(abs(n.y)>.99 && abs(p.y)>1.5 && abs(p.x)<.31){
        float radius=length(p.xz-vec2(0.,.35));
        float cut=smoothstep(.117,.127,radius)*(1.-smoothstep(.138,.148,radius));
        base*=1.-.60*cut;
        base*=.95+.05*cos(radius*156.);
    }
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
    vec3 view=normalize(vec3(4.,-7.,6.)), right=normalize(cross(vec3(0,0,1),view));
    vec3 up=cross(view,right);
    rd=-view; ro=vec3(0.,0.,.35)+view*12.+2.48*(screen.x*right+screen.y*up);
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
