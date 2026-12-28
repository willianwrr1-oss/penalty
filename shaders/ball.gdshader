shader_type spatial;
varying vec3 op;
const float P=1.618034;
void vertex(){ op=normalize(VERTEX); }
void fragment(){
 vec3 q=normalize(op);
 vec3 v[32]={vec3(0,1,P),vec3(0,-1,P),vec3(0,1,-P),vec3(0,-1,-P),vec3(1,P,0),vec3(-1,P,0),vec3(1,-P,0),vec3(-1,-P,0),vec3(P,0,1),vec3(P,0,-1),vec3(-P,0,1),vec3(-P,0,-1),
  vec3(1,1,1),vec3(-1,1,1),vec3(1,-1,1),vec3(1,1,-1),vec3(-1,-1,1),vec3(-1,1,-1),vec3(1,-1,-1),vec3(-1,-1,-1),
  vec3(0,1.0/P,P),vec3(0,-1.0/P,P),vec3(0,1.0/P,-P),vec3(0,-1.0/P,-P),vec3(1.0/P,P,0),vec3(-1.0/P,P,0),vec3(1.0/P,-P,0),vec3(-1.0/P,-P,0),vec3(P,0,1.0/P),vec3(P,0,-1.0/P),vec3(-P,0,1.0/P),vec3(-P,0,-1.0/P)};
 float a=-1.0,b=-1.0; int k=0;
 for(int i=0;i<32;i++){ float d=dot(q,normalize(v[i])); if(d>a){b=a;a=d;k=i;} else if(d>b){b=d;} }
 float seam=smoothstep(0.001,0.006,a-b);
 vec3 c=k<12?vec3(0.02):vec3(0.86);
 ALBEDO=mix(vec3(0.12),c,seam); ROUGHNESS=0.32; SPECULAR=0.5;
}
