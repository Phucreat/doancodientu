shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float wetness : hint_range(0.0, 1.0) = 0.0;
varying vec3 world_position;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = world_position.xz;
	float patch = noise(p * 0.14);
	float grain = noise(p * 38.0);
	// Fade subpixel grain instead of making asphalt shimmer in the distance.
	float visible_grain = 1.0 - smoothstep(0.2, 1.0, length(fwidth(p * 38.0)));
	grain = mix(0.5, grain, visible_grain);
	float film = wetness * smoothstep(0.25, 0.8, patch);
	float aggregate = 0.065 + patch * 0.025 + grain * 0.027;
	ALBEDO = vec3(aggregate) * vec3(0.95, 0.98, 1.0) * mix(1.0, 0.53, wetness);
	ROUGHNESS = mix(0.88 + grain * 0.1, 0.17, film);
	METALLIC = 0.0;
	SPECULAR = mix(0.35, 0.65, wetness);
}
