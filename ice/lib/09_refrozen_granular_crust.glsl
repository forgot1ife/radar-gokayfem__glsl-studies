#version 300 es
// Refrozen granular crust | fused grains and interstitial ice.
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

// Distances to the closest two grain nuclei give each grain a raised collar.
vec3 grains(vec2 p) {
    vec2 id=floor(p), local=fract(p);
    float first=5., second=5., seed=0.;
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++) {
        vec2 k=vec2(i,j);
        vec2 nucleus=.15+.7*vec2(hash(id+k),hash(id+k+19.));
        float r=length(k+nucleus-local);
        if(r<first){ second=first; first=r; seed=hash(id+k+41.); }
        else second=min(second,r);
    }
    return vec3(first,second-first,seed);
}
void main() {
    vec2 p=frame(), bed=p*vec2(1.,1.24);
    // Rotate and warp independent frost fields so coherent melt patches
    // thread between grains without exposing the underlying noise lattice.
    mat2 turn=mat2(.8,.6,-.6,.8);
    vec2 warped=turn*bed+ .21*vec2(noise2(bed*3.6+13.),noise2(turn*bed*4.1));
    float pond=.53*noise2(warped*3.9)+.31*noise2(turn*warped*8.7+6.)
              +.16*noise2(warped*18.9-7.);
    vec3 g=grains(bed*17.+.23*vec2(noise2(bed*22.),noise2(bed*19.)));
    float fused=smoothstep(.17,.61,pond);
    float collar=smoothstep(.012,.19,g.y);
    float relief=(.30+.70*fused)*(.30*collar+.42*(1.-g.x)+.09*g.z);
    vec3 n=normalize(vec3(-dFdx(relief),-dFdy(relief),9./min(uResolution.x,uResolution.y)));
    vec3 light=normalize(vec3(-.62,.52,.60));
    float diffuse=max(dot(n,light),0.);
    vec3 glass=mix(vec3(.27,.45,.53),vec3(.54,.71,.75),pond);
    vec3 core=mix(vec3(.43,.65,.71),vec3(.89,.95,.93),g.z*.6+.4*collar);
    vec3 c=mix(glass,core,fused*smoothstep(.005,.12,g.y));
    c*=.67+.51*diffuse;
    c+=vec3(.9,.98,1.)*.41*pow(max(dot(n,normalize(light+vec3(0,0,1))),0.),22.);
    c+=.045*(noise2(bed*105.)-.5);
    fragColor=vec4(c,1.);
}
