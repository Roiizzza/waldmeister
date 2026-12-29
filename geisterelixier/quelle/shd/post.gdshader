shader_type canvas_item;
// Vignette und Magie-Unschärfe (radial), letztere nur bei Zeitumkehr und Sieg.
uniform sampler2D scr : hint_screen_texture, filter_linear; uniform float blur = 0.; uniform vec3 tint : source_color = vec3(1.);
void fragment(){ vec2 d=SCREEN_UV-.5; vec3 c=vec3(0.); for(int i=0;i<9;i++) c+=texture(scr,SCREEN_UV-d*float(i)*blur*.028).rgb; c/=9.; c=mix(c,c*tint*1.25,min(blur,1.)*.5); COLOR=vec4(c,1.); }
