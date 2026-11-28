#version 300 es
// A mineral tide line records several wetting events below a ceiling joint.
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

float gaussian(float x) { return exp(-x*x); }

void main() {
    vec2 p=(2.0*gl_FragCoord.xy-uResolution)/max(1.0,min(uResolution.x,uResolution.y));

    float pores=grain(p*56.0);
    float plaster=grain(p*12.0);
    vec3 col=vec3(.85,.812,.723)*(.88+.12*plaster+.10*pores);
    float joint=.64+.024*p.x+.009*grain(p*9.0);
    col*=1.0-.22*exp(-abs(p.y-joint)*127.0);
    float below=1.0-smoothstep(joint-.008,joint+.012,p.y);
    float warp=.049*(grain(p*7.0)-.5)+.016*(pores-.5);
    // Broad overlapping wet lobes and a single narrow run on porous plaster.
    float drop=.40*gaussian((p.x+.18)/.54)+.37*gaussian((p.x+.36)/.20)
              +.49*gaussian((p.x-.18)/.25)+.24*gaussian((p.x-.55)/.13);
    float wick=.27*gaussian((p.x+.21)/.048);
    float outer=joint-p.y-drop-wick-warp-.033-.025*(1.0-exp(-.18*max(uTime,0.0)));
    float wet=coverage(outer)*below;
    col=mix(col,vec3(.62,.496,.34)*(.93+.13*pores),wet*(.38+.18*plaster));
    col*=1.0-below*.23*exp(-abs(outer)*83.0)*(.62+.48*pores);
    float old=joint-p.y-.80*drop-.39*wick-warp-.020+.038*sin(p.x*7.0);
    col*=1.0-below*.18*exp(-abs(old)*98.0);
    float damp=joint-p.y-.64*drop-.14*wick-warp+.024*cos(p.x*10.0);
    col=mix(col,vec3(.48,.408,.321)*(.90+.16*plaster),below*(1.0-smoothstep(-.042,.045,damp))*.48);

    fragColor=vec4(clamp(col,0.0,1.0),1.0);
}
