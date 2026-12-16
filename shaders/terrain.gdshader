shader_type spatial;
// Himalayan meadow + trekking trail terrain material.
// Everything is procedural (no texture assets): green meadows, exposed rock,
// high snow, and a wide packed dirt/gravel shoulder baked from the trail mask
// in vertex colour R. The stone road itself is a separate continuous mesh
// (scripts/environment/trail_road.gd) laid a few centimetres above this
// surface, so the shoulder only has to blend its edges into the meadow.

uniform vec3 grass_color : source_color = vec3(0.16, 0.34, 0.08);
uniform vec3 grass_dark : source_color = vec3(0.07, 0.18, 0.04);
uniform vec3 meadow_color : source_color = vec3(0.32, 0.46, 0.12);
uniform vec3 dry_grass_color : source_color = vec3(0.36, 0.38, 0.17);
uniform vec3 dirt_color : source_color = vec3(0.30, 0.24, 0.16);
uniform vec3 gravel_color : source_color = vec3(0.45, 0.42, 0.36);
uniform vec3 mud_color : source_color = vec3(0.18, 0.15, 0.11);
uniform vec3 rock_color : source_color = vec3(0.38, 0.40, 0.42);
uniform vec3 rock_dark : source_color = vec3(0.20, 0.22, 0.25);
uniform vec3 snow_color : source_color = vec3(0.90, 0.93, 0.97);
uniform float snow_start = 118.0;
uniform float snow_blend = 24.0;
uniform float trail_strength = 1.0;

varying vec3 world_position;
varying vec3 world_normal;
varying vec3 tint;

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
	tint = COLOR.rgb;
}

void fragment() {
	vec3 n = normalize(world_normal);
	float slope = 1.0 - clamp(n.y, 0.0, 1.0);
	vec2 p = world_position.xz;

	float macro = fbm(p * 0.015);
	float detail = fbm(p * 0.32);
	float fine = value_noise(p * 1.7);
	float moisture = tint.g;

	// --- Meadow ---------------------------------------------------------------
	vec3 grass = mix(grass_dark, grass_color, smoothstep(0.15, 0.85, moisture));
	grass = mix(grass, meadow_color, smoothstep(0.35, 0.8, macro) * 0.65);
	grass = mix(grass, dry_grass_color, smoothstep(0.62, 0.95, macro) * 0.5);
	grass *= 0.82 + detail * 0.36;

	// --- Rock -----------------------------------------------------------------
	float rock_mask = smoothstep(0.32, 0.62, slope + (detail - 0.5) * 0.22);
	vec3 rock = mix(rock_dark, rock_color, detail);
	float strata = sin(world_position.y * 1.35 + fbm(p * 0.05) * 5.0) * 0.5 + 0.5;
	rock *= mix(0.72, 1.12, strata);
	rock *= 0.85 + fine * 0.3;

	vec3 color = mix(grass, rock, rock_mask);

	// --- Snow -----------------------------------------------------------------
	float snow = smoothstep(snow_start, snow_start + snow_blend, world_position.y);
	snow *= 1.0 - smoothstep(0.5, 0.8, slope);
	snow *= smoothstep(0.28, 0.6, detail + 0.15);
	color = mix(color, snow_color, snow);

	// --- Trekking trail: packed dirt/gravel shoulder under the stone road ----
	float trail = tint.r;
	if (trail > 0.01) {
		vec3 shoulder = mix(dirt_color, gravel_color, detail * 0.8 + fine * 0.2);
		shoulder = mix(shoulder, mud_color, smoothstep(0.6, 0.9, fbm(p * 0.2 + 3.0)) * 0.35);
		shoulder *= 0.85 + fine * 0.2;
		color = mix(color, shoulder, smoothstep(0.0, 0.55, trail) * trail_strength);
	}

	ALBEDO = color;
	ROUGHNESS = mix(0.96, 0.7, snow);
	ROUGHNESS = mix(ROUGHNESS, 0.8, trail * 0.5);
	SPECULAR = 0.15;
}
