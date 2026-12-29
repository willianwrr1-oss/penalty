shader_type spatial;
varying vec3 wp;
uniform float snow = 0.0;
uniform float wet = 0.0;
uniform float light = 1.0;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
float h(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float n(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
float seg(vec2 p, vec2 a, vec2 b){ vec2 pa=p-a, ba=b-a; return length(pa-ba*clamp(dot(pa,ba)/dot(ba,ba),0.0,1.0)); }
void fragment(){
 vec2 p=wp.xz;
 float stripe=step(0.5,fract(p.y/5.0));
 vec3 c=mix(vec3(0.034,0.098,0.018),vec3(0.052,0.135,0.026),stripe);
 float fine=n(p*vec2(70.0,38.0))*0.6+n(p*170.0)*0.4, mid=n(p*7.0), big=n(p*0.6);
 c*=0.68+fine*0.42+mid*0.2+big*0.18;
 // desgaste em volta da marca e na pequena área
 float wear=smoothstep(1.3,0.1,length((p-vec2(0,11.2))*vec2(1.0,0.8))+n(p*3.0)*0.7)+0.7*smoothstep(1.6,0.2,length((p-vec2(0,0.4))*vec2(0.45,1.2))+n(p*2.5)*0.8);
 c=mix(c,vec3(0.085,0.082,0.035)*(0.6+fine*0.7),clamp(wear,0.0,1.0)*0.55);
 float d=seg(p,vec2(-34,0),vec2(34,0));
 d=min(d,seg(p,vec2(-20.16,0),vec2(-20.16,16.5))); d=min(d,seg(p,vec2(20.16,0),vec2(20.16,16.5)));
 d=min(d,seg(p,vec2(-20.16,16.5),vec2(20.16,16.5)));
 d=min(d,seg(p,vec2(-9.16,0),vec2(-9.16,5.5))); d=min(d,seg(p,vec2(9.16,0),vec2(9.16,5.5)));
 d=min(d,seg(p,vec2(-9.16,5.5),vec2(9.16,5.5)));
 if(p.y>16.5) d=min(d,abs(length(p-vec2(0,11))-9.15));
 float line=1.0-smoothstep(0.055,0.07,d);
 line=max(line,1.0-smoothstep(0.11,0.125,length(p-vec2(0,11))));
 c=mix(c,vec3(0.72)*(0.8+fine*0.3),line);
 c*=light*(1.0-wet*0.28);
 float rough=0.92;
 if(snow>0.0){ // neve acumulada em manchas; as linhas são limpas e pintadas de azul, como nos jogos de verdade
  float drift=n(p*0.9)*0.5+n(p*3.3)*0.32+n(p*13.0)*0.18;
  float path=smoothstep(0.75,0.15,d);
  float cover=smoothstep(0.30,0.52,drift+0.10-path*0.45)*(0.80+0.20*fine);
  c=mix(c,vec3(0.40,0.43,0.48)*(0.80+0.25*fine),cover*0.94*snow);
  c=mix(c,vec3(0.01,0.04,0.30),line*snow);
  rough=mix(rough,0.75,cover);
 }
 ALBEDO=c; ROUGHNESS=mix(rough,0.58,wet*(0.5+0.5*big)); SPECULAR=0.12+wet*0.16;
}
