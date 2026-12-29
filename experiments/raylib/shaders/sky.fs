#version 330
// Atmospheric field behind every mesh; no baked image or reference texture.
uniform vec2 viewport;
uniform float time;
uniform float cameraX;
out vec4 finalColor;
float band(float x,float w){return exp(-x*x/(w*w));}
void main() {
    vec2 uv=gl_FragCoord.xy/viewport;
    vec2 q=(uv-vec2(.5,0))*vec2(20,11.25)+vec2(cameraX*.19,0);
    float h=uv.y, s=q.x-.32*q.y;
    vec3 col=mix(vec3(.016,.047,.09),vec3(.042,.201,.292),smoothstep(.0,.9,h));
    float haze=exp(-dot((q-vec2(0,7))*vec2(.12,.2),(q-vec2(0,7))*vec2(.12,.2)));
    col+=vec3(.085,.19,.20)*haze;
    float shafts=band(s+2.9,.55)+.65*band(s+4.0,.2)+.55*band(s-2.8,.72)+.28*band(s-1.6,.15)
               +.30*band(s+8.,1.4);
    col+=vec3(.14,.25,.23)*shafts*(.3+.7*h)*smoothstep(1.0,3.8,q.y);
    // Airborne light flecks are sparse and much weaker than the actors.
    vec2 cell=vec2(q.x*4.8+.06*time,q.y*4.8+.035*time);
    vec2 id=floor(cell);
    float seed=fract(sin(dot(id,vec2(18.43,43.58)))*4517.41);
    vec2 d=fract(cell)-vec2(.12+.75*seed,.12+.75*fract(seed*53.34));
    float mote=step(.987,seed)*exp(-dot(d,d)*420.)*smoothstep(.2,.8,h);
    col+=vec3(.18,.24,.21)*mote;
    vec2 c=q-vec2(0,9.1);
    float aura=exp(-dot(c,c)*.14);
    col+=vec3(.045,.11,.12)*aura;
    finalColor=vec4(col,1);
}
