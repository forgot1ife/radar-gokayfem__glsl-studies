#version 300 es
// Cam and follower | roller tappet on a pear-shaped cam
// WebGL2 fragment shader. Draw a fullscreen triangle with uResolution in framebuffer pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
const float PI=3.141592654, TAU=6.283185307;
const vec3 steel=vec3(.46,.57,.64), bronze=vec3(.78,.43,.16), iron=vec3(.18,.24,.29);
vec3 color;
float pixel;
float box(vec2 p,vec2 b){vec2 q=abs(p)-b;return length(max(q,0.))+min(max(q.x,q.y),0.);}
float rod(vec2 p,vec2 a,vec2 b,float r){vec2 v=b-a;return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.))-r;}
float coverage(float d){return 1.-smoothstep(-pixel*.65,pixel*.65,d);}
void paint(float d,vec3 c){color=mix(color,c,coverage(d));}
float sq(float x){return x*x;}
vec3 chrome(float n,vec3 tint){
    return tint*(.42+.32*(1.-n)+.78*exp(-sq((n+.42)*4.))+.37*exp(-sq((n-.73)*8.)));
}
void metal(float d,vec2 p,vec3 tint,float bevel){
    vec2 g=vec2(dFdx(d),dFdy(d))/pixel;
    float edge=exp(-max(-d,0.)/bevel);
    float phase=p.y*380.+sin(p.x*7.);
    float brush=.014*sin(phase)*(1.-smoothstep(1.,3.14,fwidth(phase)));
    float face=.83+.14*cos(2.3*p.y+1.4*p.x)+brush;
    paint(d,tint*(face+.72*edge*dot(g,vec2(-.55,.83))));
}
void ring(vec2 p,float r,float w,vec3 tint){
    metal(abs(length(p)-r)-w,p,tint,.012);
}
void bolt(vec2 p,float r){
    float l=length(p);metal(l-r,p,steel,.012);
    float a=atan(p.y,p.x+.000001);
    paint(l*cos(mod(a,PI/3.)-PI/6.)-.46*r,vec3(.045,.065,.079));
}
void study(vec2 p);
void main(){
    pixel=3.48/max(1.,min(uResolution.x,uResolution.y));
    vec2 p=(gl_FragCoord.xy-.5*uResolution)*pixel;
    float grit=fract(sin(dot(mod(gl_FragCoord.xy,251.),vec2(12.72,58.23)))*4137.);
    color=mix(vec3(.036,.053,.069),vec3(.125,.163,.18),exp(-.42*dot(p,p)))+.007*(grit-.5);
    study(p);fragColor=vec4(color,1.);
}

// Signed distance to the convex hull of two circles with different radii.
float camHull(vec2 p,vec2 a,vec2 b,float ra,float rb){
    vec2 u=normalize(b-a),v=p-a;
    float along=dot(v,u),side=abs(dot(v,vec2(-u.y,u.x)));
    float k=(ra-rb)/length(b-a),s=sqrt(1.-k*k);
    float t=s*along-k*side;
    if(t<0.)return length(p-a)-ra;
    if(t>s*length(b-a))return length(p-b)-rb;
    return side*s+along*k-ra;
}
void study(vec2 p){
    vec2 hub=vec2(-.32,-.51),nose=vec2(.31,.13);
    float cam=camHull(p,hub,nose,.685,.286);
    float web=cam;
    for(int j=0;j<3;j++){
        float a=2.+TAU*float(j)/3.;
        web=max(web,.105-length(p-hub-.436*vec2(cos(a),sin(a))));
    }
    metal(web,p,bronze,.027);
    float track=max(web,abs(cam+.030)-.029);
    metal(track,p,bronze*(1.13+.16*cos(5.*p.y)),.009);
    metal(abs(cam+.052)-.011,p,bronze*.63,.008);
    metal(length(p-hub)-.241,p,iron,.024);
    bolt(p-hub,.157);
    vec2 c=nose+vec2(0.,.286+.181);
    vec2 q=p-c;
    metal(box(q-vec2(0.,.407),vec2(.077,.423))-.012,p,chrome(q.x/.077,steel),.009);
    // Guide bushing, flanges and the clevis at the roller axle.
    metal(box(q-vec2(0.,.535),vec2(.209,.157))-.023,p,iron,.023);
    for(int i=0;i<2;i++){
        metal(box(q-vec2(0.,.395+.279*float(i)),vec2(.234,.035))-.014,p,steel,.013);
    }
    metal(length(q)-.181,q,chrome(q.y/.181,steel),.013);
    ring(q,.146,.009,iron);ring(q,.164,.008,steel);
    metal(rod(q,vec2(0.),vec2(0.,.196),.077),q,steel,.014);
    bolt(q,.062);
}
