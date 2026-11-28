#version 300 es
// Sunflower capitulum with golden-angle achenes. No optional uniforms.
precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
float cover(float d){return 1.-smoothstep(-fwidth(d)-.0001,fwidth(d)+.0001,d);}
void main(){
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
    float r=length(p), a=atan(p.y,p.x+.000001);
    vec3 col=mix(vec3(.05,.088,.084),vec3(.14,.20,.145),exp(-dot(p,p)));
    for(int whorl=0;whorl<2;whorl++){
        float layer=float(whorl), rays=32.+3.*layer;
        float sector=a*rays/6.283185+.43*layer;
        float id=floor(sector+.5);
        float end=.932-.077*layer+.024*sin(id*6.283185*9./rays);
        float t=clamp((r-.62)/(end-.62),0.,1.);
        float offset=fract(sector+.5+.10*t*t)-.5;
        float width=.43*pow(max(0.,sin(3.14159*t)),.63);
        float d=max(abs(offset)-width,max(.62-r,r-end)*8.);
        vec3 gold=mix(vec3(.79,.39,.045),vec3(.99,.76,.18),.26+.45*t+.23*layer);
        gold*=.84+.16*cos(offset*14.)+.035*cos(offset*54.);
        col=mix(col,gold,cover(d));
    }
    col=mix(col,vec3(.22,.14,.062),cover(r-.692));
    if(r<.71){
        // Invert the radial spacing to search only nearby spiral indices.
        float expected=pow(r/.682,2.)*560.;
        float closest=20.,best=0.; vec2 oval=vec2(0);
        for(int j=-50;j<=50;j++){
            float i=floor(expected)+float(j);
            if(i<0.||i>=560.)continue;
            float theta=i*2.39996323;
            vec2 axis=vec2(cos(theta),sin(theta));
            vec2 delta=p-.682*sqrt((i+.5)/560.)*axis;
            vec2 e=vec2(dot(delta,axis),dot(delta,vec2(-axis.y,axis.x)))/vec2(.030,.021);
            float d=dot(e,e);
            if(d<closest){closest=d;oval=e;best=i;}
        }
        float random=fract(sin(best*27.13)*1347.1);
        float ridge=exp(-42.*pow(oval.y+.13*oval.x,2.));
        float scaleEdge=exp(-15.*abs(sqrt(closest)-.85))*clamp(oval.y+.36,0.,1.);
        vec3 seed=mix(vec3(.17,.115,.064),vec3(.43,.305,.16),random);
        seed+=(.13*ridge+.09*scaleEdge+.14*max(0.,1.-closest))*vec3(1.,.86,.65);
        seed=mix(seed,vec3(.88,.61,.15),.85*exp(-4.8*r)*(.48+.52*cos(best*2.2)));
        col=mix(col,seed,cover(closest-.95));
    }
    fragColor=vec4(col,1);
}
