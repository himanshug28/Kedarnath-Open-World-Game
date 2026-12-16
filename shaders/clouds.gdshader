shader_type spatial;
// Soft scrolling cloud layer high above the valley. One draw call.

render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform vec4 cloud_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shade_color : source_color = vec4(0.72, 0.78, 0.86, 1.0);
uniform float coverage = 0.4;
uniform float softness = 0.3;
uniform vec2 wind = vec2(0.006, 0.002);
uniform float noise_scale = 10.0;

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
	for (int i = 0; i < 4; i++) {
		v += value_noise(p) * amp;
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV * noise_scale + TIME * wind;
	float n = fbm(uv);
	float n2 = fbm(uv * 2.3 - TIME * wind * 1.6);
	float density = smoothstep(coverage, coverage + softness, n * 0.75 + n2 * 0.35);
	ALBEDO = mix(shade_color.rgb, cloud_color.rgb, density);
	ALPHA = density * 0.55;
}
