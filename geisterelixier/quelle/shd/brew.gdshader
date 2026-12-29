shader_type spatial;
render_mode cull_disabled;
// Zaubersud mit gespiegeltem Fensterlicht.
uniform vec3 tint : source_color = vec3(.5,.2,1.); uniform float heat = 0.;
varying vec2 q;
void vertex(){ q = VERTEX.xz; }
void fragment(){ float r=length(q); float a=atan(q.y,q.x);
  float s=sin(a*3.+r*9.-TIME*2.4)+sin(a*5.-r*6.+TIME*1.3)*.6; vec3 p=.5+.5*cos(vec3(0.,2.1,4.2)+a+TIME*.35+r*3.);
  vec3 c=mix(tint,p,.42)*(.55+.32*s);
  vec2 w=q+vec2(sin(q.y*9.+TIME*2.),0.)*.05; float win=smoothstep(.2,.12,abs(w.x+.1))*smoothstep(.55,.2,abs(w.y+.25));
  ALBEDO=c; EMISSION=c*(.8+heat)+vec3(1.,.78,.45)*win*.45+smoothstep(.8,1.,r)*tint*.5; ROUGHNESS=.1; }
