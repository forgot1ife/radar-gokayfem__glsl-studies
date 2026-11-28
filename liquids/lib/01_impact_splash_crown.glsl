#version 300 es
// An impact cavity, its rising crown sheet, and escaping beads.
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

float sheetRadius(float height) {
    return .405+.32*pow(clamp(height,0.0,1.30),1.44);
}
float crest(float a,float phase) {
    float scallop=.5+.5*cos(11.0*a+.68*sin(3.0*a));
    return .47+.16*phase+.31*pow(scallop,2.8)+.055*sin(4.0*a+.4);
}

void main() {
    vec2 p=(2.0*gl_FragCoord.xy-uResolution)/max(1.0,min(uResolution.x,uResolution.y));

    float phase=.50+.42*sin(1.6*uTime);
    // Elliptical ripples on the pool surface share the crown's footprint.
    vec2 pool=vec2(p.x,(p.y+.30)/.27);
    float r=length(pool);
    float wave=cos((r-.07*phase)*48.0+.14*sin(7.0*pool.x));
    float band=exp(-3.0*abs(r-.79));
    vec3 col=mix(vec3(.035,.10,.145),vec3(.13,.29,.34),
                 clamp(.51+.29*p.y+.12*grain(p*2.0),0.0,1.0));
    col+=band*(vec3(.15,.35,.35)*pow(.5+.5*wave,5.0)-vec3(.035)*(.5-.5*wave));
    col*=1.0-.54*exp(-5.0*r*r);
    // Intersect each half of a flared sheet in projected height coordinates.
    for(int side=0;side<2;side++){
        float z=side==0?1.0:-1.0;
        float t=(p.y+.30)/.80;
        float rad=.5;
        float depth=0.0;
        for(int j=0;j<7;j++){
            rad=sheetRadius(t);
            depth=sqrt(max(0.0,rad*rad-p.x*p.x));
            t=mix(t,(p.y+.30-z*.27*depth)/.80,.75);
        }
        rad=sheetRadius(t);
        float a=z*acos(clamp(p.x/rad,-1.0,1.0));
        float cap=crest(a,phase);
        float edge=max(max(-t,t-cap)*.80,abs(p.x)-rad);
        float mask=coverage(edge);
        float ribs=cos(11.0*a+.68*sin(3.0*a)+.63*(1.0-t));
        float glint=pow(.5+.5*ribs,5.0);
        float sideLight=.5+.5*cos(a-2.15);
        vec3 wall=mix(vec3(.047,.22,.27),vec3(.28,.65,.66),.28+.36*sideLight+.3*t);
        wall*=.78+.22*cos(15.0*t+1.2*ribs);
        wall+=vec3(.33,.42,.35)*glint*(.34+.55*t);
        col=mix(col,wall,mask*(side==0?.76:.82));
        float lip=exp(-abs(t-cap)*65.0);
        float cusp=exp(-abs(rad-abs(p.x))*140.0);
        float foot=exp(-abs(t)*49.0);
        col+=mask*(vec3(.68,.77,.64)*lip+vec3(.24,.38,.37)*cusp+vec3(.36,.52,.46)*foot);
    }
    for(int i=0;i<11;i++){
        float a=6.2831853*float(i)/11.0;
        float t=crest(a,phase);
        float rad=sheetRadius(t);
        vec2 bead=vec2(rad*cos(a),-.30+.80*t+.27*rad*sin(a));
        bead+=vec2(.048*cos(a),.06+.10*hash(vec2(i,1))+.055*phase);
        vec2 q=(p-bead)*vec2(1.0,.82);
        float size=.012+.012*hash(vec2(i,2));
        col=mix(col,vec3(.20,.49,.53),coverage(length(q)-size));
        col+=vec3(.64,.68,.60)*coverage(length(q-vec2(-.28,.36)*size)-.40*size);
    }

    fragColor=vec4(clamp(col,0.0,1.0),1.0);
}
