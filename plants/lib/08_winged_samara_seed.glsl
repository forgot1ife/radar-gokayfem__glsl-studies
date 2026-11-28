#version 300 es
// A paired maple samara. Only uResolution is required.
precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
float cover(float d){return 1.0-smoothstep(-fwidth(d),fwidth(d)+0.00001,d);}
float noise2(vec2 p){
    vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
    vec4 n=fract(sin(dot(i,vec2(27.1,113.))+vec4(0,27.1,113.,140.1))*4375.12);
    return mix(mix(n.x,n.y,f.x),mix(n.z,n.w,f.x),f.y);
}
void main(){
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
    vec3 col=mix(vec3(.08,.11,.105),vec3(.19,.22,.18),exp(-dot(p,p)));
    // Each wing fans away from its own nutlet on one side of the stalk.
    float side=sign(p.x);
    vec2 q=vec2(abs(p.x),p.y+.28);
    // The leading spar is almost straight. The thin trailing lamina widens
    // towards the tip, with a scalloped margin and a narrow basal attachment.
    float t=(q.x-.038)/(.82+.10*side);
    float u=clamp(t,0.,1.);
    float leading=.055+(.53+.13*side)*u+.067*sin(3.14159*u);
    float width=.51*pow(u,.80)*pow(max(0.,1.-u),.30)
                *(.92+.07*sin(8.*u)+.023*sin(43.*u+side));
    float along=(leading-q.y)/max(.003,width);
    float d=max(max(q.y-leading,leading-width-q.y),max(-t,t-1.));
    float grain=noise2(q*98.);
    // Longitudinal veins diverge from the nut and curve back to the margin.
    float phase=along*(4.+2.5*u)+2.3*u*u+.26*sin(7.*u+3.*along);
    float vein=abs(fract(phase+.5)-.5);
    float rib=1.-smoothstep(.015,.075+min(.22,fwidth(phase)),vein);
    float crossVein=.5+.5*cos(75.*u+5.*along+3.*noise2(q*15.));
    float transmission=.37+.36*u+.10*grain+.10*sin(3.1*along);
    vec3 wing=mix(vec3(.38,.23,.09),vec3(.96,.78,.46),transmission);
    float fork=abs(fract(phase+.5+.5*smoothstep(.36,.86,u))-.5);
    float twig=(1.-smoothstep(.012,.050+min(.22,fwidth(phase)),fork))*smoothstep(.32,.62,u);
    wing*=1.-.33*rib-.14*twig-.035*pow(crossVein,5.);
    wing=mix(col,wing,.76+.17*rib+.05*grain);
    wing=mix(wing,vec3(.49,.34,.135),.77*exp(-90.*abs(q.y-leading)));
    wing+=vec3(.13,.10,.047)*exp(-220.*abs(q.y-leading+.009));
    col=mix(col,wing,cover(d));
    vec2 stalk=vec2(p.x-.024*sin((p.y+.3)*9.),p.y+.16);
    col=mix(col,vec3(.46,.44,.18),cover(max(abs(stalk.x)-.012,abs(stalk.y)-.17)));
    vec2 nut=q-vec2(.083,.012);
    vec2 e=vec2((nut.x+.45*nut.y)/.11,(nut.y-.35*nut.x)/.142);
    float r=length(e);
    vec3 n=normalize(vec3(e,sqrt(max(.001,1.-r*r))));
    float light=max(0.,dot(n,normalize(vec3(-.45*side,.6,.7))));
    col=mix(col,(vec3(.29,.24,.095)+vec3(.36,.32,.12)*light)*(.86+.18*grain+.045*sin(26.*e.x+4.*e.y)),cover(r-1.));
    fragColor=vec4(col,1);
}
