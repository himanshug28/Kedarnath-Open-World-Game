shader_type spatial;
// Aged grey ashlar stonework for the Kedarnath Temple, drawn in world space
// so the block courses stay the same real-world size on every part (walls,
// tower tiers, plinth, courtyard paving) regardless of each box's UVs.
// block_length / row_height are in metres; swap them per material instance
// (walls use small ashlar blocks, the courtyard uses large paving slabs).

uniform vec3 base_color : source_color = vec3(0.52, 0.50, 0.45);
uniform vec3 joint_color : source_color = vec3(0.23, 0.22, 0.20);
uniform float block_length = 1.15;
uniform float row_height = 0.55;
uniform float base_y = 0.0;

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

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += value_noise(p) * amp;
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec2 puv;
	float top_face = 0.0;
	if (abs(n.y) > 0.65) {
		puv = world_position.xz;
		top_face = 1.0;
	} else if (abs(n.x) > abs(n.z)) {
		puv = vec2(world_position.z, world_position.y);
	} else {
		puv = vec2(world_position.x, world_position.y);
	}

	float row = floor(puv.y / row_height);
	float offset = mod(row, 2.0) * 0.5;
	vec2 cell = vec2(puv.x / block_length + offset, puv.y / row_height);
	vec2 f = fract(cell);
	float joint = smoothstep(0.0, 0.055, f.x) * smoothstep(1.0, 0.945, f.x)
		* smoothstep(0.0, 0.09, f.y) * smoothstep(1.0, 0.91, f.y);
	float block_hash = hash12(vec2(cell.x - offset, row));

	float weathering = fbm(puv * 0.35);
	float grain = fbm(puv * 4.5);
	vec3 stone = base_color * (0.78 + block_hash * 0.34);
	stone *= 0.82 + weathering * 0.38;
	stone *= 0.90 + grain * 0.20;

	// Dark, damp grime creeping up from the base of the walls.
	float grime = smoothstep(2.6, 0.0, world_position.y - base_y) * (1.0 - top_face);
	stone *= 1.0 - grime * 0.35;

	// Faint snow dusting settled on flat ledges and paving.
	float snow_dust = top_face * smoothstep(0.55, 0.85, fbm(puv * 0.22 + 7.0)) * 0.5;
	stone = mix(stone, vec3(0.92, 0.94, 0.97), snow_dust);

	vec3 color = mix(joint_color * (0.85 + grain * 0.3), stone, joint);
	ALBEDO = color;
	ROUGHNESS = 0.94;
	SPECULAR = 0.08;
}
