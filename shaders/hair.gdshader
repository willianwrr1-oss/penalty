shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/athlete_marks.gdshaderinc"
#include "res://shaders/bones.gdshaderinc"
// cabelo crespo em camadas: cada camada mantém só os fios que chegam à sua altura
uniform float hair_length = 0.02;
varying vec3 r;
varying float layer;
float h(vec3 p){ return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453); }
void vertex(){ r=vec3(UV.x,UV.y,UV2.x); layer=UV2.y; VERTEX+=NORMAL*hair_length*UV2.y; skin_vertex(CUSTOM0,CUSTOM1,VERTEX,NORMAL); }
void fragment(){
 float fib=h(floor(r*30.0)); vec3 q=fract(r*30.0)-0.5;
 float fade=smoothstep(EYE_Y+0.52,EYE_Y+0.95,r.y+max(0.0,HEAD_Z-r.z)*0.35);
 ALBEDO=vec3(0.030,0.020,0.014)*(0.35+layer*1.5); ROUGHNESS=0.7; SPECULAR=0.15;
 float top=(0.25+0.75*fib)*(0.35+0.65*fade)*(1.15-dot(q,q)*1.3);
 ALPHA=smoothstep(0.0,0.10,top-layer); // camadas vão de dentro para fora, então a mistura sai na ordem certa
}
