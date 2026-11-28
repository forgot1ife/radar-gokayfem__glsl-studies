#version 300 es
// Evaporated droplets and concentric limescale rings on slate glaze.
// WebGL2 fullscreen pass. Set uResolution to the drawing-buffer size in pixels.

precision highp float;
precision highp int;
uniform vec2 uResolution;
out vec4 fragColor;

float hash(vec2 p) {
    uvec2 cell=uvec2(ivec2(p));
    uint bits=(cell.x+731u)*15485863u ^ (cell.y+1871u)*32452843u;
    bits=(bits^(bits>>13u))*49979687u;
    bits=(bits^(bits>>16u))*67867967u;
    return float((bits^(bits>>11u))>>8u)/16777216.;
}
float noise(vec2 p) {
    vec2 i=floor(p), f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float cloud(vec2 p) {
    return .54*noise(p)+.27*noise(p*2.07+4.)+.13*noise(p*4.21)+.06*noise(p*8.61);
}
mat2 rot(float a) { return mat2(cos(a),sin(a),-sin(a),cos(a)); }
float edge(float x) { float w=max(.0001,fwidth(x)); return 1.-smoothstep(-w,w,x); }

// A drying droplet pins at its outer edge, then retreats in broken terraces.
vec3 deposit(vec3 col,vec2 p,vec2 center,vec2 axes,float tilt,float key){
    vec2 q=rot(tilt)*(p-center)/axes;
    float r=length(q);
    float a=atan(q.y,q.x+.00001);
    float coarse=cloud(q*3.+key);
    float mineral=noise(p*220.);
    float dist=r-1.+.11*(coarse-.5)+.024*sin(5.*a+.9);
    float grain=.4+.6*mineral;
    float settled=.51+.49*cos(a-2.1+key);
    float thickness=.012+.049*settled;
    float aa=2./(max(1.,min(uResolution.x,uResolution.y))*min(axes.x,axes.y));
    float rim=exp(-abs(dist)/(thickness+aa*.33));
    float inner=exp(-abs(dist+.126+.03*cos(2.*a))/(.012+aa*.29));
    inner*=smoothstep(.35,.65,coarse);
    float film=(1.-smoothstep(-aa,aa,dist))*(.085+.15*settled*coarse);
    float chalk=grain*(rim*(.51+.4*settled)+inner*.5+film);
    return mix(col,vec3(.83,.84,.77),clamp(chalk,0.,.94));
}
vec3 study(vec2 p) {
    float n=cloud(p*8.),grain=noise(p*310.);
    vec3 col=vec3(.089,.164,.197)*(.83+.35*n)+.024*grain;
    col+=vec3(.09,.115,.12)*exp(-3.*abs(p.x+.65*p.y+.5));
    vec2 tile=floor((p+vec2(1.65,1.24))/vec2(3.3,2.48));
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
        vec2 id=tile+vec2(i,j);
        vec2 local=p-id*vec2(3.3,2.48);
        for(int k=0;k<9;k++){
            vec2 seed=id+vec2(float(k)*7.,13.);
            vec2 c=(vec2(hash(seed+2.),hash(seed+8.))-.5)*vec2(3.3,2.48);
            float size=.06+.30*hash(seed+4.);
            if(k==0){c=vec2(-.43,.15);size=.54;}
            if(k==1){c=vec2(.41,-.25);size=.31;}
            if(length(local-c)<size*1.55){
                float spin=6.*hash(seed);
                col=deposit(col,local,c,vec2(size*1.18,size),spin,float(k));
                if(k==1 || k==4){
                    col=deposit(col,local,c+size*vec2(.96,.57),vec2(.29,.24)*size,spin,6.);
                }
            }
        }
    }
    return col;
}
void main() {
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y));
    fragColor=vec4(clamp(study(p),0.,1.),1.);
}
