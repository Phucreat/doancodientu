shader_type spatial;
varying vec3 world_position;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
    float patch = noise(world_position.xz * 0.045);
    float grain = noise(world_position.xz * 12.0);
    vec3 dry_sand = mix(vec3(0.38, 0.32, 0.20), vec3(0.58, 0.50, 0.34), patch);
    float wet = 1.0 - smoothstep(-1.0, 0.05, world_position.y);
    ALBEDO = dry_sand * mix(0.58, 1.0, 1.0 - wet) * (0.94 + grain * 0.12);
    ROUGHNESS = mix(0.94, 0.5, wet);
}
