#version 300 es
// Pendant icicles with annular growth ribs and translucent cores.
// uResolution is the viewport size in pixels. No optional uniforms.
precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;

float hash(vec2 p) {
    vec3 q = fract(p.xyx * vec3(.1031,.11369,.13787));
    q += dot(q,q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
vec2 sceneCoord() {
    return (2.0*gl_FragCoord.xy-uResolution)/max(1.0,min(uResolution.x,uResolution.y));
}

float square(float x) { return x*x; }

void main() {
    vec2 p = sceneCoord();
    float aa = fwidth(p.x)*1.3;
    float mist = noise2(p*2.0)+.35*noise2(p*5.0);
    vec3 color = mix(vec3(.095,.15,.21),vec3(.47,.56,.59),mist*.74);
    for(int j=-2;j<=2;j++) {
        float id = floor(p.x/.46)+float(j);
        float s = hash(vec2(id,7));
        float x = id*.46+.17*sin(id*7.8);
        float top = .90+.07*sin(id*3.5);
        float len = .53+1.27*hash(vec2(id,3));
        float t = clamp((top-p.y)/len,0.0,1.0);
        float axis = x+.068*t*sin(id+2.0*t);
        float rib = sin(t*(64.0+16.0*s)+1.4*sin(t*11.0)+s*21.0);
        float width = (.090+.093*s)*pow(1.0-t,.61)*(1.0+.052*rib*(.4+.6*t))+.002;
        width += .045*exp(-17.0*t);
        float u = (p.x-axis)/width;
        float edge = max(abs(p.x-axis)-width,max(p.y-top,top-len-p.y));
        float normalZ = sqrt(max(0.0,1.0-u*u));
        vec3 ice = mix(vec3(.20,.35,.42),vec3(.62,.78,.80),normalZ);
        ice += .042*(noise2(vec2(u*17.0,t*3.0))-.5);
        ice += .058*rib*(1.0-t)+.09*sin(8.0*u+1.6*sin(t*9.0));
        ice += .52*exp(-square((u+.66+.075*rib)*10.0));
        ice += .23*smoothstep(.82,1.0,abs(u));
        color = mix(color,ice,1.0-smoothstep(-aa,aa,edge));
    }
    float shelf = .82+.052*noise2(vec2(p.x*12.0,1))+.025*sin(13.0*p.x);
    vec3 lip = mix(vec3(.47,.62,.66),vec3(.89,.93,.91),smoothstep(0.0,.09,p.y-shelf));
    fragColor = vec4(mix(color,lip, smoothstep(-aa,aa,p.y-shelf)),1);
}
