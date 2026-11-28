#version 300 es
// Flemish bond | alternating headers and stretchers over raked lime joints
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

void scene(){
    box(vec3(-2.12,-1.46,-.03),vec3(2.12,1.46,.143),3.,0.);
    vec2 probe=ro.xy+rd.xy*((.22-ro.z)/rd.z);
    int nearRow=int(floor((probe.y+1.46)/.416));
    for(int r=max(0,nearRow-1);r<=min(6,nearRow+1);r++){
        float y=-1.46+float(r)*.416;
        // The header center shifts onto the stretcher center every other course.
        float shift=float(r%2)*.65;
        int repeatId=int(floor((probe.x+2.12-shift)/1.30));
        for(int j=repeatId-1;j<=repeatId+1;j++){
            float x=-2.12+float(j)*1.30+shift;
            for(int k=0;k<2;k++){
                float a=max(-2.12,x+(k==0?0.:.86))+.018;
                float b=min(2.12,x+(k==0?.86:1.30))-.018;
                float id=hash(vec2(j*2+k,r));
                if(b>a)box(vec3(a,y+.018,.115),vec3(b,y+.398,.205+.033*id),1.,id);
            }
        }
    }
}


vec3 surface(vec3 p,vec3 n){
    float grit=noise2(p.xy*190.),mottle=noise2(p.xy*14.+label*18.);
    if(material>2.)return vec3(.65,.57,.45)*(.86+.20*grit);
    vec3 clay=mix(vec3(.36,.108,.057),vec3(.70,.265,.118),label);
    float firing=noise2(p.xy*4.+label*7.);
    float gritScale=clamp(min(uResolution.x,uResolution.y)/540.,.12,1.);
    grit=mix(.50,grit,gritScale);
    float pits=smoothstep(.76,.88,grit)*.085;
    float chips=1.-smoothstep(.002,.027,edge+.017*(mottle-.5));
    return clay*(.76+.20*firing+.19*mottle+.10*grit-pits)+chips*vec3(.047,.026,.012);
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
    vec3 view=normalize(vec3(.52,-2.50,8.)), right=normalize(cross(vec3(0,0,1),view));
    vec3 up=cross(view,right);
    rd=-view; ro=vec3(0.,0.,.12)+view*12.+2.56*(screen.x*right+screen.y*up);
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
