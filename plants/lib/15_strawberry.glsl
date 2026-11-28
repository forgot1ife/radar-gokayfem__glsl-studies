#version 300 es
// Ripe strawberry with recessed achenes and a leafy calyx. No optional uniforms.
precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
float cover(float d){float w=fwidth(d)+.0001;return 1.-smoothstep(-w,w,d);}
void main(){
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
    p.x+=.09*p.y;
    vec3 col=mix(vec3(.11,.13,.14),vec3(.24,.21,.19),exp(-dot(p,p)));
    float v=(p.y+.105)/.755;
    float taper=.56+.24*v;
    vec2 e=vec2(p.x/max(.2,taper),v);
    float d=length(e)-1., z=sqrt(max(.00001,1.-dot(e,e)));
    vec3 n=normalize(vec3(e.x/taper,(v-e.x*e.x*.24/max(.2,taper))/.755,z/.56));
    vec3 light=normalize(vec3(-.55,.65,.75));
    float lit=max(dot(n,light),0.);
    vec3 red=mix(vec3(.40,.028,.038),vec3(.96,.14,.09),lit);
    red+=vec3(.21,.10,.085)*pow(max(dot(n,normalize(light+vec3(0,0,1))),0.),18.);
    // Latitude bands reduce the number of seeds towards either pole.
    float latitude=asin(clamp(v,-1.,1.)), longitude=atan(e.x,z);
    float row=round(latitude*4.8);
    float count=max(5.,round(24.*cos(row/4.8)*taper/.56));
    vec2 cell=vec2(fract(longitude*count/6.283185+.5*mod(row,2.)+.5)-.5,latitude*4.8-row);
    float seedID=floor(longitude*count/6.283185+.5*mod(row,2.)+.5);
    float varied=sin(seedID*67.2+row*17.3);
    cell+=.052*vec2(varied,cos(seedID*43.1+row*8.3));
    vec2 seed=cell/vec2(.125+.012*varied,.20);
    float pocket=length(seed);
    float mottling=sin(19.*longitude+cos(11.*latitude))*cos(24.*latitude+2.*longitude);
    red*=.98+.024*mottling;
    red*=1.-.59*exp(-.48*pocket*pocket);
    red+=vec3(.17,.061,.035)*exp(-5.*pow(pocket-1.38,2.))*clamp(.5-seed.y*.4,0.,1.);
    vec3 achene=mix(vec3(.68,.36,.10),vec3(.99,.78,.38),clamp(.52+.31*seed.y-.28*seed.x,0.,1.));
    red=mix(red,achene*(.68+.32*lit),cover(length(seed*vec2(1.36,1.1))-.88));
    col=mix(col,red,cover(d));
    for(int j=0;j<8;j++){
        float a=float(j)*2.39996;
        vec2 ray=vec2(.43*cos(a),.23*sin(a)-.038);
        vec2 q=p-vec2(.01,.595);
        float t=dot(q,ray)/dot(ray,ray);
        float s=(q.x*ray.y-q.y*ray.x)/length(ray)+.035*sin(3.14159*clamp(t,0.,1.));
        float width=(.058+.014*cos(a))*pow(max(0.,sin(3.14159*clamp(t,0.,1.))),.8);
        float leaf=max(abs(s)-width,max(-t,t-1.));
        vec3 green=mix(vec3(.12,.24,.065),vec3(.37,.47,.115),.45+.33*sin(a)+.22*exp(-180.*abs(s)));
        col=mix(col,green,cover(leaf));
    }
    float stem=max(abs(p.x-.05-.40*(p.y-.69))-.017,abs(p.y-.715)-.112);
    col=mix(col,vec3(.30,.38,.11),cover(stem));
    fragColor=vec4(col,1);
}
