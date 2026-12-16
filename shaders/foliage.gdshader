shader_type spatial;
// Shared wind + vertex-colour material for trees, shrubs, grass and flowers.
// COLOR.a is the sway weight baked into each vegetation mesh (0 = trunk).

render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float sway_strength = 0.02;
uniform float sway_speed = 1.2;
uniform float brightness = 1.0;

varying vec3 tint;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = COLOR.a;
	float phase = world.x * 0.37 + world.z * 0.23;
	float t = TIME * sway_speed;
	float height_factor = max(VERTEX.y, 0.0);
	VERTEX.x += sin(t + phase) * sway_strength * sway * height_factor;
	VERTEX.z += cos(t * 0.83 + phase * 1.7) * sway_strength * 0.7 * sway * height_factor;
	float variation = 0.88 + fract(sin(dot(world.xz, vec2(12.9898, 78.233))) * 43758.5453) * 0.24;
	tint = COLOR.rgb * variation * brightness;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.92;
	SPECULAR = 0.1;
	BACKLIGHT = tint * 0.25;
}
