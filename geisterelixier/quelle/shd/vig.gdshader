shader_type canvas_item;
void fragment(){ vec2 d=UV-.5; COLOR=vec4(.05,.02,.1,smoothstep(.38,.78,length(d*vec2(1.,.95)))*.34); }
