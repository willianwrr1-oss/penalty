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
uniform float heave = 0.0;            // sobe e desce da malha, o que mais aparece de frente
uniform float billow = 0.0;           // o pano inteiro enche e esvazia depois da batida
uniform float gather = 0.30;          // fios puxados em volta da bola
uniform float loose = 0.0;            // folga da barra de baixo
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
 float hem=outward.y>0.5?0.0:loose*smoothstep(0.5,1.0,UV.y);
 float m=pow(max(sin(3.14159265*UV.x)*max(sin(3.14159265*UV.y),hem),0.0),0.45);   // presa nas bordas
 vec3 d=VERTEX-hit; float r=length(d);
 float bell=exp(-r*r/(2.0*spread*spread));
 float s=swing(since);
 float wave=ripple*sin(ripple_speed*2.2*since-r*4.5)*exp(-damping*0.8*since)*smoothstep(0.0,0.12,since-r*0.06)*exp(-r*0.35);
 float k=max(since-RISE,0.0); float late=exp(-damping*0.7*k);
 float whole=billow*sin(6.2831853*freq*0.8*k)*late*cos(3.14159265*(UV.x-0.5));
 float move=amp*force*gain*(bell*s+wave+whole);
 float idle=sag+breeze*sin(TIME*1.7+VERTEX.x*1.3+VERTEX.y*1.9);
 push=bell*max(s,0.0)*force*gain*m;
 vec3 inplane=d-outward*dot(d,outward);
 VERTEX+=outward*(move+idle)*m-inplane*gather*bell*max(s,0.0)*force*gain*m;   // os fios se juntam em volta da bola
 // onda na própria malha: sai do ponto da batida e corre até as bordas
 float reach=smoothstep(0.0,0.10,since-r*0.07);
 float ride=sin(6.2831853*freq*1.15*since-r*2.2)*exp(-damping*0.75*since)*exp(-r*0.16)*reach;
 vec3 up=outward.y>0.5?vec3(0.0,0.0,1.0):vec3(0.0,1.0,0.0);
 VERTEX+=(up*ride+inplane/max(r,0.35)*ride*0.45)*heave*force*gain*m;
 VERTEX.y=max(VERTEX.y,0.01);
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
