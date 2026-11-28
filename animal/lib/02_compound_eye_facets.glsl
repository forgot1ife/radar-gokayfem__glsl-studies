#version 300 es
// Domed ommatidial lenses on a curved compound eye. No optional uniforms.
precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
const float ROOT3=1.73205081;
void main(){
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
    vec2 e=vec2(.96*p.x+.28*p.y,-.28*p.x+.96*p.y)/vec2(.72,.91);
    float r=length(e), z=sqrt(max(.00001,1.-dot(e,e)));
    // Stereographic chart foreshortens the lens lattice at the silhouette.
    float density=18.;
    vec2 chart=e/(1.+z)*density;
    vec2 period=vec2(1.,ROOT3);
    vec2 v0=mod(chart+.5*period,period)-.5*period;
    vec2 v1=mod(chart,period)-.5*period;
    vec2 v=dot(v0,v0)<dot(v1,v1)?v0:v1;
    vec2 center=(chart-v)/density;
    float k=dot(center,center);
    vec3 normal=vec3(2.*center,1.-k)/(1.+k);
    vec3 tangent=normalize(vec3(1.-2.*center.x*center.x/(1.+k),
                                -2.*center.x*center.y/(1.+k),-normal.x));
    vec3 bitangent=cross(normal,tangent);
    vec3 lens=normalize(normal+.95*(tangent*v.x+bitangent*v.y));
    vec2 av=abs(v);
    float edge=.5-max(av.x,dot(av,vec2(.5,.5*ROOT3)));
    float seam=smoothstep(.005,.046+fwidth(edge)*.65,edge);
    float phase=fract(sin(dot(round((chart-v)*vec2(2.,2./ROOT3)),vec2(73.1,19.4)))*9534.);
    vec3 light=normalize(vec3(-.53,.62,.68)), halfDir=normalize(light+vec3(0,0,1));
    float sheen=clamp(.25+.57*normal.x+.34*normal.z+.16*phase,0.,1.);
    vec3 shell=mix(vec3(.10,.26,.28),vec3(.48,.24,.116),sheen);
    shell=mix(shell,vec3(.42,.47,.21),.45*exp(-14.*pow(sheen-.42,2.)));
    // A cluster of ommatidia directed towards the viewer absorbs more light.
    float axial=length(normal.xy-vec2(.13,-.07));
    shell*=1.-.49*exp(-20.*axial*axial);
    shell*=.42+.67*max(dot(lens,light),0.);
    shell+=vec3(.64,.74,.67)*pow(max(0.,dot(lens,halfDir)),48.);
    shell+=vec3(.12,.105,.062)*exp(-40.*abs(edge-.064))*(.5+.5*phase);
    vec3 eye=mix(vec3(.067,.079,.062),shell,seam);
    vec3 bg=mix(vec3(.052,.084,.081),vec3(.19,.19,.135),exp(-1.4*dot(p,p)));
    float aa=fwidth(r)+.0001;
    fragColor=vec4(mix(eye,bg,smoothstep(1.-aa,1.+aa,r)),1);
}
