shader_type spatial;
varying vec3 world_pos;
float hash(vec2 p) { vec3 q=fract(vec3(p.xyx)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float noise(vec2 p) {
 vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
void vertex() { world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
 float broad=noise(world_pos.xz*0.065);
 float patches=noise(world_pos.xz*0.42);
 float grain=noise(world_pos.xz*30.0);
 vec3 grass=mix(vec3(0.085,0.135,0.037),vec3(0.24,0.29,0.075),broad);
 grass=mix(grass,vec3(0.27,0.21,0.115),smoothstep(0.60,0.86,patches)*0.6);
 float detail=1.0-smoothstep(15.0,70.0,length(VERTEX));
 ALBEDO=pow(grass,vec3(2.2))*(0.94+grain*0.12*detail);
 ROUGHNESS=0.96;
}
