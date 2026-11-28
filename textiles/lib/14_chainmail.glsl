#version 300 es
// Chainmail | alternating rows of interlinked burnished steel rings.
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

void main(){
    vec2 g=turn(-.16)*field()*3.9;
    vec3 c=vec3(.067,.087,.099)*linen(g*.11);
    float top=-20.;
    float aa=3.9/max(1.,min(uResolution.x,uResolution.y));
    float shadow=1.;
    float row=floor(g.y/.72+.5);
    for(int j=-1;j<=1;j++){
        float r=row+float(j);
        float parity=mod(r,2.);
        float shift=.75*parity;
        float col=floor((g.x-shift)/1.50+.5);
        for(int i=-1;i<=1;i++){
            vec2 id=vec2(col+float(i),r);
            float hand=2.*parity-1.;
            vec2 rel=g-vec2(id.x*1.50+shift,r*.72);
            float angle=hand*.32+.055*(hash(id)-.5);
            vec2 q=turn(angle)*rel;
            vec2 radii=vec2(.89,.49);
            vec2 e=q/radii;
            vec2 normal2=normalize(e/radii+vec2(.000001));
            float d=(length(e)-1.)/max(.001,length(normalize(e+.000001)/radii));
            float wire=.110;
            float z=hand*.80*q.y+.23*q.x+.095*sqrt(max(0.,1.-square(clamp(d/wire,-1.,1.))));
            shadow=min(shadow,.53+.47*smoothstep(.10,.36,abs(d)));
            if(abs(d)<wire+aa && z>top){
                top=z;
                float side=clamp(d/wire,-1.,1.);
                vec3 n=vec3(turn(-angle)*normal2*side,sqrt(max(0.,1.-side*side)));
                vec3 ray=reflect(vec3(0.,0.,-1.),n);
                float panel=exp(-square((ray.x+.48*ray.y+.34)*3.2));
                float rim=exp(-square((ray.y-.71)*6.));
                vec3 metal=vec3(.20,.245,.26)+vec3(.63,.67,.67)*panel+vec3(.38,.26,.14)*rim;
                metal*=.80+.20*smoothstep(-.50,.40,z);
                float theta=atan(e.y,e.x+.000001);
                float weld=.52+.46*hash(id);
                float gap=abs(theta-weld);
                float lines=cos(theta*69.+side*3.+id.x)*exp(-square(aa*69.));
                metal*=.94+.039*lines+.04*hash(id);
                metal+=vec3(.10,.075,.055)*exp(-square((gap-.057)*51.));
                metal*=.60+.40*smoothstep(.004,.045,gap);
                c=mix(c,metal,(1.-smoothstep(wire-aa,wire+aa,abs(d))));
            }
        }
    }
    if(top < -19.) c*=shadow;
    fragColor=vec4(c,1.);
}
