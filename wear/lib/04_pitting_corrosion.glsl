#version 300 es
// Irregular undercut pits in an oxidized alloy surface.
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

vec3 study(vec2 p) {
    float patina=cloud(p*3.+3.), grain=noise(p*320.);
    vec3 col=mix(vec3(.24,.205,.16),vec3(.57,.54,.45),patina)+.055*(grain-.5);
    float corrosionField=cloud(p*1.8+14.);
    for(int n=0;n<3;n++){
        float level=float(n);
        vec2 g=rot(level*1.3)*p*(5.5*exp2(level))+18.*level;
        vec2 id=floor(g);
        for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
            vec2 c=id+vec2(i,j);
            float size=hash(c+vec2(3,12));
            vec2 v=g-c-.18-.64*vec2(hash(c+6.),hash(c+9.));
            v.x*=1.14;
            float rad=.025+.39*size*size*smoothstep(.22,.68,corrosionField);
            float d=length(v)-rad+rad*.55*(noise(g*13.)-.5);
            float floorGlow=exp(-7.*length(v/max(rad,.001)-vec2(.22,-.24)));
            float light=dot(v/max(.001,length(v)),normalize(vec2(-.6,.8)));
            float rim=exp(-abs(d)/(.014+.08*rad));
            vec3 pit=mix(vec3(.068,.049,.032),vec3(.32,.207,.116),
                         .24+.48*grain+.25*(-light));
            pit+=vec3(.14,.096,.063)*floorGlow;
            float stain=exp(-max(0.,d)/(.018+.14*rad));
            col=mix(col,vec3(.31,.17,.082),.24*stain);
            col=mix(col,pit,edge(d));
            col+=rim*(.14+.32*light)*vec3(1.,.85,.59);
        }
    }
    return col;
}

void main() {
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/max(1.,min(uResolution.x,uResolution.y));
    fragColor=vec4(clamp(study(p),0.,1.),1.);
}
