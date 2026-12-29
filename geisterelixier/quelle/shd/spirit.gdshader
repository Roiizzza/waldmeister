shader_type spatial;
// Elementgeist: weich durchleuchtet (Fake-SSS), Fresnel-Rand, wippt im Vertex-Shader.
uniform vec3 base : source_color; uniform vec3 deep : source_color; uniform float sway = .05;
void vertex(){ float p = MODEL_MATRIX[3].x*2.3+MODEL_MATRIX[3].z*1.9; float k = VERTEX.y+.5; VERTEX.x += sin(TIME*7.+p)*sway*k*k; VERTEX.y *= 1.+.06*sin(TIME*9.+p); }
void fragment(){
  float eye = step(COLOR.r,.02); float wh = step(.98,COLOR.r)*step(.98,COLOR.g)*step(.98,COLOR.b);
  float f = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
  float up = NORMAL.y*.5+.5; vec3 c = mix(deep, base, clamp(up*.75+.35,0.,1.)); c = mix(c, mix(base,vec3(1.),.55), COLOR.g*.32*(1.-wh));
  ALBEDO = mix(mix(c*.8, vec3(.06,.03,.1), eye), vec3(1.), wh); ROUGHNESS=.4;
  EMISSION = (c*.3 + mix(base,vec3(1.),.3)*f*.35)*(1.-eye)*(1.-wh) + wh*vec3(.6);
}
void light(){ float w = clamp((dot(NORMAL,LIGHT)+.6)/1.6,0.,1.); DIFFUSE_LIGHT += w*w*ATTENUATION*LIGHT_COLOR/PI; }
