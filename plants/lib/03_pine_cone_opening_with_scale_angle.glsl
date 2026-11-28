#version 300 es
// Pine cone opening | woody scales pivot at their bases.
// uResolution is the viewport size in pixels. Optional uOpen shifts the cone from closed (-1) to open (+1).
precision highp float;
uniform vec2 uResolution;
uniform float uOpen;
out vec4 fragColor;

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
    q += dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
    vec2 i=floor(p), f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float fill(float d) {
    float w=max(fwidth(d)*.65,.75/min(uResolution.x,uResolution.y));
    return 1.-smoothstep(-w,w,d);
}
vec2 frame() {
    return (2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
}

vec3 woodland(vec2 p){
    vec2 canopy=mat2(.8,.6,-.6,.8)*p;
    float foliage=.76*noise2(canopy*1.8+13.)+.35*noise2(p*4.3)
                 +.17*noise2(canopy*8.+3.)+.10*p.y;
    float distantTrunk=exp(-pow((p.x+.83+.16*p.y)*8.,2.));
    foliage-=.23*distantTrunk;
    return mix(vec3(.055,.094,.085),vec3(.31,.365,.24),smoothstep(.15,1.22,foliage));
}
// Local coordinates along and across a finite woody axis.
vec2 axis(vec2 p,vec2 a,vec2 b){
    vec2 along=normalize(b-a);
    return vec2(dot(p-a,along),dot(p-a,vec2(-along.y,along.x)));
}

vec3 coneScale(vec3 c,vec2 p,vec2 hinge,float az,float len,float opening,float seed){
    float angle=.17+1.10*opening;
    vec2 tip=hinge+len*vec2(sin(az)*sin(angle),cos(angle)-.13*cos(az)*sin(angle));
    vec2 q=axis(p,hinge,tip);
    float reach=length(tip-hinge),t=clamp(q.x/reach,0.,1.);
    float halfWidth=(.018+.081*sin(t*1.64))*(.47+.53*abs(cos(az)));
    // Clip the distal corners into the diamond-shaped exposed scale face.
    halfWidth*=1.-.70*smoothstep(.78,1.,t);
    float endSlope=min(.37,reach*.23/max(.001,halfWidth));
    float cap=max(abs(q.y)-halfWidth,max(-q.x,q.x-reach+endSlope*abs(q.y)));
    vec3 wood=mix(vec3(.155,.081,.045),vec3(.56,.32,.153),t*.77+.19*seed);
    wood+=vec3(.047,.029,.015)*sin(q.y*246.+2.*noise2(p*27.));
    float boss=1.-smoothstep(.0,.47,abs(t-.86)*2.3+abs(q.y)/max(halfWidth,.001)*.43);
    float face=smoothstep(.63,.74,t+.13*abs(q.y)/max(halfWidth,.001));
    wood=mix(wood,vec3(.62,.405,.232)*(.72+.23*seed),face*.74);
    wood+=vec3(.21,.14,.075)*boss;
    wood*=.78+.22*(1.-abs(q.y)/max(.001,halfWidth));
    wood*=.79+.24*cos(az);
    wood+=.105*exp(-abs(cap)*145.)*smoothstep(.69,.97,t);
    return mix(c,wood,fill(cap));
}
void main(){
    vec2 p=frame();
    vec3 c=woodland(p);
    float openAmount=clamp(.58+.58*uOpen,0.,1.);
    float stalk=max(abs(p.x+.016*sin(p.y*8.))-.044,p.y+.36);
    c=mix(c,vec3(.28,.20,.12),fill(stalk));
    float body=(length((p-vec2(0,-.01))/vec2(.199,.59))-1.)*.245;
    c=mix(c,vec3(.19,.107,.059),fill(body));
    // Draw the upper whorls first, then cover their bases with lower scales.
    for(int row=0;row<7;row++){
        float r=float(row),y=.47-.158*r;
        float radius=.25*sqrt(max(.035,1.-pow((y+.035)/.62,2.)));
        for(int j=0;j<6;j++){
            float stepAngle=(float(j/2)+.22+.39*mod(r,2.))*.99;
            float az=(2.80-stepAngle)*(mod(float(j),2.)*2.-1.);
            vec2 hinge=vec2(.74*radius*sin(az),y-.055*cos(az));
            c=coneScale(c,p,hinge,az,.135+.98*radius,openAmount,hash(vec2(j,row)));
        }
    }
    fragColor=vec4(c,1.);
}
