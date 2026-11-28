#version 300 es
// Close study of scaly pine rhytidome. No optional uniforms.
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

vec2 hash(vec2 coords) {
    ivec2 cell = ivec2(coords);
    return vec2(cellNoise(cell), cellNoise(cell.yx + ivec2(17, 109)));
}
float grain(vec2 p){
    vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
    return mix(mix(hash(i).x,hash(i+vec2(1,0)).x,f.x),mix(hash(i+vec2(0,1)).x,hash(i+1.).x,f.x),f.y);
}
void main(){
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
    vec2 g=p*vec2(4.5,2.4);
    g+=vec2(.36*sin(3.*p.y)+.39*grain(p*9.),.33*grain(p*12.+8.));
    float first=30.,second=30.; vec2 key=vec2(0),loc=vec2(0);
    for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
        vec2 id=floor(g)+vec2(x,y), v=g-id-.5-.72*(hash(id)-.5);
        float d=length(v);
        if(d<first){second=first;first=d;key=id;loc=v;}
        else second=min(second,d);
    }
    float edge=(second-first)*.5;
    float flake=grain((loc+key*2.)*vec2(12,5));
    float grit=grain(p*98.);
    float dist=edge-.015-.025*flake;
    float bevel=smoothstep(0.,.09,dist);
    vec3 plate=mix(vec3(.31,.145,.088),vec3(.65,.38,.20),hash(key+6.).x);
    float splinter=grain((loc+key)*vec2(45.,5.));
    plate*=.67+.36*flake+.22*grit+.19*splinter;
    plate+=vec3(.075,.053,.027)*smoothstep(.70,.87,splinter)*bevel;
    float layer=fract(edge*28.+.48*flake);
    plate*=.86+.14*smoothstep(.05,.35+min(.3,fwidth(layer)),layer);
    plate+=vec3(.18,.11,.067)*(1.-bevel)*clamp(-loc.x+loc.y+.5,0.,1.);
    float slit=abs(loc.x+.095*sin(8.*loc.y+key.y)+.03*flake);
    plate*=1.-.4*(1.-smoothstep(.004,.017+fwidth(slit),slit))*smoothstep(.04,.40,loc.y+.16);
    vec3 fissure=vec3(.105,.068,.054)*(.75+.42*grit);
    vec3 col=mix(fissure,plate,smoothstep(-fwidth(dist),.022+fwidth(dist),dist));
    col*=.96+.10*cos(p.x*2.-.4);
    fragColor=vec4(col,1);
}
