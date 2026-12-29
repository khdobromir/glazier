shader_type spatial;
render_mode unshaded,cull_back;
uniform vec4 tint:source_color=vec4(.19,.28,.29,1.0);
uniform vec4 fillet:source_color=vec4(.7,.5,.21,1.0);
varying vec3 p;
varying vec3 model_p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;model_p=VERTEX;}
void fragment(){
 vec3 n=normalize(NORMAL),v=normalize(VIEW);float y=model_p.y+.5;
 float exposed=smoothstep(.03,.19,y)*(1.-smoothstep(.88,1.,y));
 float side=.3+.7*clamp(dot(n,normalize(vec3(-.6,.82,.39))),.0,1.);
 float scar=.5+.5*sin(p.x*3.1+p.y*.55+.67*sin(p.y*3.6));
 float edge=pow(1.-clamp(dot(v,n),0.,1.),2.);
 vec3 c=tint.rgb*(.18+.34*exposed)*(.79+.18*side+.06*scar);
 c+=fillet.rgb*.14*exp(-pow((y-.90)/.019,2.))*side;
 c+=fillet.rgb*.056*exp(-pow((y-.085)/.014,2.));
 ALBEDO=c+fillet.rgb*edge*.10;
}
