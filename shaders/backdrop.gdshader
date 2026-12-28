shader_type canvas_item;
// fundo do menu com uma janela arredondada por onde aparece o estádio ao vivo
uniform vec2 size = vec2(1080.0, 2316.0);
uniform vec4 hole = vec4(0.0);
uniform float radius = 66.0;
uniform float shade = 0.0;
uniform vec4 base : source_color = vec4(0.039, 0.071, 0.141, 1.0);
void fragment(){
 vec2 p=UV*size; float a=1.0;
 if(hole.z>1.0){
  vec2 q=abs(p-hole.xy-hole.zw*0.5)-hole.zw*0.5+radius;
  float d=length(max(q,0.0))+min(max(q.x,q.y),0.0)-radius;
  float y=(p.y-hole.y)/hole.w;
  a=max(smoothstep(-1.0,1.0,d), shade*smoothstep(0.30,0.80,y)*0.95);
 }
 COLOR=vec4(base.rgb,a);
}
