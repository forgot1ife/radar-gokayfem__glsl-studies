#version 300 es
// Universal joint | orthogonal trunnions and articulated yokes
// WebGL2 fragment shader. Draw a fullscreen triangle with uResolution in framebuffer pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
const float PI=3.141592654, TAU=6.283185307;
const vec3 steel=vec3(.46,.57,.64), bronze=vec3(.78,.43,.16), iron=vec3(.18,.24,.29);
vec3 color;
float pixel;
mat2 rot(float a){ return mat2(cos(a),sin(a),-sin(a),cos(a)); }
float rod(vec2 p,vec2 a,vec2 b,float r){vec2 v=b-a;return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.))-r;}
float sq(float x){return x*x;}
void study(vec2 p);
void main(){
    pixel=3.48/max(1.,min(uResolution.x,uResolution.y));
    vec2 p=(gl_FragCoord.xy-.5*uResolution)*pixel;
    float grit=fract(sin(dot(mod(gl_FragCoord.xy,251.),vec2(12.72,58.23)))*4137.);
    color=mix(vec3(.036,.053,.069),vec3(.125,.163,.18),exp(-.42*dot(p,p)))+.007*(grit-.5);
    study(p);fragColor=vec4(color,1.);
}

float cylinder(vec3 p,vec3 a,vec3 b,float r){
    vec3 axis=normalize(b-a);
    float t=dot(p-a,axis);
    vec2 d=vec2(length(p-a-axis*t)-r,abs(t-.5*length(b-a))-.5*length(b-a));
    return length(max(d,0.))+min(max(d.x,d.y),0.);
}
vec2 nearer(vec2 a,vec2 b){return a.x<b.x?a:b;}
vec2 yoke(vec3 p,float id){
    // Local x points from the spider towards the driveshaft, local y spans its ears.
    vec2 body=vec2(cylinder(p,vec3(.66,0,0),vec3(1.65,0,0),.222)-.016,id);
    body.x=max(body.x,-(length(vec2(length(p.yz)-.242,p.x-1.52))-.017));
    body=nearer(body,vec2(cylinder(p,vec3(.59,0,0),vec3(.84,0,0),.43)-.023,id));
    vec3 e=vec3(p.x,abs(p.y)-.375,p.z);
    float pad=rod(e.xz,vec2(0),vec2(.67,0.),.186);
    vec2 w=vec2(pad,abs(e.y)-.064);
    body=nearer(body,vec2(length(max(w,0.))+min(max(w.x,w.y),0.)-.025,id));
    float cap=cylinder(vec3(p.x,abs(p.y),p.z),vec3(0,.435,0),vec3(0,.49,0),.153)-.008;
    float recess=cylinder(vec3(p.x,abs(p.y),p.z),vec3(0,.488,0),vec3(0,.52,0),.104);
    body=nearer(body,vec2(max(cap,-recess),3.));
    // Split retaining ring in the annular face of each bearing cup.
    vec2 ringSection=vec2(length(p.xz)-.125,abs(p.y)-.498);
    float clip=max(length(ringSection)-.008,min(p.x+.08,.019-abs(p.z)));
    return nearer(body,vec2(clip,1.));
}
vec2 model(vec3 p){
    vec2 m=yoke(vec3(-p.x,p.yz),1.);
    vec3 v=p;v.xy=rot(-.52)*v.xy;
    m=nearer(m,yoke(v.xzy,2.));
    float spider=min(cylinder(p,vec3(0,-.385,0),vec3(0,.385,0),.13),
                     cylinder(p,vec3(0,0,-.385),vec3(0,0,.385),.13));
    return nearer(m,vec2(min(spider,length(p)-.216),3.));
}
void study(vec2 p){
    vec3 eye=normalize(vec3(-.34,.81,1.)),right=normalize(cross(vec3(0,1,0),eye));
    vec3 up=cross(eye,right),origin=eye*4.+right*p.x+up*p.y;
    float t=0.;vec2 hit;
    for(int j=0;j<85;j++){hit=model(origin-t*eye);if(hit.x<.0008 || t>6.)break;t+=hit.x*.86;}
    if(t>6. || hit.x>.002)return;
    vec3 q=origin-t*eye;vec2 e=vec2(.001,0.);
    vec3 n=normalize(vec3(model(q+e.xyy).x-model(q-e.xyy).x,model(q+e.yxy).x-model(q-e.yxy).x,model(q+e.yyx).x-model(q-e.yyx).x));
    vec3 tint=hit.y<1.5?steel:(hit.y<2.5?bronze:iron);
    vec3 l=normalize(vec3(-.35,.85,.67)),h=normalize(l+eye);
    float ao=clamp(.64+.36*model(q+n*.16).x/.16,.50,1.);
    vec3 refl=reflect(-eye,n);
    float stripe=exp(-sq((refl.y-.4)*4.));
    color=tint*(.28+.55*max(dot(n,l),0.)+.55*stripe)*ao+.42*pow(max(dot(n,h),0.),38.);
}
