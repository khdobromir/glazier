shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix;
void fragment(){
 vec2 d=(UV-.5)*2.;
 float s=exp(-dot(d,d)*2.8)*smoothstep(1.,.84,length(d));
 ALBEDO=vec3(.011,.012,.014);ALPHA=clamp(s*.60,0.,.62);
}
