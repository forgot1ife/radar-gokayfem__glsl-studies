#version 300 es
// Closed-end compression spring | ground seats and variable end pitch
// WebGL2 fragment shader. Draw a fullscreen triangle with uResolution in framebuffer pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
const float PI=3.141592654, TAU=6.283185307;
const vec3 steel=vec3(.46,.57,.64), bronze=vec3(.78,.43,.16), iron=vec3(.18,.24,.29);
vec3 color;
float pixel;
mat2 rot(float a){ return mat2(cos(a),sin(a),-sin(a),cos(a)); }
float coverage(float d){return 1.-smoothstep(-pixel*.65,pixel*.65,d);}
void paint(float d,vec3 c){color=mix(color,c,coverage(d));}
float sq(float x){return x*x;}
void study(vec2 p);
void main(){
    pixel=3.48/max(1.,min(uResolution.x,uResolution.y));
    vec2 p=(gl_FragCoord.xy-.5*uResolution)*pixel;
    float grit=fract(sin(dot(mod(gl_FragCoord.xy,251.),vec2(12.72,58.23)))*4137.);
    color=mix(vec3(.036,.053,.069),vec3(.125,.163,.18),exp(-.42*dot(p,p)))+.007*(grit-.5);
    study(p);fragColor=vec4(color,1.);
}

const float radius=.084, tilt=.26;
vec3 wire(float t){
    float a=TAU*t;
    float x=-1.39+.409*t-.243*clamp(t,0.,1.)-.243*max(t-7.,0.);
    float z=.615*cos(a);
    return vec3(x+tilt*z,.615*sin(a),z);
}
void study(vec2 p){
    p=rot(-.54)*p;
    float best=-3.,silhouette=1.;
    vec3 normal=vec3(0.);
    vec3 a=wire(0.);
    for(int i=1;i<=320;i++){
        vec3 b=wire(float(i)/40.);
        if(abs(p.x-.5*(a.x+b.x))<.13){
            // Front intersection of an orthographic ray with a finite wire capsule.
            vec3 ba=b-a;vec2 u=ba.xy,k=p-a.xy;
            float u2=dot(u,u),b2=dot(ba,ba),h=dot(k,u)/u2;
            float perp2=dot(k-h*u,k-h*u);
            float z=a.z+h*ba.z+sqrt(max(0.,(radius*radius-perp2)*b2/u2));
            float along=(dot(k,u)+(z-a.z)*ba.z)/b2;
            if(along<0. || along>1.){
                vec3 end=along<0.?a:b;
                z=end.z+sqrt(max(0.,radius*radius-dot(p-end.xy,p-end.xy)));
            }
            float dist=length(k-clamp(h,0.,1.)*u)-radius;
            // Grinding planes are perpendicular to the spring axis.
            float cut=(p.x+1.36)/tilt;
            bool ground=z>cut;
            z=min(z,cut);
            vec3 hit=vec3(p,z);
            vec3 n=hit-(a+ba*clamp(dot(hit-a,ba)/b2,0.,1.));
            if(ground)dist=max(dist,length(n)-radius);
            dist=max(dist,(p.x-tilt*z-1.365)/sqrt(1.+tilt*tilt));
            silhouette=min(silhouette,dist);
            if(dist<pixel*.65 && z>best){
                best=z;normal=ground?normalize(vec3(-1.,0.,tilt)):normalize(n+vec3(0.,0.,.00001));
            }
        }
        a=b;
    }
    float light=dot(normal,normalize(vec3(-.35,.76,.6)));
    float band=dot(normal,normalize(vec3(-.16,.55,.82)));
    vec3 material=steel*(.34+.58*max(light,0.)+.85*exp(-sq((band-.86)*7.)));
    material*=.84+.24*clamp(best/.65,-1.,1.);
    paint(silhouette,material);
}
