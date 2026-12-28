shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
// rede: malha desenhada por ponto e balanço calculado no vértice (mesma conta de push() em scripts/net.gd)
uniform vec2 size = vec2(7.44, 2.5);   // tamanho do painel em metros
uniform vec3 outward = vec3(0.0, 0.0, -1.0);
uniform vec3 hit = vec3(0.0);
uniform float since = 100.0;           // segundos desde o toque da bola
uniform float force = 0.0;
uniform float gain = 1.0;              // 1 no painel atingido, menor nos vizinhos
uniform float amp = 0.5;
uniform float freq = 1.7;
uniform float damping = 2.0;
uniform float spread = 0.7;
uniform float ripple = 0.25;
uniform float ripple_speed = 7.0;
uniform float sag = 0.03;
uniform float breeze = 0.012;
uniform int pattern = 0;               // 0 quadrada, 1 hexagonal, 2 losango
uniform float cell = 0.12;
uniform float thread = 0.011;
uniform vec4 color_a : source_color = vec4(0.86, 0.87, 0.9, 1.0);
uniform vec4 color_b : source_color = vec4(0.86, 0.87, 0.9, 1.0);
const float RISE = 0.09;
float swing(float t){
 if(t<RISE) return sin(1.5707963*t/RISE);
 float k=t-RISE; return cos(6.2831853*freq*k)*exp(-damping*k);
}
varying float push;
void vertex(){
 float m=pow(max(sin(3.14159265*UV.x)*sin(3.14159265*UV.y),0.0),0.45);   // presa nas bordas
 vec3 d=VERTEX-hit; float r=length(d);
 float bell=exp(-r*r/(2.0*spread*spread));
 float s=swing(since);
 float wave=ripple*sin(ripple_speed*2.2*since-r*4.5)*exp(-damping*0.8*since)*smoothstep(0.0,0.12,since-r*0.06)*exp(-r*0.35);
 float move=amp*force*gain*(bell*s+wave);
 float idle=sag+breeze*sin(TIME*1.7+VERTEX.x*1.3+VERTEX.y*1.9);
 push=bell*max(s,0.0)*force*gain*m;
 vec3 inplane=d-outward*dot(d,outward);
 VERTEX+=outward*(move+idle)*m-inplane*0.30*bell*max(s,0.0)*force*gain*m;   // os fios se juntam em volta da bola
}
void fragment(){
 vec2 p=UV*size/cell; float dist;
 if(pattern==1){
  vec2 h=vec2(1.0,1.7320508); vec2 a=mod(p,h)-h*0.5; vec2 b=mod(p-h*0.5,h)-h*0.5;
  vec2 g=abs(dot(a,a)<dot(b,b)?a:b); dist=0.5-max(dot(g,vec2(0.5,0.8660254)),g.x);
 } else {
  if(pattern==2) p=vec2(p.x+p.y,p.x-p.y)*0.7071068;
  vec2 g=abs(fract(p)-0.5); dist=0.5-max(g.x,g.y);
 }
 float w=thread/cell; float aa=max(length(fwidth(p))*0.7,0.0001);
 float line=1.0-smoothstep(w-aa*0.5,w+aa*0.5,dist);
 // de longe o fio fica mais fino que um ponto da tela: some aos poucos em vez de cintilar
 line=mix(line,min(4.0*w,1.0),smoothstep(0.45,1.1,aa));
 ALBEDO=mix(color_a.rgb,color_b.rgb,step(0.5,fract(UV.x*size.x/1.24)))*(1.0-0.35*clamp(push,0.0,1.0));
 ALPHA=line*0.92;
}
