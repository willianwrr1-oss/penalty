shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float joy = 0.0;
uniform float light = 1.0;   // de dia as roupas aparecem mais claras
varying flat float id;
varying flat float part;
float h(float n){ return fract(sin(n*91.345)*47453.5453); }
void vertex(){
 vec3 o=MODEL_MATRIX[3].xyz; id=h(dot(o,vec3(1.31,7.17,3.73))); part=UV.y;
 float ph=id*6.2831;
 VERTEX.x+=0.018*sin(TIME*(0.7+id)+ph)*(VERTEX.y+0.42);
 if(part>2.5){ // braços sobem no gol
  float up=smoothstep(id*0.5,id*0.5+0.5,joy);
  vec3 a=VERTEX; a.y=0.27+(0.27-VERTEX.y)*1.1; a.z*=0.3; a.x*=1.0+0.25*sin(TIME*9.0+ph)*0.6;
  VERTEX=mix(VERTEX,a,up);
 }
 VERTEX.y+=joy*0.16*abs(sin(TIME*(6.0+id*2.0)+ph));
}
void fragment(){
 vec3 skin=mix(vec3(0.16,0.08,0.05),vec3(0.48,0.29,0.20),h(id*13.0));
 vec3 c=COLOR.rgb*light;
 if(part>0.5 && part<1.5) c=skin;
 else if(part>1.5 && part<2.5) c=mix(vec3(0.015),vec3(0.12,0.07,0.03),step(0.7,h(id*7.0)));
 ALBEDO=c; ROUGHNESS=1.0;
 // flashes de celular na comemoração
 EMISSION=vec3(3.0)*step(0.996,h(id+floor(TIME*5.0)))*step(0.5,part)*step(part,1.5)*joy;
}
