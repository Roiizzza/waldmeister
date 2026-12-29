shader_type spatial;
render_mode unshaded, fog_disabled;
// Abendhimmel hinter Bleiglas.
void fragment(){ vec2 u=vec2(UV.x,1.-UV.y); vec3 c=mix(vec3(1.,.62,.24),vec3(.36,.24,.62),smoothstep(.1,.95,u.y)); c=mix(c,vec3(1.,.9,.6),smoothstep(.26,.0,distance(u*vec2(1.,1.5),vec2(.42,.52)))*.95);
  vec2 g=abs(fract(vec2(u.x*4.+u.y*4.,u.x*4.-u.y*4.)+.5)-.5); float l=smoothstep(.03,.06,min(g.x,g.y)); vec2 id=floor(vec2(u.x*4.+u.y*4.,u.x*4.-u.y*4.)+.5); float t=fract(sin(dot(id,vec2(12.9,78.2)))*437.5);
  c*=.8+.45*t; ALBEDO=mix(vec3(.05,.03,.08),c*1.15,l); }
