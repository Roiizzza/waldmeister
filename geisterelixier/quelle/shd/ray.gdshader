shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.,.72,.38); uniform float power = .2;
void fragment(){ float e=smoothstep(0.,.35,UV.x)*smoothstep(1.,.65,UV.x)*(1.-UV.y)*smoothstep(0.,.08,UV.y); float b=.65+.35*sin(UV.x*17.+TIME*.35)*sin(UV.x*7.-TIME*.22);
  ALBEDO=tint*e*b*power; }
