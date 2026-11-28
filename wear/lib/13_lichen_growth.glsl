#version 300 es
// Crustose and squamulose lichen growing across a fractured slate surface.
// uResolution: framebuffer size in pixels. Optional uTime: elapsed seconds (zero shows mid-process).
precision highp float;
uniform vec2 uResolution;
uniform float uTime;
out vec4 fragColor;

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(.1031,.11369,.13787));
    q += dot(q,q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
    vec2 i=floor(p), f=fract(p);
    f=f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
float grain(vec2 p) {
    return .56*noise2(p)+.28*noise2(p*2.07+12.1)+.16*noise2(p*4.13-8.7);
}

float coverage(float distanceToEdge) {
    float w=max(fwidth(distanceToEdge),.00001);
    return 1.0-smoothstep(-.5*w,.5*w,distanceToEdge);
}

void main() {
    vec2 p=(2.0*gl_FragCoord.xy-uResolution)/max(1.0,min(uResolution.x,uResolution.y));

    float coarse=grain(p*6.0);
    float rough=grain(p*49.0);
    float bedding=.5+.5*sin(31.0*p.y+12.0*p.x+8.0*coarse);
    vec3 col=mix(vec3(.16,.198,.19),vec3(.47,.47,.414),.43*coarse+.45*rough+.12*bedding);
    // Colony boundaries follow the coarse moisture field and break up into scales.
    float climate=grain(p*1.7+vec2(2.3,7.9));
    float advance=.025*(1.0-exp(-.19*max(uTime,0.0)));
    float field=.48-climate+.19*(grain(p*11.0)-.5)+.074*(rough-.5)-advance;
    vec2 q=p*36.0+vec2(grain(p*13.0),grain(p*13.0+8.0))*.86;
    vec2 cell=floor(q);
    float first=8.0,second=8.0,identity=0.0;
    for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){
        vec2 id=cell+vec2(x,y);
        vec2 v=id+.12+.76*vec2(hash(id),hash(id+1.7))-q;
        float d=dot(v,v);
        if(d<first){second=first;first=d;identity=hash(id+4.7);}else second=min(second,d);
    }
    float joint=sqrt(second)-sqrt(first);
    float scale=field-.018*joint;
    float crack=1.0-smoothstep(.015,.13,joint);
    vec3 thallus=mix(vec3(.44,.485,.34),vec3(.81,.75,.44),
                    smoothstep(.38,.68,coarse+.14*(identity-.5)));
    thallus*=.86+.19*rough+.13*identity;
    thallus*=1.0-.32*crack;
    thallus+=vec3(.09,.092,.071)*exp(-abs(joint-.16)*13.0);
    col=mix(col,vec3(.63,.65,.52)*(.72+.37*rough),coverage(scale-.012)*.82);
    col=mix(col,thallus,coverage(scale));
    // Small ochre apothecia gather only on mature crust.
    vec2 cups=p*28.0;
    vec2 cupID=floor(cups);
    vec2 offset=fract(cups)-(.22+.56*vec2(hash(cupID+6.1),hash(cupID-3.5)));
    float size=.05+.12*hash(cupID+2.1);
    float disk=length(offset*vec2(1.0,1.22))-size;
    float fertile=smoothstep(.035,.09,-field)*smoothstep(.43,.73,hash(cupID));
    col=mix(col,vec3(.79,.67,.40),coverage(disk)*fertile);
    col=mix(col,vec3(.39,.256,.155),coverage(disk+.044)*fertile);

    fragColor=vec4(clamp(col,0.0,1.0),1.0);
}
