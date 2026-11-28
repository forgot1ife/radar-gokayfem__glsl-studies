#version 300 es
// Recurved stem prickles | hooked rose prickles broaden into the cane surface.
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

float taperedSegment(vec2 p,vec2 a,vec2 b,float ra,float rb){
    vec2 ab=b-a;
    float t=clamp(dot(p-a,ab)/max(dot(ab,ab),1e-8),0.,1.);
    return length(p-a-t*ab)-mix(ra,rb,t);
}

float caneAxis(float y){return -.06+.16*y+.035*sin(3.2*y);}
vec3 prickle(vec3 c,vec2 p,float y,float side,float size){
    vec2 base=vec2(caneAxis(y)+.106*side,y);
    vec2 local=(p-base)*vec2(side,1.)/size;
    // A broad, flattened insertion narrows into a backward-curving sharp tip.
    vec2 a=vec2(0.),b=vec2(.23,.077),tip=vec2(.306,-.169);
    float best=1.,along=0.,sideNormal=0.;
    for(int i=0;i<22;i++){
        float t=float(i)/22.,u=float(i+1)/22.;
        vec2 from=mix(mix(a,b,t),mix(b,tip,t),t);
        vec2 to=mix(mix(a,b,u),mix(b,tip,u),u);
        float d=taperedSegment(local,from,to,.111*pow(1.-t,2.25),.111*pow(1.-u,2.25));
        if(d<best){
            best=d; along=(t+u)*.5;
            vec2 tangent=normalize(to-from);
            sideNormal=clamp(dot(local-from,vec2(-tangent.y,tangent.x))/
                             max(.002,.111*pow(1.-along,2.25)),-1.,1.);
        }
    }
    float ridge=exp(-abs(local.y-.034+.16*along*along)*38.);
    vec3 horn=mix(vec3(.40,.18,.143),vec3(.66,.39,.235),along+.21*ridge);
    horn=mix(horn,vec3(.36,.207,.133),smoothstep(.76,1.,along));
    horn*=.72+.29*sideNormal+.17*sqrt(max(.0,1.-sideNormal*sideNormal));
    horn+=.028*noise2(local*68.)+.049*exp(-abs(best)*95.);
    float attachment=exp(-max(best,0.)*57.)*exp(-dot(local,local)*48.);
    c*=1.-.27*attachment;
    return mix(c,horn,fill(best*size));
}
void main(){
    vec2 p=frame();
    vec3 c=woodland(p);
    float x=p.x-caneAxis(p.y),radius=.13-.021*p.y;
    float sx=x/radius;
    float light=sqrt(max(.0,1.-sx*sx))*.75-.27*sx;
    vec3 stem=mix(vec3(.207,.248,.112),vec3(.54,.56,.256),light);
    stem+=.048*noise2(vec2(x*105.,p.y*5.));
    stem=mix(stem,vec3(.49,.242,.19),.47*smoothstep(.1,.95,sx));
    c=mix(c,stem,fill(abs(x)-radius));
    c=prickle(c,p,-.68,1.,1.13);
    c=prickle(c,p,-.37,-1.,.85);
    c=prickle(c,p,-.025,1.,1.22);
    c=prickle(c,p,.41,-1.,1.03);
    c=prickle(c,p,.73,1.,.68);
    fragColor=vec4(c,1.);
}
