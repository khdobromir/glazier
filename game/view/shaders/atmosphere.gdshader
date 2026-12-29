// Cool vaulted central well. These are distant atmospheric shafts, not transparent geometry.
shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform vec4 low:source_color=vec4(.02,.07,.10,1.);
uniform vec4 high:source_color=vec4(.2,.48,.56,1.);
uniform vec4 shaft:source_color=vec4(.65,.79,.69,1.);
uniform float offset=0.;
uniform sampler2D horizon_atlas : source_color, repeat_disable, filter_linear_mipmap;
uniform vec2 panel=vec2(0.);
uniform float window_shift=0.;
void fragment(){
 vec2 uv=UV; float h=1.-uv.y;
 vec3 bottom=low.rgb, sky=high.rgb;
 vec3 c=mix(bottom,sky,pow(h,1.08));
 float x=uv.x+.243*h+offset; float light=0.;
 light+=.42*exp(-pow((x-.58)/.030,2.));
 light+=.65*exp(-pow((x-.69)/.046,2.));
 light+=.34*exp(-pow((x-.792)/.015,2.));
 light+=.12*exp(-pow((x-.85)/.04,2.));
 light+=.27*exp(-pow((x-.455)/.043,2.));
 light*=pow(h,.91)*smoothstep(.01,.47,h);
 c+=shaft.rgb*light*.71;
 c+=vec3(.010,.036,.029)*exp(-pow((uv.x-.4)/.27,2.))*sin(h*2.77);
 c*=.93+.07*cos(uv.x*98.+uv.y*4.);
 vec2 p=uv*vec2(155.,86.); vec2 cell=floor(p);
 float seed=fract(sin(dot(cell,vec2(32.16,84.18)))*36871.);
 float speck=length(fract(p)-vec2(.23+.53*seed,.26+.60*fract(seed*8.14)));
 float mote=(1.-smoothstep(.012,.068,speck))*smoothstep(.74,1.,seed);
 c+=vec3(.37,.45,.37)*mote*(.05+light);
 // One genuinely distant, independently commissioned matte, never a playable surface.
 vec2 q=clamp((uv-.5)*vec2(1.71,1.65)+vec2(.5+window_shift,.50),vec2(.005),vec2(.995));
 vec3 paint=texture(horizon_atlas,(panel+q)/vec2(2.,3.)).rgb;
 float luma=dot(paint,vec3(.2126,.7152,.0722));
 vec3 carved=mix(paint,vec3(luma)*vec3(.88,1.0,1.02),.19);
 float aperture=.47+.42*smoothstep(.34,.95,h);
 float well=1.-.33*exp(-pow((h-.37)/.21,2.));
 vec3 archive=carved*aperture*well;
 archive=mix(archive,low.rgb*.58,.18);
 c=archive*.82+c*.12+shaft.rgb*light*.075;
 if(OUTPUT_IS_SRGB){c=pow(c,vec3(1./2.2));}
 ALBEDO=c;
}
