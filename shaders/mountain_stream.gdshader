shader_type spatial;
// Animated mountain stream / waterfall water. Fully procedural.

render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 water_color : source_color = vec4(0.16, 0.34, 0.36, 0.68);
uniform vec4 foam_color : source_color = vec4(0.88, 0.94, 0.94, 0.95);
uniform float flow_speed = 0.8;
uniform float foam_amount = 1.0;
uniform float noise_scale = 1.0;

varying vec2 flow_uv;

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
	flow_uv = UV;
}

void fragment() {
	vec2 flow = vec2(0.0, TIME * flow_speed);
	float n1 = value_noise(flow_uv * vec2(5.0, 2.0) * noise_scale + flow);
	float n2 = value_noise(flow_uv * vec2(13.0, 4.0) * noise_scale - flow * 1.6);
	float ripple = n1 * 0.6 + n2 * 0.4;
	float foam = smoothstep(0.66, 0.88, ripple) * foam_amount;

	ALBEDO = mix(water_color.rgb, foam_color.rgb, foam);
	ALPHA = mix(water_color.a, foam_color.a, foam);
	ROUGHNESS = mix(0.06, 0.45, foam);
	METALLIC = 0.05;
	SPECULAR = 0.65;
	EMISSION = foam_color.rgb * foam * 0.08;
}
