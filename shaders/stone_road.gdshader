shader_type spatial;

// Kedarnath-style stone road surface for the continuous trail ribbon.
//
// UV is in metres (U across the road, V along it), so the irregular flagstone
// pattern keeps a constant real-world size and never stretches with the path.
// Thin joints come from the Voronoi F2-F1 distance, slabs get per-stone
// grey/beige tones, hairline cracks, weathering stains, moss in damp joints
// and a subtle procedural normal for surface relief (no texture assets).

uniform vec3 stone_grey : source_color = vec3(0.60, 0.60, 0.57);
uniform vec3 stone_warm : source_color = vec3(0.64, 0.58, 0.47);
uniform vec3 stone_mid : source_color = vec3(0.47, 0.47, 0.44);
uniform vec3 stone_dark : source_color = vec3(0.32, 0.32, 0.30);
uniform vec3 joint_color : source_color = vec3(0.15, 0.14, 0.11);
uniform vec3 moss_color : source_color = vec3(0.19, 0.24, 0.12);
uniform vec3 dirt_color : source_color = vec3(0.30, 0.24, 0.16);
uniform vec3 gravel_color : source_color = vec3(0.45, 0.42, 0.36);
uniform vec2 stone_scale = vec2(2.2, 1.6);
uniform float joint_width = 0.035;
uniform float relief_strength = 1.0;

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

// Jittered-grid Voronoi with the two nearest distances:
// x = F1 (nearest), y = F2 (second nearest), z = cell id hash.
vec3 voronoi_edge(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	vec2 best_id = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = vec2(hash12(n + g), hash12(n + g + 19.19));
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < f1) {
				f2 = f1;
				f1 = d;
				best_id = n + g;
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	return vec3(sqrt(f1), sqrt(f2), hash12(best_id));
}

// Domain-warped slab field: irregular polygon stones instead of round cells.
vec3 slab_field(vec2 uv) {
	vec2 p = uv * stone_scale;
	vec2 warp = vec2(value_noise(p * 0.6), value_noise(p * 0.6 + 13.1)) - 0.5;
	return voronoi_edge(p + warp * 1.15);
}

// Procedural stone relief height used for the normal perturbation.
float stone_height(vec2 uv) {
	vec3 s = slab_field(uv);
	float edge = s.y - s.x;
	return smoothstep(0.0, 0.12, edge) * 0.8 + fbm(uv * 7.0) * 0.1;
}

void fragment() {
	vec2 uv = UV;

	// --- Flagstone layout -----------------------------------------------------
	vec3 slab = slab_field(uv);
	float edge = slab.y - slab.x;
	float joint = 1.0 - smoothstep(0.01, joint_width, edge);
	float bevel = smoothstep(0.0, 0.1, edge);
	float stone_id = slab.z;

	// --- Per-stone colour (grey and warm beige Himalayan stone) --------------
	vec3 base = mix(stone_warm, stone_grey, step(0.5, stone_id));
	base = mix(base, stone_mid, step(0.35, fract(stone_id * 7.13)) * 0.5);
	base = mix(base, stone_dark, step(0.82, stone_id) * 0.6);
	base *= 0.86 + fract(stone_id * 13.7) * 0.26;

	// --- Grain, mottling and weathering --------------------------------------
	float mottle = fbm(uv * 2.3);
	float fine = value_noise(uv * 18.0);
	base *= 0.82 + mottle * 0.3;
	base *= 0.92 + fine * 0.16;
	float stain = smoothstep(0.55, 0.9, fbm(uv * 0.55 + 3.0));
	base = mix(base, base * 0.72, stain * 0.5);

	// Hairline cracks inside the slabs.
	vec3 crack = voronoi_edge(uv * stone_scale * 2.6 + 17.0);
	float crack_line = 1.0 - smoothstep(0.0, 0.018, crack.y - crack.x);
	crack_line *= (1.0 - joint) * bevel;
	base = mix(base, stone_dark * 0.55, crack_line * 0.45);

	// Broad worn tone variation across the whole road.
	base *= 0.9 + fbm(uv * 0.35 + 8.0) * 0.2;

	// Damp joints with a hint of moss.
	float damp = COLOR.b;
	vec3 joint_col = mix(joint_color, moss_color, damp * smoothstep(0.4, 0.9, mottle) * 0.6);
	base = mix(base, joint_col, joint);
	base *= mix(1.0, 0.9, joint);

	// Slightly polished centre where pilgrims walk.
	float polish = smoothstep(1.7, 0.0, abs(uv.x));
	base = mix(base, base * 0.94, polish * 0.4);

	// Step-course shading on the steeper sections (COLOR.g is the slope mask).
	float course = fract(uv.y / 1.15);
	float riser = smoothstep(0.82, 1.0, course) * COLOR.g;
	base = mix(base, base * 0.55, riser * 0.7);
	base = mix(base, base * 1.08, smoothstep(0.0, 0.5, course) * COLOR.g * 0.4);

	// --- Blend the edges into the dirt/gravel shoulder ------------------------
	float edge_blend = 1.0 - smoothstep(0.0, 0.35, COLOR.r);
	vec3 verge = mix(dirt_color, gravel_color, mottle);
	ALBEDO = mix(base, verge, edge_blend);

	// --- PBR ------------------------------------------------------------------
	float rough = mix(0.92, 0.72, bevel) * mix(1.0, 0.8, damp);
	rough = mix(rough, 0.95, joint);
	ROUGHNESS = clamp(rough, 0.35, 1.0);
	SPECULAR = 0.18;
	AO = mix(0.75, 1.0, bevel) * mix(1.0, 0.88, joint);

	// --- Subtle relief (procedural normal from the stone height gradient) ----
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float eps = 0.02;
	float h0 = stone_height(uv);
	float hu = stone_height(uv + vec2(eps, 0.0));
	float hv = stone_height(uv + vec2(0.0, eps));
	vec2 grad = clamp(vec2(hu - h0, hv - h0) / eps, vec2(-1.5), vec2(1.5));
	vec3 bumped = normalize(world_n + vec3(-grad.x, 0.0, -grad.y) * relief_strength * 0.35);
	NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);
}
