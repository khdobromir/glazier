// Non-refracting bronze and mullions are deliberately darker, with a different highlight shape.
shader_type spatial;
render_mode cull_back,unshaded;
uniform vec4 tint : source_color = vec4(.4,.28,.13,1.);
uniform float patina : hint_range(0,1) = .0;
uniform float actor_rim:hint_range(0,1)=0.;
uniform float heat : hint_range(0,2) = .0;
varying vec3 world_p;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec3 n=normalize(NORMAL), v=normalize(VIEW), r=reflect(-v,n);
 float l=max(0.,dot(n,normalize(vec3(-.52,.88,.57))));
 float fr=pow(1.-max(0.,dot(n,v)),2.);
 float ribbon=exp(-pow((r.x*.75+r.y*.28+.26)/.095,2.));
 float top=exp(-pow((r.y-.78-r.x*.10)/.06,2.));
 float mark=.97+.03*sin(world_p.x*31.+world_p.y*23.);
 ALBEDO=mark*(tint.rgb*(.25+.94*l+.16*fr)+sqrt(tint.rgb)*(.13*ribbon+.23*top+.19*fr)*(1.-patina));
 float h=world_p.y;
    if(patina>.8){
      float shafts=exp(-pow((world_p.x-.46*h+2.7)/1.95,2.))+.4*exp(-pow((world_p.x-.44*h-2.8)/.76,2.));
      vec3 cold=mix(vec3(.002,.011,.024),vec3(.013,.052,.059),smoothstep(.2,7.,h));
      ALBEDO=mix(cold,tint.rgb,.18+.18*l)+vec3(.010,.036,.038)*shafts*(.65+l);
    }
    ALBEDO+=vec3(.87,.86,.69)*fr*actor_rim*(.10+.47*l);
    ALBEDO+=heat*(sqrt(tint.rgb)*.55+tint.rgb*.8);
}
