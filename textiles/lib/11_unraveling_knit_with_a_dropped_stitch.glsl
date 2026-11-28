#version 300 es
// Dropped stitch | an open ladder and a live loop in saffron stockinette.
// WebGL2: draw a fullscreen triangle and set uResolution to the framebuffer size in pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
float square(float x) { return x*x; }
const float TAU = 6.28318530718;
vec2 field() { return (2.0*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y)); }
mat2 turn(float a) { return mat2(cos(a),sin(a),-sin(a),cos(a)); }
float cover(float d) { float w=max(fwidth(d)*0.55,0.00015); return 1.0-smoothstep(-w,w,d); }
float hash(vec2 p) { vec3 v=fract(p.xyx*vec3(.1031,.11369,.13787)); v+=dot(v,v.yzx+19.19); return fract((v.x+v.y)*v.z); }
float wave(float a) { return cos(a)*exp(-0.14*square(min(fwidth(a),12.0))); }

float capsule(vec2 p,vec2 a,vec2 b) {
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
}
void main(){
    vec2 p=turn(-.11)*field();
    vec2 g=p*vec2(5.2,6.4);
    g.x+=.09*sin(g.y*.65);
    vec2 cell=floor(g+.5);
    vec3 c=vec3(.145,.084,.071)*(.91+.08*wave(p.x*80.));
    float course=floor(g.y+.5);
    float sag=.09+.13*hash(vec2(course,83.));
    float rung=abs(mod(g.y+.5,1.)-.5+sag*cos(2.8*g.x)+.04*g.x*sin(course));
    float ladder=max(rung-.085,max(abs(g.x)-.68,-g.y-1.5));
    c=mix(c,vec3(.73,.39,.14)*(.85+.1*wave(g.x*43.+g.y)),cover(ladder));
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
        vec2 id=cell+vec2(i,j);
        if(id.x==0. && id.y>=-1.) continue;
        vec2 q=g-id;
        float level=clamp(q.y+.48,0.,1.);
        float width=.065+.32*smoothstep(.02,.91,level)-.035*smoothstep(.84,1.,level);
        width+=.035*sin(id.y*2.+id.x)*sin(3.14159*level);
        float d=abs(q.x)-width;
        float tube=length(vec2(d,max(abs(q.y)-.47,0.)));
        float bend=capsule(vec2(abs(q.x),q.y),vec2(.35,.47),vec2(.24,.54));
        tube=min(tube,bend);
        vec3 wool=mix(vec3(.74,.36,.11),vec3(.97,.61,.23),.55+.28*sign(q.x)+.16*hash(id));
        float twist=.84+.13*wave(q.y*30.+d*17.*sign(q.x))+.035*wave(q.y*61.+d*24.);
        wool*=.81+.19*smoothstep(-.37,-.07,q.y);
        c=mix(c,wool*(.53+.47*sqrt(max(0.,1.-square(clamp(tube/.18,0.,1.)))))*twist,cover(tube-.18));
    }
    vec2 e=(g-vec2(.0,-1.56))/vec2(.33,.58);
    float loop=abs(length(e)-1.)*.39;
    c=mix(c,vec3(.96,.63,.28)*(.72+.25*cos(loop*10.)),cover(loop-.105));
    fragColor=vec4(c,1.);
}
