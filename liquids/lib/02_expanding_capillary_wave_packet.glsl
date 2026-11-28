#version 300 es
// A dispersing packet of short capillary waves viewed across a shallow pool.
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


vec3 samplePool(vec2 p,float pixel) {
    vec2 q=vec2(p.x,(p.y+.04)*1.54);
    float r=max(length(q),.0001);
    float travel=fract(.40+.085*uTime);
    float ring=.035+1.46*travel;
    float offset=r-ring;
    float envelope=smoothstep(0.0,.10,travel)*(1.0-smoothstep(.85,1.0,travel))*exp(-offset*offset/.022);
    float phase=98.0*offset+97.0*offset*offset+1.8*uTime;
    float frequency=98.0+194.0*offset;
    float aa=1.0-smoothstep(.8,3.1,(pixel*dot(abs(q/r),vec2(1.0,1.54)))*abs(frequency));
    float slope=.008*aa*envelope*(frequency*cos(phase)-2.0*offset/.022*sin(phase));
    vec2 small=vec2(.028*sin(q.y*11.0+q.x*3.0),.023*cos(q.x*9.0-q.y));
    vec3 n=normalize(vec3(-slope*q/r+small,1.0));
    vec3 view=normalize(vec3(.0,-.8,1.25));
    vec3 ray=reflect(-view,n);
    float sky=smoothstep(-.17,.88,ray.z);
    vec3 col=mix(vec3(.023,.109,.146),vec3(.22,.54,.57),sky);
    // Reflected strips of light bend and break across successive crests.
    float strip=exp(-pow(abs(ray.x+.36*ray.y+.14)/.115,2.0));
    col+=vec3(.49,.52,.43)*strip*(.43+.57*smoothstep(-.3,.7,ray.y));
    col+=vec3(.035,.06,.047)*(grain(q*3.5)-.5);
    col*=.96-.12*min(length(p)*.66,1.0);

    return col;
}
void main() {
    float pixel=2.0/max(1.0,min(uResolution.x,uResolution.y));
    vec2 p=(gl_FragCoord.xy-.5*uResolution)*pixel;
    // Average reflected highlights over the pixel as the carrier waves compress.
    vec3 col=vec3(0);
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
        col+=samplePool(p+vec2(i,j)*(pixel/3.0),pixel)/9.0;
    }
    fragColor=vec4(clamp(col,0.0,1.0),1.0);
}
