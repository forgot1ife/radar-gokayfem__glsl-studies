#version 300 es
// Cut pomegranate, with translucent arils nested between membranes. No optional uniforms.
precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
vec2 hash(vec2 id){return fract(sin(vec2(dot(id,vec2(57.1,83.7)),dot(id,vec2(19.3,71.7))))*17384.46);}
float mask(float d){return 1.-smoothstep(-.5*fwidth(d)-.0001,.5*fwidth(d)+.0001,d);}
void main(){
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
    float r=length(p), a=atan(p.y,p.x);
    float edge=.84+.032*cos(5.*a)+.019*sin(3.*a+.7);
    vec3 col=mix(vec3(.09,.043,.063),vec3(.25,.115,.135),exp(-1.8*dot(p,p)));
    col=mix(col,vec3(.52,.075,.075),mask(r-edge));
    col=mix(col,vec3(.92,.74,.56),mask(r-edge+.036));
    vec2 grid=p*8.3; float nearest=1e3,second=1e3; vec2 local=vec2(0), key=vec2(0);
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
        vec2 id=floor(grid)+vec2(i,j), v=grid-id-.5-(hash(id)-.5)*.69;
        float d=dot(v,v);
        if(d<nearest){second=nearest;nearest=d;local=v;key=id;}
        else second=min(second,d);
    }
    float border=(second-nearest)/(sqrt(second)+sqrt(nearest)+.001);
    // Unequal locules meet at several junctions. Bow and wrinkle their walls
    // in fruit space so the membrane follows the clusters of arils.
    vec2 tissue=p+vec2(.085*sin(5.*p.y+1.)+.035*cos(11.*p.x+3.*p.y),
                       .092*sin(4.*p.x-3.*p.y)+.025*cos(14.*p.y+p.x));
    const vec2 chamber[6]=vec2[6](vec2(-.40,.42),vec2(.21,.57),
        vec2(.56,.03),vec2(.20,-.52),vec2(-.53,-.34),vec2(-.12,.025));
    float nearWall=4.,nextWall=4.;
    for(int k=0;k<6;k++){
        float dist=length(tissue-chamber[k])+(k==5?.085:0.);
        nextWall=min(nextWall,max(nearWall,dist)); nearWall=min(nearWall,dist);
    }
    float septum=.5*(nextWall-nearWall);
    float membrane=.013+.012*sin(9.*p.x+5.*p.y)+.009*cos(13.*p.y);
    float rind=.066+.022*sin(7.*a+.6)+.011*cos(13.*a);
    float aril=min(min(border-.014,(septum-membrane)*4.),(edge-r-rind)*4.);
    float dome=1.-exp(-9.*max(border,0.));
    vec2 h=hash(key+13.);
    vec3 ruby=mix(vec3(.45,.014,.057),vec3(.88,.12,.19),h.x)*(.59+.48*dome);
    ruby+=vec3(.35,.058,.045)*exp(-8.*dot(local-vec2(.19,-.14),local-vec2(.19,-.14)));
    // Transmitted light catches the lower rim of each angular juice sac.
    ruby+=vec3(.21,.027,.043)*exp(-12.*abs(border-.080))*smoothstep(-.1,.35,-local.y);
    vec2 glint=(local-vec2(-.17,.18))*vec2(1.,2.6);
    ruby+=vec3(.81,.61,.54)*exp(-42.*dot(glint,glint))*dome;
    vec3 recess=mix(vec3(.24,.028,.048),vec3(.94,.77,.56),1.-smoothstep(membrane-.004,membrane+.019,septum));
    col=mix(col,recess,mask(r-edge+rind));
    col=mix(col,ruby,mask(-aril));
    fragColor=vec4(col,1.);
}
