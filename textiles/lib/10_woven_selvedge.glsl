#version 300 es
// Selvedge | striped linen with continuous weft returns at the free edge.
// WebGL2: draw a fullscreen triangle and set uResolution to the framebuffer size in pixels.

precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
float square(float x) { return x*x; }
const float TAU = 6.28318530718;
vec2 field() { return (2.0*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y)); }
mat2 turn(float a) { return mat2(cos(a),sin(a),-sin(a),cos(a)); }
float cover(float d) { float w=max(fwidth(d)*0.55,0.00015); return 1.0-smoothstep(-w,w,d); }
float wave(float a) { return cos(a)*exp(-0.14*square(min(fwidth(a),12.0))); }

float hash(vec2 p) { vec3 v=fract(p.xyx*vec3(.1031,.11369,.13787)); v+=dot(v,v.yzx+19.19); return fract((v.x+v.y)*v.z); }
void main(){
    vec2 p=turn(-.20)*field();
    float edge=.34+.037*sin(4.*p.y)+.006*sin(15.*p.y);
    vec2 g=vec2((p.x-edge)*24.,p.y*31.);
    vec3 c=vec3(.115,.135,.14)*(.91+.09*cos(p.y*2.));
    c*=1.-.35*exp(-abs(g.x-.28)*1.4);
    vec2 id=floor(g+.5),q=fract(g+.5)-.5;
    float stripe=step(-6.5,id.x)*step(id.x,-3.5)+step(-1.5,id.x)*step(id.x,-.5);
    vec3 warp=mix(vec3(.76,.70,.55),vec3(.19,.34,.40),stripe);
    if(id.x < -8.5) warp=mix(warp,vec3(.62,.36,.27),.52*step(4.5,mod(id.x,8.)));
    float warpMask=cover(abs(q.x)-.39)*cover(g.x-.42);
    vec3 vert=warp*(.68+.30*cos(q.x*3.6)+.045*wave(g.y*16.+q.x*8.));
    vec3 horiz=vec3(.86,.78,.60)*(.68+.31*cos(q.y*4.)+.044*wave(g.x*18.+q.y*5.));
    float turnY=mod(g.y+.5,2.)-1.;
    vec2 e=vec2(max(g.x,0.)/.71,turnY/.5);
    float loop=abs(length(e)-1.)*.50;
    float weftDist=g.x>0.?loop:abs(q.y);
    float pair=floor((g.y+.5)*.5);
    float weft=cover(weftDist-.31);
    if(g.x>0.) {
        float twist=atan(e.y,max(e.x,.0001))*8.+weftDist*5.;
        horiz=vec3(.90,.77,.57)*(.77+.17*cos(weftDist*4.)+.06*wave(twist));
    }
    horiz*=.95+.08*hash(vec2(pair,1.));
    vert*=.94+.06*smoothstep(.02,.4,abs(q.y));
    float front=mod(id.x+id.y,2.);
    c=mix(c,vert,warpMask);
    c=mix(c,horiz*mix(1.,.80+.20*cos(weftDist*4.),step(0.,g.x)),weft);
    c=mix(c,vert,warpMask*front);
    fragColor=vec4(c,1.);
}
