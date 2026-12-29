shader_type spatial;
render_mode unshaded,cull_front,depth_draw_opaque;
void vertex(){VERTEX+=NORMAL*.013;}
void fragment(){ALBEDO=vec3(.011,.018,.024);}
