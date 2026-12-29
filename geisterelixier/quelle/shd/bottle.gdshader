shader_type spatial;
// Glasflasche in einem Durchgang: Fresnel-Rand, schillernder Film, Flüssigkeit mit Wellen und Funkeln.
uniform vec3 base[6] : source_color;
uniform vec3 deep[6] : source_color;
uniform float top = .5;
uniform float glow = .34;
varying flat vec4 cd;
varying vec3 lp; varying float ph;
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7)))*43758.5453); }
void vertex(){ lp = VERTEX; cd = INSTANCE_CUSTOM; ph = MODEL_MATRIX[3].x*1.7 + MODEL_MATRIX[3].z; }
void fragment(){
  int el = int(cd.x+.5); vec3 bs = base[el]; vec3 dp = deep[el]; float fill = cd.y; float mist = 1.-step(.5,abs(cd.z-1.)); float ice = step(1.5,cd.z); float hot = cd.w;
  float glass = step(.9, COLOR.b) * step(COLOR.r, .1);
  if (glass < .5) {
    ALBEDO = COLOR.rgb; ROUGHNESS = .55; 
    EMISSION = COLOR.rgb*.12 + vec3(.3,.8,1.)*ice*.12 + bs*hot*.3;
  } else {
    float f = pow(1.0 - clamp(dot(NORMAL, VIEW),0.,1.), 2.2);
    float wave = sin(lp.x*9. + TIME*2.2 + ph)*.012 + sin(lp.z*7. - TIME*1.7)*.012;
    float lvl = fill*top + wave*step(.02, fill);
    float liq = 1.0 - smoothstep(lvl-.012, lvl+.012, lp.y);
    float line = smoothstep(.045,.0,abs(lp.y-lvl))*step(.03,fill);
    float swirl = sin(lp.x*7.+sin(lp.y*9.+TIME*1.1+ph)*1.6)*.5+.5;
    vec3 l = mix(dp, bs, clamp(lp.y/max(lvl,.05)*.75+swirl*.28,0.,1.));
    vec2 g = floor(vec2(atan(lp.z,lp.x)*7., lp.y*24. - TIME*1.4));
    float sp = step(.955, h(g)) * liq;
    vec3 emptyc = mix(vec3(.17,.13,.27), bs, .42);
    vec3 film = .5+.5*cos(6.28*(f*1.1+vec3(0.,.33,.67))+lp.y*4.);
    vec3 col = mix(emptyc, l, liq) + line*bs*.5;
    col = mix(col, vec3(.35,.36,.44)+.12*sin(lp.y*14.+TIME+ph+lp.x*6.), mist*.93);
    col = mix(col, vec3(.5,.78,.95), ice*(.5+.3*f));
    ALBEDO = col*.85; ROUGHNESS = mix(.12,.35,ice); SPECULAR = .6;
    vec3 rim = mix(bs, vec3(1.), .55)*f*.5 + film*f*.2;
    EMISSION = col*glow*liq*(1.-mist) + rim + sp*vec3(1.)*.55*(1.-mist) + bs*hot*(.25+.2*sin(TIME*9.));
  }
}
