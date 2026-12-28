shader_type spatial;
#include "res://shaders/athlete_marks.gdshaderinc"
uniform vec4 skin : source_color;
uniform vec4 shirt : source_color;
uniform vec4 shorts : source_color;
uniform vec4 socks : source_color;
uniform bool keeper = false;
uniform vec4 boot : source_color;
uniform vec4 trim : source_color;
uniform int part = 0;
uniform int number = 10;
varying vec3 r;
varying float extra;
void vertex(){
 r=vec3(UV.x, UV.y, UV2.x); extra=UV2.y;
 if(part==6 && keeper){ VERTEX+=NORMAL*0.009; }
}
// ruído com hash inteiro: contínuo entre células em qualquer GPU
float hi(ivec3 c){ uint n=uint(c.x+512)*1619u+uint(c.y+512)*31337u+uint(c.z+512)*6971u; n=(n<<13u)^n; n=n*(n*n*15731u+789221u)+1376312589u; return float(n&0xffffu)/65535.0; }
float h(vec3 p){ return hi(ivec3(p)); }
float vn(vec3 p){ ivec3 i=ivec3(floor(p)); vec3 f=fract(p); f=f*f*f*(f*(f*6.0-15.0)+10.0);
 float a=mix(mix(hi(i),hi(i+ivec3(1,0,0)),f.x),mix(hi(i+ivec3(0,1,0)),hi(i+ivec3(1,1,0)),f.x),f.y);
 float b=mix(mix(hi(i+ivec3(0,0,1)),hi(i+ivec3(1,0,1)),f.x),mix(hi(i+ivec3(0,1,1)),hi(i+ivec3(1,1,1)),f.x),f.y);
 return mix(a,b,f.z); }
float folds(vec3 p){ return vn(vec3(p.x*1.1+p.y*0.7,p.y*0.6-p.x*0.5,p.z*1.0))*0.65+vn(vec3(p.x*2.6-p.y*0.9,p.y*1.5,p.z*2.2))*0.25; }
float box(vec2 p, vec2 c, vec2 s){ vec2 d=abs(p-c); return step(d.x,s.x)*step(d.y,s.y); }
float digit(vec2 p, int d){
 const int SEG[10]={63,6,91,79,102,109,125,7,127,111};
 int m=SEG[d]; float v=0.0;
 if((m&1)!=0) v+=box(p,vec2(0,.5),vec2(.3,.08));
 if((m&2)!=0) v+=box(p,vec2(.23,.25),vec2(.08,.27));
 if((m&4)!=0) v+=box(p,vec2(.23,-.25),vec2(.08,.27));
 if((m&8)!=0) v+=box(p,vec2(0,-.5),vec2(.3,.08));
 if((m&16)!=0) v+=box(p,vec2(-.23,-.25),vec2(.08,.27));
 if((m&32)!=0) v+=box(p,vec2(-.23,.25),vec2(.08,.27));
 if((m&64)!=0) v+=box(p,vec2(0,0),vec2(.3,.07));
 return min(v,1.0);
}
void fragment(){
 float ax=abs(r.x);
 float bump=0.0; float cloth=0.0;
 // zona: 0 pele, 1 camisa, 2 calção, 3 meião, 4 chuteira, 5 cabelo, 6 luva, 8 olho
 int z=0;
 float collar=NECK_Y-0.05-0.25*step(0.0,r.z)*smoothstep(0.6,0.0,ax);
 if(part==0 && r.y<collar) z=1;
 else if(part==0){ float line=EYE_Y+0.62-0.08*ax; if(r.y>line || (r.z<HEAD_Z-0.1 && r.y>EYE_Y-0.3)) z=5; }
 else if(part==1){ if(r.y>collar) z=0; else if(r.y>WAIST_Y) z=1; else if(r.y>HEM_Y) z=2; else if(r.y<SOCK_Y) z=3; }
 else if(part==7){ if(keeper || r.y>SLEEVE_Y) z=1; }
 else if(part==6){ z=keeper?6:0; }
 else z=part;
 vec3 c=skin.rgb; float rough=0.55; float spec=0.3;
 float grain=h(floor(r*38.0));
 if(z==0){
  c*=0.92+0.12*vn(r*4.0); rough=0.48+0.10*vn(r*9.0);
  if(part==0 && r.z>EYE_Z-0.25){
   float brow=smoothstep(1.0,0.6,length(vec2((ax-EYE_X-0.02)/0.24,(r.y-EYE_Y-0.2-0.03*sin(ax*6.0))/0.055)));
   c=mix(c,c*0.18,brow);
   float lip=smoothstep(1.0,0.7,length(vec2(r.x/0.24,(r.y-MOUTH_Y)/0.085)));
   c=mix(c,c*vec3(0.85,0.55,0.55),lip);
   c=mix(c,c*0.35,lip*step(abs(r.y-MOUTH_Y),0.012));
   float beard=smoothstep(MOUTH_Y+0.12,MOUTH_Y-0.25,r.y)*step(NECK_Y+0.45,r.y);
   c*=1.0-0.28*beard*0.8;
  }
 } else if(z==1){
  c=shirt.rgb*(0.96+0.06*step(0.5,fract(r.x*4.0))); rough=0.82; spec=0.2;
  cloth=0.34; bump=folds(r); c*=0.90+0.16*bump;
  if(part<2){
   c=mix(c,trim.rgb,step(collar-0.22,r.y)*step(ax,0.85));
   if(r.z<-0.2){
    vec2 q=vec2(-r.x,r.y-(CHEST_Y+0.35))/1.15;
    float n=number>9 ? digit(q-vec2(-.42,0),number/10)+digit(q-vec2(.42,0),number%10) : digit(q,number);
    c=mix(c,trim.rgb,min(n,1.0));
   } else {
    c=mix(c,trim.rgb,box(vec2(r.x,r.y),vec2(0.7,CHEST_Y+0.55),vec2(0.17,0.2)));
   }
  } else if(!keeper) { c=mix(c,trim.rgb,step(r.y,SLEEVE_Y+0.2)); }
 } else if(z==2){
  c=shorts.rgb; rough=0.8; spec=0.2;
  cloth=0.40; bump=folds(r*1.25); c*=0.90+0.16*bump;
  c=mix(c,trim.rgb*0.8,step(1.5,ax)*step(abs(r.z),0.22));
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
  c=vec3(0.030,0.020,0.014)*(part==5 ? 0.35+extra*1.5 : 0.35); rough=0.7; spec=0.15;
 } else if(z==6){
  c=vec3(0.7,0.73,0.76); rough=0.6;
 } else if(z==8){
  c=vec3(0.6,0.58,0.55); rough=0.08; spec=0.6;
  float d=length(vec2(ax-EYE_X,r.y-EYE_Y));
  c=mix(c,vec3(0.05,0.025,0.012),smoothstep(0.075,0.06,d)*step(EYE_Z,r.z));
 }
 ALBEDO=c; ROUGHNESS=rough; SPECULAR=spec;
 RIM=0.12; RIM_TINT=0.6;
 // relevo das dobras: gradiente do ruído no espaço do corpo em repouso
 if(cloth>0.0){
  const float e=0.06; float h0=folds(r);
  vec3 g=vec3(folds(r+vec3(e,0,0)),folds(r+vec3(0,e,0)),folds(r+vec3(0,0,e)))-h0;
  g=mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*g/e;
  NORMAL=normalize(NORMAL-(g-NORMAL*dot(g,NORMAL))*cloth);
 }
}
