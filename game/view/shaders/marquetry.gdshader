shader_type spatial;
render_mode unshaded,cull_disabled;
// Architectural vitreous stones, wholly opaque in the rear. Vertex alpha is cut depth;
// x/y are the glassmaker's parameters, not generic world noise.
uniform vec4 jewel : source_color=vec4(.13,.41,.42,1.);
uniform vec4 glow_tint : source_color=vec4(.98,.65,.23,1.);
uniform vec2 fire_position=vec2(-200.,-200.);
varying vec3 p;
varying vec4 cast;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;cast=COLOR;}
float stripe(float v,float width){return exp(-v*v/(width*width));}
void fragment(){
 vec3 n=normalize(NORMAL),v=normalize(VIEW),r=reflect(-v,n);
 float edge=pow(clamp(1.-cast.a,0.,1.),1.3);
 vec2 f=UV;
 float fan=sin(f.y*4.9+f.x*1.1+sin(f.x*6.2-p.x*.12)*.77);
 float inclusions=(.40+.21*cos(f.x*11.+f.y*2.+fan)+.14*sin(f.y*9.4-f.x*3.4));
 float facing=max(0.,dot(n,normalize(vec3(-.57,.79,.43))));
 float aperture=stripe(r.x+.58*r.y+.31+fan*.019,.038);
 float ledge=stripe(r.y-.67-r.x*.22,.029)+.39*stripe(r.x+.64*r.y+.400,.014);
 float knot=.15*sin(f.y*3.42+p.x*.33);
 float refracted=stripe(f.x+.72*f.y-.77+knot,.083);
 float vein=stripe(f.x+f.y*.22-.76+.16*sin(f.y*4.8+p.x*.64),.018);
 float foot=stripe(f.x-.40*f.y-.26+.10*cos(f.y*4.+p.x*.59),.028);
 float cap=smoothstep(.33,1.,f.y)*(.24+.76*facing);
 vec3 core=mix(jewel.rgb*jewel.rgb,jewel.rgb,.21+.79*(.16+.42*inclusions+.37*refracted));
 core*=.30+.54*facing+.34*cap;
 vec3 c=core+pow(max(jewel.rgb,vec3(.001)),vec3(.62))*(.15*refracted+.055*inclusions);
 c+=vec3(.72,.93,.97)*aperture*(.13+.34*edge)+glow_tint.rgb*ledge*(.22+.66*edge);
 c+=mix(glow_tint.rgb,vec3(.49,.70,.65),.37)*edge*(.025+.32*cap);
 c*=.81+.19*smoothstep(.01,.20,f.y);
 c+=pow(jewel.rgb,vec3(.50))*(.11*vein+.055*foot)*(.30+.70*f.y);
 vec2 d=p.xy-fire_position;
 c+=vec3(.33,.10,.01)*exp(-dot(d,d)*1.12)*(.24+.76*f.y);
 ALBEDO=c;
}
