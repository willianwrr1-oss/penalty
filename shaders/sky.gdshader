shader_type sky;
// céu do dia: azul com nuvens, ou todo encoberto na chuva e na neve
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float cover = 0.35;
uniform vec3 top_color : source_color = vec3(0.10,0.30,0.72);
uniform vec3 low_color : source_color = vec3(0.55,0.75,0.95);
uniform vec3 cloud_color : source_color = vec3(1.0);
uniform vec3 sun_dir = vec3(0.4,0.6,0.5);
uniform float sun_size = 1.0;
void sky(){
 vec3 d=EYEDIR; float up=max(d.y,0.0);
 vec3 c=mix(low_color,top_color,pow(up,0.55));
 vec2 q=d.xz/(up+0.18);
 float n=texture(noise,q*0.10+TIME*0.0006).r*0.65+texture(noise,q*0.31-TIME*0.0009).r*0.35;
 float k=smoothstep(1.0-cover-0.12,1.0-cover+0.22,n*1.15)*smoothstep(0.0,0.16,up);
 c=mix(c,cloud_color*(0.80+0.25*texture(noise,q*0.16+0.3).r),k);
 float s=max(dot(d,normalize(sun_dir)),0.0);
 c+=sun_size*(vec3(1.0,0.93,0.78)*pow(s,900.0)*6.0+vec3(1.0,0.85,0.6)*pow(s,14.0)*0.16)*(1.0-k*0.8);
 COLOR=c;
}
