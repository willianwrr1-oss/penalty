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

// dedos que fecham em volta do que o atleta segura: dobra progressiva depois da palma, sem o polegar
uniform float grip = 0.0;
void close_hand(vec4 idx, inout vec3 v, inout vec3 n){
 int b=int(idx.x+0.5);
 if(abs(grip)<0.001 || (b!=11 && b!=14)) return;       // punhos esquerdo e direito
 vec3 m=vec3(v.x>0.0?1.0:-1.0,1.0,1.0);
 vec3 f=vec3(0.0288,-0.7109,0.7027)*m, p=vec3(-0.7852,-0.4511,-0.4243)*m, t=vec3(0.6186,-0.5395,-0.5712)*m;
 vec3 d=v-vec3(0.51596,1.11656,0.23282)*m; float a=dot(d,f), h=dot(d,p);
 float past=a-0.085; if(past<=0.0) return;
 float s=past*smoothstep(-0.060,-0.048,dot(d,t)), k=grip*17.0, w=k*s, c=cos(w), q=sin(w), e=past-s;
 // o eixo da mão vira um arco de raio 1/k; cada ponto mantém a distância até ele
 v+=f*(q/k-h*q+e*c-past)+p*((1.0-c)/k+h*c+e*q-h);
 float nf=dot(n,f), np=dot(n,p); n+=f*(nf*c-np*q-nf)+p*(nf*q+np*c-np);
}
