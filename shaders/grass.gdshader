shader_type spatial;
varying vec3 wp;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
float h(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float n(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
float seg(vec2 p, vec2 a, vec2 b){ vec2 pa=p-a, ba=b-a; return length(pa-ba*clamp(dot(pa,ba)/dot(ba,ba),0.0,1.0)); }
void fragment(){
 vec2 p=wp.xz;
 float stripe=step(0.5,fract(p.y/5.0));
 vec3 c=mix(vec3(0.045,0.17,0.022),vec3(0.07,0.235,0.032),stripe);
 float fine=n(p*55.0), mid=n(p*7.0), big=n(p*0.6);
 c*=0.68+fine*0.42+mid*0.2+big*0.18;
 float d=seg(p,vec2(-34,0),vec2(34,0));
 d=min(d,seg(p,vec2(-20.16,0),vec2(-20.16,16.5))); d=min(d,seg(p,vec2(20.16,0),vec2(20.16,16.5)));
 d=min(d,seg(p,vec2(-20.16,16.5),vec2(20.16,16.5)));
 d=min(d,seg(p,vec2(-9.16,0),vec2(-9.16,5.5))); d=min(d,seg(p,vec2(9.16,0),vec2(9.16,5.5)));
 d=min(d,seg(p,vec2(-9.16,5.5),vec2(9.16,5.5)));
 if(p.y>16.5) d=min(d,abs(length(p-vec2(0,11))-9.15));
 float line=1.0-smoothstep(0.055,0.07,d);
 line=max(line,1.0-smoothstep(0.11,0.125,length(p-vec2(0,11))));
 c=mix(c,vec3(0.72)*(0.8+fine*0.3),line);
 ALBEDO=c; ROUGHNESS=0.88; SPECULAR=0.2;
}
