#version 300 es
// Dehiscent legume, two curling valves and exposed seeds. No optional uniforms.
precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
float cover(float d){return 1.-smoothstep(-fwidth(d)-.0001,fwidth(d)+.0001,d);}
void main(){
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
    vec2 q=vec2(dot(p,vec2(.84,.54)),dot(p,vec2(-.54,.84)));
    float t=clamp((q.x+.87)/1.74,0.,1.);
    float arch=sin(3.14159*t), mid=.10*arch-.06*t;
    float y=q.y-mid, side=sign(y);
    float gape=.14*pow(arch,1.6)*(.65+.60*t);
    float valve=.095*pow(arch,.72)*(1.+.12*cos(34.*t));
    float limit=max(-.87-q.x,q.x-.87);
    vec3 col=mix(vec3(.065,.092,.083),vec3(.18,.19,.13),exp(-dot(p,p)));
    float body=max(limit,abs(y)-gape-valve);
    float aperture=abs(y+.35*gape)-.57*gape*smoothstep(.17,.66,t);
    col=mix(col,vec3(.21,.135,.055),cover(max(body,-aperture)));
    float v=(abs(y)-gape)/max(.001,valve);
    vec3 hull=mix(vec3(.39,.27,.105),vec3(.83,.67,.32),.5+.42*cos(3.6*v+side*.7));
    hull*=.92+.045*cos(32.*v+3.*sin(5.*t))+.03*sin(340.*t+8.*v);
    col=mix(col,hull,cover(max(body,gape-abs(y))));
    col=mix(col,vec3(.94,.79,.50),cover(max(limit,abs(abs(y)-gape)-.008*arch)));
    for(int i=0;i<7;i++){
        float x=-.63+.208*float(i);
        float k=(x+.87)/1.74, s=sin(3.14159*k);
        vec2 e=(q-vec2(x,.10*s-.06*k+.023*sin(float(i)*2.)))/vec2(.096,.086)*inversesqrt(s+.1);
        e.x+=.22*e.y*sin(float(i)*2.4);
        float r=dot(e,e), z=sqrt(max(.001,1.-r));
        vec3 n=normalize(vec3(e,z)), l=normalize(vec3(-.4,.75,.6));
        vec3 seed=vec3(.31,.15,.060)+vec3(.44,.27,.10)*max(dot(n,l),0.);
        seed+=.27*pow(max(dot(n,normalize(l+vec3(0,0,1))),0.),24.);
        seed*=.94+.08*cos(float(i)*2.4)+.019*cos(14.*e.x+7.*e.y);
        seed*=1.-.60*exp(-60.*pow(e.y+.2,2.)-12.*e.x*e.x);
        col=mix(col,seed,cover(r-1.));
    }
    fragColor=vec4(col,1);
}
