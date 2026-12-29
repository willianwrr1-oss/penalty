shader_type spatial;
render_mode cull_disabled;
varying float k;
uniform float snow = 0.0;
uniform float wet = 0.0;
uniform float light = 1.0;
varying vec3 wp;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; k=UV.y;
 VERTEX.x+=sin(TIME*1.6+wp.x*3.0+wp.z*2.0)*0.006*(1.0-UV.y); NORMAL=vec3(0,1,0); }
void fragment(){ float stripe=step(0.5,fract(wp.z/5.0));
 NORMAL=(VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz;
 ALBEDO=mix(vec3(0.036,0.105,0.018),vec3(0.058,0.155,0.028),stripe)*(1.15-k*0.35)*light*(1.0-wet*0.25); ALBEDO=mix(ALBEDO,vec3(0.38,0.41,0.46),snow*(1.0-k)*0.75); ROUGHNESS=mix(0.8,0.45,wet); SPECULAR=0.2+wet*0.3; }
