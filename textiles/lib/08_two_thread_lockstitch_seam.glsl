#version 300 es
// Lockstitch | cutaway through two plies, with coral needle and ivory bobbin threads.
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
float capsule(vec2 p,vec2 a,vec2 b) {
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
}

// Elliptical loops are projected obliquely so both crossings can be seen.
float ellipseWire(vec2 p,vec2 radii) {
    vec2 e=p/radii;
    return abs(length(e)-1.)/max(.01,length(e/max(length(e),.001)/radii));
}
void main() {
    vec2 p=turn(-.105)*field();
    p.y-=.046*sin(2.2*p.x);
    float x=mod(p.x+.34,.68)-.34;
    float face=.295-.04*exp(-square(x/.075));
    float shell=abs(p.y)-face;
    vec3 c=vec3(.09,.125,.143)*(.90+.10*cos(p.y*3.));
    vec3 cloth=mix(vec3(.12,.33,.35),vec3(.25,.48,.46),step(0.,p.y));
    float course=p.y*24.+.13*sin(p.x*36.);
    cloth*=.82+.12*wave(course*TAU)+.08*wave(p.x*143.+sin(course*TAU));
    cloth*=1.-.45*exp(-abs(p.y)*104.);
    c=mix(c,cloth,cover(shell));
    c*=1.-.46*exp(-square(x/.075))*cover(shell-.017);
    float ax=abs(x);
    vec2 q=vec2(x,p.y);
    float loop=ellipseWire(q-vec2(0.,.002),vec2(.055,.064));
    loop=max(loop,p.y-.019);
    float leg=capsule(vec2(ax,p.y),vec2(.052,.017),vec2(.026,face+.005));
    float top=capsule(vec2(ax,p.y),vec2(.026,face+.005),vec2(.34,.311));
    float red=min(loop,min(leg,top));
    // Bobbin yarn turns upward through the bight, crossing behind one leg and in front of the other.
    float excursion=capsule(q,vec2(-.077,-face-.009),vec2(-.040,-.049));
    excursion=min(excursion,capsule(q,vec2(-.040,-.049),vec2(.036,.005)));
    excursion=min(excursion,capsule(q,vec2(.036,.005),vec2(.075,-face-.009)));
    float lower=min(excursion,capsule(vec2(ax,p.y),vec2(.075,-face-.009),vec2(.34,-.311)));
    float rw=.0165,bw=.015;
    float grain=.93+.07*wave(218.*(p.x+.81*p.y));
    vec3 coral=vec3(.99,.38,.23)*grain*(.66+.34*sqrt(max(0.,1.-square(red/rw))));
    vec3 flax=vec3(.99,.85,.62)*grain*(.67+.33*sqrt(max(0.,1.-square(lower/bw))));
    c*=1.-.32*exp(-max(min(lower-bw,red-rw),0.)*52.);
    c=mix(c,flax,cover(lower-bw));
    c=mix(c,coral,cover(red-rw));
    c=mix(c,flax,cover(lower-bw)*smoothstep(-.017,.013,x));
    fragColor=vec4(c,1.);
}
