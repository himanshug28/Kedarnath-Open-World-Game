shader_type spatial;
// Prototype ground shader for the Milestone 2 test environment.
// World-space grass/dirt checker with subtle grid lines for scale reference.
// Replaced by the terrain-blend shader in Milestone 3.

uniform vec3 grass_color : source_color = vec3(0.21, 0.26, 0.14);
uniform vec3 dirt_color : source_color = vec3(0.30, 0.24, 0.17);
uniform vec3 line_color : source_color = vec3(0.55, 0.60, 0.50);
uniform float cell_size = 8.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz / cell_size;
	vec2 grid = abs(fract(p) - 0.5);
	float line = smoothstep(0.47, 0.5, max(grid.x, grid.y));
	float blend = fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 base = mix(grass_color, dirt_color, step(0.55, blend) * 0.65);
	ALBEDO = mix(base, line_color, line * 0.22);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
