// Cast enamel and glass. One conditional-size, mipless opaque-scene copy, not a bloom pass.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, blend_mix;
uniform vec4 tint : source_color = vec4(.1,.55,.44,1.);
uniform sampler2D opaque_scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float chalk : hint_range(0,1) = .0;
uniform float heat : hint_range(0,2) = .0;
uniform float actor_rim : hint_range(0,1)=0.;
uniform vec2 fire_position=vec2(-200.,-200.);
uniform float accent : hint_range(0,1) = .25;
varying vec3 world_p;
varying float depth_mask;
void vertex() {
    world_p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    depth_mask = COLOR.a; // cast profile supplied by the actual model, not opacity
}
float streak(float x,float w){return exp(-x*x/(w*w));}
void fragment(){
    vec3 n=normalize(NORMAL),v=normalize(VIEW),r=reflect(-v,n);
    float face=clamp(dot(v,n),0.,1.), fr=pow(1.-face,2.1);
    float depth=clamp(.24+.64*depth_mask+.23*(1.-face),0.,1.);
    vec3 pale=pow(max(tint.rgb,vec3(.001)),vec3(.43));
    vec3 through=mix(vec3(.85),pale,depth*.84+.15);
    vec2 shift=n.xy*(.0012+.003*depth);
    vec2 tc=clamp(SCREEN_UV+shift,vec2(.002),vec2(.998));
    vec3 back=texture(opaque_scene,tc).rgb;
    // Large, nonuniform ribbons from the winding seam in each casting. Sparse bubbles,
    // a soft inner reflection and a hard front reflection are at different optical depths.
    vec2 g=world_p.xy+world_p.z*.32;
    float swirl=sin(g.y*3.1+sin(g.x*1.7+g.y*.85)*1.8)+.78*sin(g.x*2.7-g.y*.47+sin(g.y*.81));
    float cline=streak(swirl,.060)+.36*streak(swirl-.095,.036);
    float mottle=.48+.25*sin(g.x*2.2+g.y*3.7+.9*sin(g.y*4.))+.16*sin(g.x*6.6-g.y*3.5);
    vec2 cell=floor(g*7.9);
    float grain=fract(sin(dot(cell,vec2(12.9898,78.233)))*43758.5453);
    vec2 off=fract(g*7.9)-vec2(.21+.56*grain,.32+.44*fract(grain*17.));
    float bubble=(1.-smoothstep(.007,.026,abs(length(off)-.074)))*smoothstep(.77,1.,grain);
    bool pane=heat>.14;
    float sunny=pane?1.:0.;
    float key=clamp(dot(n,normalize(vec3(-.57,.79,.64)))*.5+.5,0.,1.);
    float warp=.012*sin(world_p.y*10.+world_p.x*5.)+.009*sin(world_p.y*18.-world_p.x*2.);
    float sky=smoothstep(-.2,.92,r.y);
    // Long conservatory portals reflected in the casting; no stochastic full-frame noise.
    float soft=streak(r.x*.80+r.y*.32+.31+warp,.23);
    float mull=streak(r.x*.9+r.y*.41+.35+warp,.035);
    float line=streak(r.y-r.x*.25-.75+warp,.036);
    float lip=streak(r.y+.35*r.x+.53+warp,.016);
    float fleck=pow(max(0.,dot(r,normalize(vec3(-.55,.65,.49)))),60.);
    float facet=pow(clamp(dot(n,normalize(vec3(-.48,.76,.35))),0.,1.),5.);
    float plane_rim=smoothstep(.70,.98,1.-face);
    float honey=pow(max(0.,dot(-n,normalize(vec3(.62,-.54,-.54)))),3.);
    vec3 deep=mix(tint.rgb*tint.rgb,tint.rgb,.22);
    vec3 base=back*through*(.29+.17*face);
    base+=mix(deep,tint.rgb,(.22+.62*key)*(.70+.40*mottle))*(.60+.49*honey);
    base+=tint.rgb*(.18+.63*sunny)*(.6+.65*mottle)+pale*(.012+.027*sky+.030*soft+.025*fr);
    base+=pale*(.075+.13*sunny)*cline*(.21+.84*key)+vec3(.69,.85,.82)*bubble*(.12+.14*key);
    base=mix(base,pale*(.25+.64*key),chalk*.60);
    float glint=(.19*mull+.25*line+.29*lip+.82*fleck)*(1.-.55*chalk);
    base+=vec3(.79,.94,.96)*glint+vec3(.98,.68,.26)*pow(fr,1.8)*(.10+.24*key);
    base*=mix(.72,1.19,mottle*.78+key*.22);
    base+=pale*facet*.18+vec3(.86,.95,1.)*pow(plane_rim,3.)*.36;
    base+=heat*(pale*.45+tint.rgb*.9);
    float edge_s=pow(clamp(1.-abs(dot(n,v)),0.,1.),2.3);
    float kside=smoothstep(-.4,.74,dot(n,normalize(vec3(-.72,.80,.36))));
    // The thin high shoulder and dark opposite edge are readable without colour.
    vec3 character=base*(.58+.52*kside);
    character+=vec3(.93,.90,.72)*(edge_s*(.075+.74*kside)+.29*pow(kside,3.)*facet);
    character+=pale*.13*streak(r.x*.75+r.y*.55+.42,.054);
    base=mix(base,character,actor_rim);
    vec2 warm_delta=world_p.xy-fire_position;
    float spill=exp(-dot(warm_delta, warm_delta)*1.6)*smoothstep(-2.,-.10,world_p.z);
    base+=vec3(.45,.136,.013)*spill*(.51+.65*max(n.y,0.));
    ALBEDO=max(base,vec3(0.));
    ALPHA=clamp(.85+.10*fr+.015*accent+.025*sunny,.5,.995);
}
