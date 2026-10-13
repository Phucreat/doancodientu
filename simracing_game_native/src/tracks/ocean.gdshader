shader_type spatial;
varying vec3 world_position;
void vertex() {
    vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    VERTEX.y += sin(p.x * 0.09 + TIME * 0.6) * cos(p.z * 0.065 + TIME * 0.4) * 0.12;
    world_position = p;
}
void fragment() {
    float wave = sin(world_position.x * 0.21 + TIME) * cos(world_position.z * 0.16 - TIME * 0.7);
    NORMAL_MAP = vec3(0.5 + wave * 0.055, 0.5 + sin(world_position.z * 0.3 + TIME) * 0.06, 1.0);
    ALBEDO = mix(vec3(0.035, 0.15, 0.19), vec3(0.065, 0.27, 0.29), wave * 0.5 + 0.5);
    METALLIC = 0.15;
    ROUGHNESS = 0.24;
    SPECULAR = 0.6;
}
