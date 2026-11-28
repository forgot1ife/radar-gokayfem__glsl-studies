#version 300 es
// Buttress-root flare | plank roots radiating from a rainforest trunk.
// uResolution is the viewport size in pixels. No optional uniforms.
precision highp float;
uniform vec2 uResolution;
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

// A plank widens as it approaches its toe. A sharp crest divides its two faces.
vec3 plank(vec3 c,vec2 p,vec2 start,vec2 toe,float bend,float breadth,float shade){
    float t=clamp((start.y-p.y)/(start.y-toe.y),0.,1.);
    float curve=t*t*(.35+.65*t);
    float center=mix(start.x,toe.x,curve)+bend*sin(3.14159*t);
    float w=.007+breadth*pow(max(.0001,sin(3.14159*pow(t,1.8))),.7);
    float toeGrain=.010*(noise2(p*82.)-.5)*smoothstep(.80,1.,t);
    float edge=max(abs(p.x-center)-w+toeGrain,max(p.y-start.y,toe.y-p.y));
    // The crest casts a narrow contact shadow on the soil and neighboring ribs.
    float shadow=exp(-max(edge,0.)/(.018+.033*t))*smoothstep(.12,.68,t);
    c*=1.-.38*shadow;
    float crossSection=(p.x-center)/w,crest=-.33+.13*sin(5.*t);
    float facet=mix(.91,.32,smoothstep(crest-.08,crest+.12,crossSection));
    facet+=.17*exp(-abs(crossSection-crest)*5.);
    float fibers=noise2(vec2(47.*(p.x-center),p.y*4.));
    vec3 wood=mix(vec3(.19,.156,.117),vec3(.60,.52,.355),facet*shade+.23*fibers);
    wood*=.84+.16*noise2(vec2((p.x-center)*112.,p.y*16.));
    float buried=smoothstep(.82,1.,t);
    wood=mix(wood,vec3(.24,.218,.125),buried*.60);
    wood*=1.-.25*buried;
    return mix(c,wood,fill(edge)*smoothstep(.015,.36,t));
}
void main(){
    vec2 p=frame();
    vec3 c=woodland(p);
    float horizon=-.24+.065*noise2(vec2(p.x*4.,1.));
    float floorMask=1.-smoothstep(horizon-.08,horizon+.06,p.y);
    vec3 soil=mix(vec3(.135,.116,.076),vec3(.31,.275,.15),noise2(p*vec2(16,40)));
    c=mix(c,soil,floorMask);
    c*=1.-.25*exp(-pow((p.y+.57)/.21,2.)-p.x*p.x);
    float radius=.267+.24*pow(clamp((.67-p.y)/1.27,0.,1.),3.);
    float x=p.x+.043*sin(p.y*2.);
    float trunk=max(abs(x)-radius,-.60-p.y);
    float flutes=noise2(vec2((x/radius)*12.,p.y*2.));
    vec3 bark=mix(vec3(.21,.19,.138),vec3(.48,.443,.31),.53-.34*x/radius+.24*flutes);
    bark*=.88-.21*x/radius;
    c=mix(c,bark,fill(trunk));
    c=plank(c,p,vec2(-.22,.83),vec2(-.93,-.49),.018,.14,.73);
    c=plank(c,p,vec2(.20,.74),vec2(.89,-.52),-.038,.17,.85);
    c=plank(c,p,vec2(-.105,.81),vec2(-.57,-.76),.045,.17,1.);
    c=plank(c,p,vec2(.098,1.10),vec2(.50,-.79),-.049,.17,1.12);
    c=plank(c,p,vec2(-.014,.67),vec2(-.13,-.87),.035,.14,.94);
    fragColor=vec4(c,1.);
}
