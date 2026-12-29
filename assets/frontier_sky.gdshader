shader_type sky;
render_mode use_half_res_pass;
float hash(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
float n(vec2 p){
 vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
float cloud(vec2 p){float f=0.0;float a=0.5;for(int i=0;i<5;i++){f+=a*n(p);p*=2.02;a*=0.49;}return f;}
void sky(){
 float y=max(EYEDIR.y,0.0);
 vec3 c=mix(vec3(.79,.79,.70),vec3(.18,.44,.74),pow(y,.41));
 vec2 plane=EYEDIR.xz/max(y+.16,.17)*1.8;
 float noise=cloud(plane+vec2(12.4,2.8));
 float f=smoothstep(.48,.71,noise)*smoothstep(.015,.25,y);
 vec3 clouds=mix(vec3(.78,.79,.82),vec3(1.,.97,.91),smoothstep(.49,.69,noise));
 c=mix(c,clouds,f*.90);
 if(EYEDIR.y<0.0)c=mix(vec3(.55,.43,.31),vec3(.79,.79,.70),smoothstep(-.25,0.,EYEDIR.y));
 COLOR=c;
}
