#version 330
// Cast glass is authored bulk + rounded lip. The two depth cohorts sample an
// earlier color buffer, never the active draw attachment. Sorting handles
// overlapping panes; close crossing surfaces still have order limitations.
in vec3 P;
in vec3 N;
in vec4 pigment;
uniform vec3 tint;
uniform vec4 optics; // metalness, roughness, emission, material family
uniform vec2 viewport;
uniform float time;
uniform vec3 torch;
uniform sampler2D texture0;
out vec4 finalColor;
float sq(float x){return x*x;}
float strip(float x,float width){return exp(-sq(x/width));}
float h21(vec2 a){vec3 p=fract(vec3(a.xyx)*.1031);p+=dot(p,p.yzx+33.33);return fract((p.x+p.y)*p.z);}
float field(vec2 p){vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);return mix(mix(h21(i),h21(i+vec2(1,0)),f.x),mix(h21(i+vec2(0,1)),h21(i+1.),f.x),f.y);}
void main(){
    vec3 n=normalize(N); if(!gl_FrontFacing)n=-n;
    vec2 uv=gl_FragCoord.xy/viewport;
    if(optics.w<.5) {
        float key=clamp((dot(n,normalize(vec3(-.44,.78,.62)))+.35)/1.35,0.,1.);
        float air=clamp((-P.z-1.8)*.047,0.,.68);
        finalColor=vec4(mix(tint*(.37+.65*key),vec3(.072,.194,.23),air),1.);
        return;
    }
    vec2 craft=P.xy+P.zy*vec2(.31,.17);
    float wave=field(craft*2.7), pits=field(craft*19.);
    float windowGlow=exp(-dot((P.xy-vec2(0,9.12))*.47,(P.xy-vec2(0,9.12))*.47));
    if(optics.w>1.5 && optics.w<2.5) n=normalize(n+vec3((wave-.5)*.24+(pits-.5)*.061,(field(craft*3.1+8.8)-.5)*.19,0));
    vec3 v=vec3(0,0,1), l=normalize(vec3(-.44,.78,.62));
    vec3 h=normalize(l+v), r=reflect(-v,n);
    float nv=abs(n.z), nl=max(dot(n,l),0.), rim=pow(1.-nv,2.4);
    float metal=optics.x, rough=clamp(optics.y,.05,1.), emit=optics.z, type=optics.w;
    float t=clamp(pigment.a,.08,1.);vec3 c=tint*pigment.rgb;
    float sunHoney=smoothstep(.22,.62,c.r-c.b)*smoothstep(.07,.22,c.g-c.b);
    c=mix(c,vec3(c.r,.76*c.g,.50*c.b),sunHoney*.59);
    
    float key=clamp((dot(n,l)+.35)/1.35,0.,1.);
    float contact=exp(-sq((P.x+5.4)/.55)-sq((P.y-3.02)/.13))
                +exp(-sq((P.x-6.2)/1.18)-sq((P.y-3.03)/.16));
    float warm=exp(-dot((P-torch)*vec3(1.2,1.2,1.3),(P-torch)*vec3(1.2,1.2,1.3))*.94);
    vec3 farColour=vec3(.072,.194,.23);
    float fog=clamp((-P.z-1.8)*.047,0.,.68);
    float sheen=pow(max(dot(n,h),0.),mix(135.,18.,rough));
    // Long broken reflections from the hall's mullions and zenith window.
    float softbox=strip(dot(r,normalize(vec3(.78,.28,.52)))-.33,.034+rough*.13)
                 *smoothstep(-.4,.15,r.y);
    float seam=strip(r.y+.14*r.x-.37,.024+rough*.05)*(.45+.55*max(0.,r.x));
    float narrow=strip(dot(r,normalize(vec3(-.20,.95,-.22)))-.03,.024)*(.5+.5*nl);
    float luster=(softbox*.64+seam*.45+narrow*.21)*(1.-rough*.82);
    vec3 gold=vec3(1,.70,.34), cold=vec3(.71,.91,1.);
    vec3 reflected=luster*mix(cold,gold,.34+.21*nl)+sheen*vec3(1.0,.91,.72)*.90;
    vec3 col; float alpha=1.;
    if(type<.5){ // distant stone, steel patina, silhouettes
        col=c*(.37+.65*key)+.085*reflected;
    }else if(type<1.5){ // lead and polished brass: non-transmitting
        col=c*(.27+.79*key)+reflected*mix(vec3(.59),sqrt(max(c,vec3(0.))),metal)*.91
            +gold*rim*.22;
    }else if(type<2.5){ // transparent and cathedral glass
        vec2 shift=vec2(n.x,n.y)*mix(.0007,.008,t)*(1.+rim)*vec2(.5625,1);
        vec2 safe=clamp(uv+shift,vec2(.0009),vec2(.9991));
        vec3 behind=texture(texture0,safe).rgb;
        float core=(.29+.48*t+.16*rim); // absorption rises with optical path
        vec3 transmission=behind*mix(vec3(1),c*.90+.06,core);
        float wax=smoothstep(.04,.57,abs(c.r-c.b));
        vec3 body=c*(.30+.68*key+.24*rim+.13*t);
        // Returning stored light brightens only the actual stained window.
        body+=c*(.30+.67*windowGlow)*windowGlow + c*emit*(1.00+.4*windowGlow);
        body+=c*.18*field(craft*6.8+wave*2.1);
        body+=vec3(.11,.075,.015)*wax*windowGlow;
        float rolledEdge=pow(abs(dot(n,normalize(vec3(-.66,.47,.59)))),4.5)*(1.-nv*.43);
        col=transmission*.58+body+reflected*(.85+.68*rim)+rolledEdge*mix(cold,c,.25)*.52;
        // A sparse scatter of encapsulated seed bubbles, not surface noise.
        vec2 g=craft*13.4, id=floor(g), q=fract(g)-vec2(.18+.64*h21(id+1.),.18+.64*h21(id+2.));
        float rad=length(q*vec2(.78,1.)), seed=h21(id);
        float bubble=step(.93,seed)*strip(rad-(.062+.08*seed),.023)*smoothstep(-.1,.12,-q.y+.10);
        col+=bubble*(cold*.36+vec3(.22,.15,.035)*windowGlow);
        // Local sky band reflected at the load-bearing top of each footway.
        float lip=strip(P.y-2.91,.068)*smoothstep(2.42,2.7,abs(P.x))*step(-.65,P.z);
        col+=lip*(.16+.30*wave)*mix(cold,gold,.42);
        col+=vec3(.98,.70,.31)*rim*.13;
        alpha=clamp(.72+.13*t+.09*rim+.06*windowGlow,0.,.96);
    }else if(type<3.5){ // opal: waxy layered interior without defined background refraction
        col=c*(.46+.47*key)+.37*reflected+vec3(.22,.19,.12)*rim;
    }else{ // embedded fire, seam or vein; source emission is local
        float fire=clamp(emit,0.,2.);col=c*(.78+.22*key+.09*fire)+mix(c,vec3(1.),.24)*(.14+.27*nv);
        if(c.r>.8&&c.g>.3)col+=vec3(.06,.029,.0)*sin(9.*time+4.*P.y);
    }
    float glint=strip(P.y-2.94+.006*sin(P.x*5.),.029)*smoothstep(2.45,3.0,abs(P.x))*step(-.8,P.z);
    col+=glint*(.27+.21*wave)*vec3(.9,.91,.86);
    float weld=smoothstep(3.91,4.05,time)*(1.-smoothstep(5.06,5.25,time));
    col+=vec3(1.,.49,.12)*weld*.57*exp(-dot((P-vec3(2.54,3.12,.27))*vec3(1.7,2.9,1.),(P-vec3(2.54,3.12,.27))*vec3(1.7,2.9,1.)));
    col*=1.-.33*clamp(contact,0.,1.)*float(P.z<.3);
    col+=warm*gold*(.14+.27*nl);
    col=mix(col,farColour,fog);
    // Shoulder catches and diffuse colors remain distinguishable in grayscale.
    finalColor=vec4(clamp(col,0.,1.),alpha);
}
