// Cool vaulted central well. These are distant atmospheric shafts, not transparent geometry.
shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
void fragment(){
 vec2 uv=UV; float h=1.-uv.y;
 vec3 bottom=vec3(.0018,.005,.012), sky=vec3(.035,.107,.18);
 vec3 c=mix(bottom,sky,pow(h,1.08));
 float x=uv.x+.243*h; float light=0.;
 light+=.42*exp(-pow((x-.58)/.030,2.));
 light+=.65*exp(-pow((x-.69)/.046,2.));
 light+=.34*exp(-pow((x-.792)/.015,2.));
 light+=.12*exp(-pow((x-.85)/.04,2.));
 light+=.27*exp(-pow((x-.455)/.043,2.));
 light*=pow(h,.91)*smoothstep(.01,.47,h);
 c+=vec3(.39,.50,.45)*light;
 c+=vec3(.010,.036,.029)*exp(-pow((uv.x-.4)/.27,2.))*sin(h*2.77);
 c*=.93+.07*cos(uv.x*98.+uv.y*4.);
 vec2 p=uv*vec2(155.,86.); vec2 cell=floor(p);
 float seed=fract(sin(dot(cell,vec2(32.16,84.18)))*36871.);
 float speck=length(fract(p)-vec2(.23+.53*seed,.26+.60*fract(seed*8.14)));
 float mote=(1.-smoothstep(.012,.068,speck))*smoothstep(.74,1.,seed);
 c+=vec3(.37,.45,.37)*mote*(.05+light);
 if(OUTPUT_IS_SRGB){c=pow(c,vec3(1./2.2));}
 ALBEDO=c;
}
