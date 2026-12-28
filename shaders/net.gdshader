shader_type spatial;
render_mode cull_disabled, unshaded;
uniform vec3 hit=vec3(0.0);
uniform float amount=0.0;
uniform vec2 size=vec2(7.32,2.44);
void vertex(){ vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 float f=amount*exp(-dot(w.xy-hit.xy,w.xy-hit.xy)*1.6); VERTEX+=NORMAL*0.0; VERTEX.z-=f*step(w.z,-1.0); }
void fragment(){ vec2 g=abs(fract(UV*size/0.12)-0.5)*2.0; float l=max(g.x,g.y);
 float a=smoothstep(0.82,0.93,l); if(a<0.05) discard; ALBEDO=vec3(0.82); ALPHA=a*0.7; }
