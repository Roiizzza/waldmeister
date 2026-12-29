shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform vec3 tint : source_color = vec3(.7,.85,1.);
void fragment(){ float f=pow(1.-abs(dot(NORMAL,VIEW)),2.); vec3 film=.5+.5*cos(6.28*(f+vec3(0.,.33,.67))+UV.x*20.);
  ALBEDO=tint; ROUGHNESS=.05; SPECULAR=.9; EMISSION=mix(tint,film,.35)*f*.7; ALPHA=.12+f*.6; }
