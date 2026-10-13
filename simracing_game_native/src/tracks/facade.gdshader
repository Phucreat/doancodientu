shader_type spatial;
uniform vec4 plaster : source_color = vec4(0.7,0.64,0.52,1.0);
varying vec3 p;
varying vec3 n;
void vertex() { p=VERTEX; n=NORMAL; }
void fragment() {
 float horizontal=abs(n.x)>abs(n.z)?p.z:p.x;
 vec2 cell=fract(vec2(horizontal/2.5,p.y/2.8));
 float panel=step(0.18,cell.x)*step(cell.x,0.82)*step(0.33,cell.y)*step(cell.y,0.86)*(1.0-step(0.6,abs(n.y)));
 float glass=step(0.22,cell.x)*step(cell.x,0.78)*step(0.37,cell.y)*step(cell.y,0.82)*panel;
 float mullion=1.0-smoothstep(0.01,0.025,abs(cell.x-0.5));
 glass*=1.0-mullion;
 float weathering=0.94+0.06*sin(p.y*91.0)*sin(horizontal*79.0);
 ALBEDO=mix(plaster.rgb*weathering,vec3(0.12,0.115,0.095),panel);
 ALBEDO=mix(ALBEDO,vec3(0.065,0.135,0.17),glass);
 METALLIC=glass*0.35;
 ROUGHNESS=mix(0.9,0.2,glass);
}
