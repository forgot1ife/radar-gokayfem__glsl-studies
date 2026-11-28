#version 300 es
// A plunging breaker pitches a translucent lip over a shallow sand shelf.
// Set uResolution to the framebuffer size. Optional uTime is elapsed seconds.
precision highp float;
uniform vec2 uResolution;
uniform float uTime;
out vec4 fragColor;
vec2 viewPlane() {
    return (2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
}

float hash(vec2 p) {
    vec3 h = fract(p.xyx * vec3(.1031,.1030,.0973));
    h += dot(h,h.yzx+33.33);
    return fract((h.x+h.y)*h.z);
}
float noise2(vec2 p) {
    vec2 i=floor(p), f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}

// Trace a closed side profile with cubic arcs. Accumulate winding and edge distance.
void arc(vec2 p,vec2 a,vec2 b,vec2 c,vec2 d,inout float dist,inout float winding) {
    vec2 prev=a;
    for(int i=1;i<=16;i++) {
        float u=float(i)/16.,v=1.-u;
        vec2 next=v*v*v*a+3.*v*v*u*b+3.*v*u*u*c+u*u*u*d;
        vec2 edge=next-prev, delta=p-prev;
        float k=clamp(dot(delta,edge)/max(.0000001,dot(edge,edge)),0.,1.);
        dist=min(dist,length(delta-k*edge));
        if((prev.y>p.y)!=(next.y>p.y)) {
            if(p.x<prev.x+edge.x*(p.y-prev.y)/edge.y) winding+=1.;
        }
        prev=next;
    }
}
void main() {
    vec2 uv=viewPlane(); float t=uTime+8.42;
    float cycle=.92*t, plunge=.5+.5*sin(cycle);
    vec2 p=uv-vec2(.06*sin(cycle),.035*cos(cycle));
    float aa=max(2./min(uResolution.x,uResolution.y),.001);
    vec3 sky=mix(vec3(.91,.83,.67),vec3(.39,.66,.77),smoothstep(-.33,1.,uv.y));
    float sandLine=-.56+.092*uv.x+.014*sin(4.*uv.x);
    vec3 sand=mix(vec3(.57,.40,.24),vec3(.82,.66,.43),
                   .60*noise2(85.*uv)+.40*noise2(9.*uv));
    // The back of the sand shelf shows through the tube opening.
    float distant=-.37+.007*sin(12.*uv.x+.6*t);
    vec3 shallows=mix(sand*vec3(.68,.90,.89),vec3(.35,.67,.68),
                      smoothstep(sandLine-.03,distant+.02,uv.y));
    vec3 col=mix(sand,shallows,smoothstep(sandLine-.13,sandLine+.02,uv.y));
    col=mix(col,sky,smoothstep(distant-aa,distant+aa,uv.y));
    float d=100.,crossings=0.;
    vec2 left=vec2(-8.,-.11), shoulder=vec2(-1.05,-.08);
    vec2 crest=vec2(.16,.48+.055*cos(cycle));
    vec2 lip=vec2(.61+.075*plunge,.13-.24*plunge);
    vec2 trough=vec2(.55,-.37), shore=vec2(1.44,-.43);
    arc(p,left,vec2(-5.,-.09),vec2(-1.9,-.18),shoulder,d,crossings);
    arc(p,shoulder,vec2(-.48,-.065),vec2(-.33,.55),crest,d,crossings);
    arc(p,crest,crest+vec2(.29,.02),lip+vec2(.02,.21),lip,d,crossings);
    arc(p,lip,lip+vec2(-.055,-.025),vec2(.40,.40),vec2(.19,.31),d,crossings);
    arc(p,vec2(.19,.31),vec2(-.18,.20),vec2(.04,-.35),trough,d,crossings);
    arc(p,trough,vec2(.86,-.38),vec2(1.17,-.39),shore,d,crossings);
    // Close the section along the sand below the free surface.
    arc(p,shore,vec2(1.25,-.52),vec2(-3.,-1.),vec2(-8.,-1.5),d,crossings);
    arc(p,vec2(-8.,-1.5),vec2(-8.,-1.),vec2(-8.,-.4),left,d,crossings);
    float inside=mod(crossings,2.),sd=mix(d,-d,inside);
    float grain=noise2(vec2(p.x*18.-2.*t,p.y*32.));
    float stripe=.5+.5*sin(62.*d+3.*noise2(10.*p-vec2(.8*t,0.))-2.7*t);
    vec3 sea=mix(vec3(.035,.29,.34),vec3(.21,.71,.67),smoothstep(-.52,.40,p.y));
    sea+=.09*stripe*exp(-4.*d);
    sea=mix(sea,sand*vec3(.64,.84,.82),.40*smoothstep(-.30,-.08,sandLine-uv.y));
    float froth=(1.-smoothstep(.012,.078,d+.04*(grain-.5)))*
                smoothstep(-.31,.02,p.x)*(.45+.55*grain);
    float lipRegion=smoothstep(-.27,.02,p.x)*smoothstep(.13,.38,p.y);
    float bubbleField=noise2(p*vec2(92.,122.)+vec2(-2.1*t,.7*t));
    float clumps=noise2(p*vec2(19.,23.)+vec2(-.8*t,.3*t));
    froth*=.48+.55*clumps;
    froth+=lipRegion*exp(-8.*d)*smoothstep(.35,.72,.62*bubbleField+.38*clumps);
    float innerLace=1.-smoothstep(.04,.19,abs(noise2(49.*p-vec2(.75*t,0))-.51));
    froth+=.39*innerLace*exp(-8.*d)*smoothstep(-.04,.57,p.x);
    col=mix(col,mix(sea,vec3(.94,.97,.89),clamp(froth,0.,1.)),1.-smoothstep(-aa,aa,sd));
    // Wind tears droplets off the crown along short ballistic arcs.
    for(int j=0;j<55;j++) {
        float id=float(j), life=fract(.83*t+hash(vec2(id,1.)));
        float launch=hash(vec2(id,7.));
        vec2 start=mix(crest,lip,launch*.83);
        start.y+=.12*sin(3.14159*launch*.83);
        vec2 drop=start+vec2((.17+.36*hash(vec2(id,2.)))*life,
                            (.30+.81*hash(vec2(id,3.)))*life-.78*life*life);
        float r=(.003+.011*pow(hash(vec2(id,9.)),2.))*(1.-.66*life);
        col=mix(col,vec3(.95,.96,.86),.78*(1.-smoothstep(r-aa,r+aa,length(p-drop))));
    }
    fragColor=vec4(col,1.);
}
