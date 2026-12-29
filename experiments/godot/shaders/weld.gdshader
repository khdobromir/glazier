shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform float charge : hint_range(0,1)=0.;
void fragment(){
 vec2 d=(UV-.5)*2.;
 float pool=exp(-dot(d,d)*6.);
 float dot_ember=exp(-dot(d*vec2(.55,4.),d*vec2(.55,4.))*9.);
 ALBEDO=mix(vec3(.94,.27,.014),vec3(1.,.89,.51),dot_ember);
 ALPHA=(.20*pool+.8*dot_ember)*charge;
}
