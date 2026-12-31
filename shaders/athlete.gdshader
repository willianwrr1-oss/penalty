shader_type spatial;
//LITE
#include "res://shaders/athlete_marks.gdshaderinc"
#include "res://shaders/bones.gdshaderinc"
uniform vec4 skin : source_color;
uniform vec4 shirt : source_color;
uniform vec4 shorts : source_color;
uniform vec4 socks : source_color;
uniform bool keeper = false;
uniform vec4 boot : source_color;
uniform vec4 trim : source_color;
uniform int part = 0;
uniform int number = 10;
uniform int pattern = 0;      // camisa: 0 lisa, 1 listrada, 2 faixa, 3 metades
varying vec3 r;
varying float extra;
void vertex(){
 r=vec3(UV.x, UV.y, UV2.x); extra=UV2.y;
 if(part==6 && keeper){ VERTEX+=NORMAL*0.009; }
 if(part==6){ close_hand(CUSTOM0,VERTEX,NORMAL); }
 skin_vertex(CUSTOM0,CUSTOM1,VERTEX,NORMAL);
}
// ruído pronto em textura: uma leitura no lugar de dezenas de contas por ponto da tela
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
float vn(vec3 p){ return texture(noise,vec2(p.x+p.z*0.6,p.y+p.z*0.2)*0.11).r; }
float folds(vec3 p){ return texture(noise,vec2(p.x*0.12+p.y*0.05+p.z*0.10,p.y*0.055-p.x*0.03)).r; }
float box(vec2 p, vec2 c, vec2 s){ vec2 d=abs(p-c); return step(d.x,s.x)*step(d.y,s.y); }
uniform sampler2D digits : filter_linear_mipmap, repeat_disable;
// algarismo da fonte do jogo; p vai de -0.5 a 0.5 na largura e na altura
float digit(vec2 p, int d){
 if(abs(p.x)>0.5 || abs(p.y)>0.5) return 0.0;
 return smoothstep(0.35,0.65,texture(digits,vec2((float(d)+0.5+p.x*0.98)/10.0,0.5-p.y)).r);
}
float number_at(vec2 p, int n){   // p em alturas do número, centrado
 const float W=0.60;
 return n>9 ? max(digit(vec2(p.x/W+0.46,p.y),n/10),digit(vec2(p.x/W-0.46,p.y),n%10)) : digit(vec2(p.x/W,p.y),n);
}
void fragment(){
 float ax=abs(r.x);
 float bump=0.0; float cloth=0.0;
 // zona: 0 pele, 1 camisa, 2 calção, 3 meião, 4 chuteira, 5 cabelo, 6 luva, 8 olho
 int z=0;
 float along=dot(vec3(ax,r.y,r.z)-ARM_FROM,ARM_DIR)/ARM_LEN;
 float collar=NECK_Y-0.05-0.25*step(0.0,r.z)*smoothstep(0.6,0.0,ax);
 if(part==0 && r.y<collar) z=1;
 else if(part==1){ if(r.y>collar) z=0; else if(r.y>WAIST_Y) z=1; else if(r.y>HEM_Y) z=2; else if(r.y<SOCK_Y) z=3; }
 else if(part==7){ if(keeper || along<SLEEVE) z=1; }
 else if(part==6){ z=keeper?6:0; }
 else z=part;
 vec3 c=skin.rgb; float rough=0.55; float spec=0.3;
 if(z==0){
  c*=0.92+0.12*vn(r*4.0); rough=0.48+0.10*vn(r*9.0);
  if(part==0 && r.z>EYE_Z-0.25){
   // sobrancelha: mais baixa e grossa perto do nariz, afinando e descendo na ponta
   float bx=(ax-0.10)/0.44; float by=EYE_Y+0.158+0.050*sin(clamp(bx,0.0,1.0)*2.4);
   float brow=smoothstep(1.0,0.45,abs(r.y-by)/mix(0.074,0.030,clamp(bx,0.0,1.0)))*smoothstep(-0.04,0.10,bx)*smoothstep(1.02,0.80,bx);
   c=mix(c,c*0.16,brow*(0.85+0.25*vn(vec3(r.x*30.0,r.y*14.0,0.0))));
   // sombra leve na dobra da pálpebra
   c*=1.0-0.14*smoothstep(1.0,0.2,length(vec2((ax-EYE_X)/0.20,(r.y-EYE_Y-0.12)/0.035)));
   c*=1.0+0.17*smoothstep(1.0,0.1,length(vec2((ax-EYE_X+0.02)/0.30,(r.y-EYE_Y)/0.26)));   // compensa a sombra da testa
   float lip=smoothstep(1.0,0.7,length(vec2(r.x/0.24,(r.y-MOUTH_Y)/0.085)));
   c=mix(c,c*vec3(0.85,0.55,0.55),lip);
   float gap=smoothstep(1.0,0.55,length(vec2(r.x/0.27,(r.y-MOUTH_Y)/0.030))); c*=1.0-0.75*gap; rough=mix(rough,0.95,gap); spec*=1.0-gap;
   float beard=smoothstep(MOUTH_Y+0.12,MOUTH_Y-0.25,r.y)*smoothstep(NECK_Y+0.15,NECK_Y+0.60,r.y);
   c*=1.0-0.28*beard*0.8;
  }
  if(part==0){ // cabelo rente nas laterais, em degradê
   float nz=0.05*(vn(r*22.0)-0.5);
   float front=smoothstep(-0.05,0.05,r.y-(EYE_Y+0.64-0.10*ax)+nz);
   float side=smoothstep(-0.12,0.42,r.y-EYE_Y+nz)*smoothstep(0.16,-0.10,r.z-HEAD_Z+nz)*step(ax,1.02-0.28*smoothstep(0.30,0.0,r.y-EYE_Y));
   float cut=max(front,side); c=mix(c,vec3(0.012,0.008,0.006),cut*0.93); rough=mix(rough,0.8,cut); spec=mix(spec,0.12,cut);
  }
 } else if(z==1){
  c=shirt.rgb*(0.96+0.06*step(0.5,fract(r.x*4.0))); rough=0.82; spec=0.2;
  cloth=0.13; bump=folds(r); c*=0.90+0.16*bump;
  float neck=length(vec2(ax,(r.z-0.12)*0.9));
  bool torso=part<2; bool back=r.z<0.0;
  if(pattern>0){
   float on=0.0;
   bool chest=torso || along<0.10;   // o desenho termina na costura do ombro
   if(pattern==1 && chest) on=step(0.5,fract(r.x*0.95+0.25));
   else if(pattern==2 && chest) on=step(abs(r.y-4.75+r.x*(back?-0.85:0.85)),0.44);
   else if(pattern==3) on=step(0.0,r.x);
   else if(pattern==4 && chest) on=abs(step(0.5,fract(r.x*0.62+0.25))-step(0.5,fract(r.y*0.62)));      // xadrez
   else if(pattern==5) on=chest?smoothstep(6.4,3.0,r.y):0.0;                                         // degradê
   else if(pattern==6 && chest) on=step(0.55,fract(r.y*0.78));                                        // argolas
   else if(pattern==7 && chest) on=step(abs(ax-1.02),0.05)+step(abs(ax-1.18),0.02);                   // filetes dourados
   // atrás, o número ganha um fundo liso para continuar legível
   if(torso && back && pattern!=5 && pattern!=7) on*=1.0-box(vec2(r.x,r.y-4.95),vec2(0.0),vec2(1.25,1.08));
   c=mix(c,(pattern==7?vec3(0.95,0.62,0.10):trim.rgb)*(0.90+0.16*bump),on);
  }
  if(torso){
   vec3 edge=trim.rgb*(0.92+0.10*bump);
   c=mix(c,edge,step(collar-0.17,r.y)*step(neck,0.73));                       // gola
   c*=1.0-0.25*step(abs(r.y-collar+0.17),0.018)*step(neck,0.73);               // costura da gola
   c=mix(c,shirt.rgb*0.72,step(1.42,ax)*step(abs(r.z-0.15),0.34)*step(r.y,5.4)); // painel lateral
   c*=1.0-0.22*step(abs(r.y-(WAIST_Y+0.14)),0.016);                           // bainha
   if(back) c=mix(c,trim.rgb,number_at(vec2(-r.x,r.y-4.95)/1.85,number));
   else {
    // escudo no peito e número pequeno do outro lado
    vec2 e=vec2(r.x-0.74,r.y-5.22); float w=0.215*(e.y>-0.02?1.0:sqrt(max(0.0,1.0-pow((e.y+0.02)/-0.29,2.0))));
    float sh=step(abs(e.x),w)*step(e.y,0.22)*step(-0.31,e.y); float in_=step(abs(e.x),w-0.045)*step(e.y,0.175)*step(-0.25,e.y);
    c=mix(c,trim.rgb,sh); c=mix(c,mix(shirt.rgb*0.55,vec3(1.0,0.76,0.08),step(abs(e.x+e.y*0.5),0.055)),in_);
    if(pattern==0 || pattern==7) c=mix(c,trim.rgb,number_at(vec2(r.x+0.74,r.y-5.18)/0.52,number));
   }
  } else if(!keeper){
   c=mix(c,trim.rgb*(0.92+0.10*bump),step(SLEEVE-0.085,along));                // punho
   c*=1.0-0.28*step(abs(along-SLEEVE+0.085),0.007);
  }
 } else if(z==2){
  c=shorts.rgb; rough=0.8; spec=0.2;
  cloth=0.12; bump=folds(r*1.25); c*=0.90+0.16*bump;
  c=mix(c,trim.rgb*0.8,step(1.5,ax)*step(abs(r.z),0.22));
  c*=1.0-0.22*step(abs(r.y-(HEM_Y+0.16)),0.018);
  c*=mix(1.0,0.72,step(WAIST_Y-0.22,r.y));
 } else if(z==3){
  c=socks.rgb; rough=0.9; spec=0.1; bump=0.10*sin(r.x*60.0);
  c=mix(c,trim.rgb,step(SOCK_Y-0.35,r.y)*step(r.y,SOCK_Y-0.18));
  c*=0.9+0.15*step(0.5,fract(r.x*14.0));
 } else if(z==4){
  c=socks.rgb; rough=0.9; spec=0.1;
 } else if(z==9){ // chuteira: r=(lado, altura, comprimento)
  rough=0.30; spec=0.55; c=boot.rgb;
  if(extra>0.5){ c=vec3(0.03); rough=0.45; }
  else {
   float top=smoothstep(0.62,0.8,r.y);
   float stripe=step(0.5,fract(r.z*13.0+r.y*1.6))*step(0.42,r.z)*step(r.z,0.66)*step(0.25,r.y)*step(r.y,0.8);
   c=mix(c,vec3(0.03),stripe);
   c=mix(c,vec3(0.03),smoothstep(0.20,0.10,r.z)*step(0.3,r.y));
   float tongue=step(ax,0.34)*step(0.30,r.z)*step(r.z,0.62)*top;
   c=mix(c,vec3(0.05),tongue*0.85);
   float lace=step(0.55,fract(r.z*24.0+ax*0.7))*tongue; c=mix(c,vec3(0.9),lace); bump=lace*0.5;
   rough+=0.12*vn(vec3(r.x*9.0,r.y*9.0,r.z*30.0));
  }
 } else if(z==5){
  c=vec3(0.030,0.020,0.014)*(part==5 ? 0.35 : 0.35); rough=0.7; spec=0.15;
 } else if(z==6){
  c=vec3(0.7,0.73,0.76); rough=0.6;
 } else if(z==8){
  c=vec3(0.40,0.375,0.35)*mix(0.45,1.0,smoothstep(0.17,0.02,abs(r.y-EYE_Y))); rough=0.35; spec=0.18;
  float d=length(vec2(ax-EYE_X-0.006,r.y-EYE_Y+0.018));
  c=mix(c,vec3(0.05,0.025,0.012),smoothstep(0.082,0.070,d)*step(EYE_Z,r.z));
 }
 ALBEDO=c; ROUGHNESS=rough; SPECULAR=spec;
 RIM=0.12; RIM_TINT=0.6;
 // relevo das dobras: gradiente do ruído no espaço do corpo em repouso
#ifndef LITE
 if(cloth>0.0){
  const float e=0.12; float h0=folds(r);
  vec3 g=vec3(folds(r+vec3(e,0,0)),folds(r+vec3(0,e,0)),folds(r+vec3(0,0,e)))-h0;
  g=mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*g/e;
  NORMAL=normalize(NORMAL-(g-NORMAL*dot(g,NORMAL))*cloth);
 }
#endif
}
