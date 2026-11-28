#version 300 es
// Overlapping, cupped rose petals spiralling into a furled centre. No optional uniforms.
precision highp float;
uniform vec2 uResolution;
out vec4 fragColor;
void main(){
    vec2 p=(2.*gl_FragCoord.xy-uResolution)/min(uResolution.x,uResolution.y);
    vec3 col=mix(vec3(.078,.105,.096),vec3(.19,.19,.14),exp(-1.9*dot(p,p)));
    // Successive petals overlap around an inward logarithmic spiral.
    for(int j=0;j<29;j++){
        float i=float(j), scale=.84*exp(-.080*i-.0010*i*i)*(1.+.075*sin(4.3*i));
        float angle=2.16*i+.36*sin(1.71*i)+.20*cos(.56*i);
        vec2 axis=vec2(cos(angle),sin(angle));
        vec2 point=p-vec2(.044,-.035)*(1.-scale);
        vec2 q=vec2(dot(point,vec2(axis.y,-axis.x)),dot(point,axis))/scale;
        float x=q.x+(.22+.14*sin(i))*q.y*q.y;
        float y=q.y-.43+.19*x*x+.065*sin(4.*x+i);
        float width=max(.38,.72+.20*y+.075*cos(2.2*i));
        vec2 e=vec2(x/width,y/(.49+.055*sin(1.4*i)));
        float r=length(e);
        float theta=atan(e.y,e.x+.00001);
        float lip=r-1.+.065*sin(theta*3.+i)+.034*cos(5.*theta+.8*i);
        float aa=.5*fwidth(lip)+.0001;
        float shade=clamp(.44+.45*e.y-.16*e.x+.12*axis.y,0.,1.);
        vec3 petal=mix(vec3(.27,.022,.065),vec3(.90,.25,.37),shade);
        float fold=sin(4.5*e.x+1.7*e.y+i);
        petal*=.93+.07*fold+.016*cos(37.*theta+i)*smoothstep(.35,.95,r);
        float roll=exp(-pow((lip+.064)/.070,2.))*smoothstep(-.55,.58,e.y+.3*e.x);
        float turn=lip+.11+.10*sin(theta*2.+i);
        float curled=smoothstep(.05,.84,sin(theta+.72*i));
        petal*=1.-.32*exp(-24.*abs(turn+.035))*curled;
        petal+=vec3(.26,.13,.12)*exp(-38.*abs(turn))*curled;
        petal=mix(petal,vec3(.98,.54,.59),roll*(.50+.24*cos(theta+i)));
        col*=1.-.24*exp(-12.*max(0.,lip))*smoothstep(-.1,.01,lip);
        col=mix(col,petal,1.-smoothstep(-aa,aa,lip));
    }
    fragColor=vec4(col,1);
}
