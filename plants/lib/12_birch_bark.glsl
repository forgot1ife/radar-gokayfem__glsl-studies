#version 300 es
// Silver birch trunk, dark lenticels and lifting papery ribbons. No optional uniforms.
precision highp float;
precision highp int;
uniform vec2 uResolution;
out vec4 fragColor;
// Use integer arithmetic so the bark pattern stays in place across renderers.
float cellNoise(ivec2 cell) {
    uint bits = uint(cell.x) * 2654435761u + uint(cell.y) * 2246822519u + 1013904223u;
    bits ^= bits >> 16;
    bits *= 3266489917u;
    bits ^= bits >> 13;
    return float(bits >> 8) * (1.0 / 16777216.0);
}

float hash(vec2 coords) {
    return cellNoise(ivec2(coords));
}
float field(vec2 p){
    vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float mask(float d){float w=fwidth(d)+.0001;return 1.-smoothstep(-w,w,d);}
void main(){
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
    float x=(p.x-.055*p.y-.025*sin(2.8*p.y))/.71;
    float z=sqrt(max(.0,1.-x*x));
    vec2 uv=vec2(asin(clamp(x,-1.,1.)),p.y);
    float cloud=field(uv*vec2(3.,7.))+.36*field(uv*vec2(8.,19.));
    vec3 paper=mix(vec3(.69,.64,.53),vec3(.96,.944,.87),clamp(cloud,0.,1.));
    paper+=.042*(field(uv*vec2(22,160))-.5);
    // Lenticels wrap around the cylinder and break into short dashes.
    for(int k=0;k<2;k++){
        vec2 grid=uv*vec2(3.8+2.*float(k),17.+10.*float(k));
        grid.x+=.037*sin(grid.y*.28)+hash(vec2(floor(grid.y),float(k)))*8.;
        vec2 id=floor(grid), f=fract(grid)-.5;
        float seed=hash(id+19.);
        float width=.024+.39*seed*seed;
        float h=.03+.095*seed;
        float d=abs(f.y+.15*hash(id+3.)+.053*sin(f.x*8.+seed*5.))-
                h*(1.-pow(min(abs(f.x)/width,1.),2.));
        float mark=mask(max(d,abs(f.x)-width))*smoothstep(.37,.70,seed);
        paper=mix(paper,vec3(.17,.14,.115),mark*(.8+.2*field(uv*120.)));
    }
    float ribbon=uv.y*2.5+.21*sin(uv.x*3.1+uv.y*2.)+.10*field(uv*4.);
    float lip=fract(ribbon+.5)-.5;
    float peel=smoothstep(.48,.76,field(vec2(uv.x*2.,floor(ribbon+.5))));
    paper=mix(paper,vec3(.68,.49,.34),.63*peel*exp(-15.*abs(lip+.055)));
    paper*=1.-.48*exp(-abs(lip+.028)*39.)*peel;
    paper+=vec3(.13,.105,.065)*exp(-abs(lip-.025)*28.)*peel;
    paper*=.56+.44*max(0.,dot(vec2(x,z),normalize(vec2(-.48,.88))));
    vec3 bg=mix(vec3(.085,.145,.13),vec3(.24,.27,.17),field(p*2.8));
    fragColor=vec4(mix(bg,paper,mask(abs(x)-1.)),1);
}
