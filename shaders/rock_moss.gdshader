shader_type spatial;
// Mossy Himalayan rock material: rocky base with green moss on upward faces.

render_mode diffuse_burley;

varying vec3 world_position;
varying vec3 world_normal;

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(world_normal);
	float up = clamp(n.y, 0.0, 1.0);
	float moss_noise = value_noise(world_position.xz * 0.7) * 0.6 + value_noise(world_position.xz * 2.1) * 0.4;
	float moss = smoothstep(0.42, 0.8, up) * smoothstep(0.4, 0.75, moss_noise + up * 0.25);

	vec3 rock = mix(vec3(0.24, 0.23, 0.21), vec3(0.42, 0.4, 0.37), value_noise(world_position.xz * 0.9));
	vec3 moss_color = mix(vec3(0.055, 0.13, 0.04), vec3(0.14, 0.25, 0.08), value_noise(world_position.xz * 1.6 + 7.0));
	ALBEDO = mix(rock, moss_color, moss);
	ROUGHNESS = mix(0.95, 0.9, moss);
	SPECULAR = 0.1;
}
