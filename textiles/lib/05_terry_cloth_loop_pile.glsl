#version 300 es
// Terry cloth | sea-glass cotton with a woven border.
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
float linen(vec2 p) {
    vec2 t=p*vec2(56.,68.);
    float over=mod(floor(t.x)+floor(t.y),2.);
    return .88+.075*mix(wave(t.x*TAU),wave(t.y*TAU),over)+.05*hash(floor(t));
}

void main() {
    vec2 p=turn(-.14)*field();
    vec2 g=p*vec2(7.8,10.2);
    g+=.13*vec2(sin(2.6*p.y+1.5*p.x),cos(3.4*p.x));
    vec3 c=vec3(.067,.20,.19)*linen(p);
    vec2 cell=floor(g);
    // Paint the far row first so each leaning loop occludes its neighbour.
    for(int j=1;j>=-1;j--) for(int i=-1;i<=1;i++) {
        vec2 id=cell+vec2(i,j);
        float seed=hash(id);
        vec2 center=id+vec2(.4+.23*sin(id.y*2.4)+.19*seed,.48);
        vec2 q=turn(-.25+.44*(seed-.5))*(g-center);
        q.x+=.07*sin(3.7*q.y+seed*6.);
        vec2 e=q/vec2(.29+.10*seed,.51+.23*seed);
        float angle=atan(e.y,e.x+.00001);
        float d=(length(e)-1.)*mix(.31,.54,abs(sin(angle)));
        float rad=.134+.018*sin(angle*3.+seed*7.);
        float crown=sqrt(max(0.,1.-square(clamp(d/rad,-1.,1.))));
        vec3 dye=mix(vec3(.23,.63,.56),vec3(.82,.81,.58),
                     1.-smoothstep(.032,.041,abs(abs(center.y/12.+.56)-.092)));
        float braid=wave(angle*24.+seed*12.+d*40.);
        rad+=.012*braid;
        float twist=.86+.14*braid+.045*wave(angle*71.-d*56.);
        float fuzz=exp(-abs(abs(d)-rad)*46.)*(.5+.5*wave(angle*61.+seed*8.));
        c*=1.-.17*exp(-max(abs(d)-rad,0.)*14.);
        dye+=vec3(.15,.14,.095)*fuzz;
        c=mix(c,dye*(.38+.48*crown+.19*sin(angle)+.12*seed)*twist,cover(abs(d)-rad));
    }
    fragColor=vec4(c,1.);
}
