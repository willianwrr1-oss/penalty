// ossos do atleta: 3 linhas de matriz por osso, enviadas por scripts/athlete.gd
uniform vec4 bones[69];
void skin_vertex(vec4 idx, vec4 w, inout vec3 v, inout vec3 n){
 ivec4 i=ivec4(idx+0.5)*3;
 vec4 a=bones[i.x]*w.x+bones[i.y]*w.y+bones[i.z]*w.z+bones[i.w]*w.w;
 vec4 b=bones[i.x+1]*w.x+bones[i.y+1]*w.y+bones[i.z+1]*w.z+bones[i.w+1]*w.w;
 vec4 c=bones[i.x+2]*w.x+bones[i.y+2]*w.y+bones[i.z+2]*w.z+bones[i.w+2]*w.w;
 vec4 p=vec4(v,1.0); v=vec3(dot(a,p),dot(b,p),dot(c,p));
 n=normalize(vec3(dot(a.xyz,n),dot(b.xyz,n),dot(c.xyz,n)));
}
