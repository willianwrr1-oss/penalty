shader_type spatial;
#include "res://shaders/athlete_marks.gdshaderinc"
uniform vec4 skin : source_color;
uniform vec4 shirt : source_color;
uniform vec4 shorts : source_color;
uniform vec4 socks : source_color;
uniform bool keeper = false;
uniform vec4 trim : source_color;
uniform int part = 0;
uniform int number = 10;
varying vec3 r;
void vertex(){ r=vec3(UV.x, UV.y, UV2.x); }
float h(vec3 p){ return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453); }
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
  c*=0.93+0.12*h(floor(r*22.0));
  if(part==0 && r.z>EYE_Z-0.25){
   float brow=smoothstep(1.0,0.6,length(vec2((ax-EYE_X-0.02)/0.24,(r.y-EYE_Y-0.2-0.03*sin(ax*6.0))/0.055)));
   c=mix(c,c*0.18,brow);
   float lip=smoothstep(1.0,0.7,length(vec2(r.x/0.24,(r.y-MOUTH_Y)/0.085)));
   c=mix(c,c*vec3(0.85,0.55,0.55),lip);
   c=mix(c,c*0.35,lip*step(abs(r.y-MOUTH_Y),0.012));
   float beard=smoothstep(MOUTH_Y+0.12,MOUTH_Y-0.25,r.y)*step(NECK_Y+0.45,r.y);
   c*=1.0-0.28*beard*(0.5+grain*0.5);
  }
 } else if(z==1){
  c=shirt.rgb*(0.94+0.1*step(0.5,fract(r.x*5.0))); rough=0.75;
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
  c=shorts.rgb; rough=0.75;
  c=mix(c,trim.rgb*0.8,step(1.5,ax)*step(abs(r.z),0.22));
  c*=mix(1.0,0.72,step(WAIST_Y-0.22,r.y));
 } else if(z==3){
  c=socks.rgb; rough=0.8;
  c=mix(c,trim.rgb,step(SOCK_Y-0.35,r.y)*step(r.y,SOCK_Y-0.18));
  c*=0.9+0.15*step(0.5,fract(r.x*14.0));
 } else if(z==4){
  c=vec3(0.02,0.02,0.024); rough=0.28; spec=0.6;
 } else if(z==5){
  c=vec3(0.028,0.018,0.012)*(0.5+grain*1.1); rough=0.65;
 } else if(z==6){
  c=vec3(0.7,0.73,0.76); rough=0.6;
 } else if(z==8){
  c=vec3(0.6,0.58,0.55); rough=0.08; spec=0.6;
  float d=length(vec2(ax-EYE_X,r.y-EYE_Y));
  c=mix(c,vec3(0.05,0.025,0.012),smoothstep(0.075,0.06,d)*step(EYE_Z,r.z));
 }
 ALBEDO=c; ROUGHNESS=rough; SPECULAR=spec;
 RIM=0.15; RIM_TINT=0.6;
}
