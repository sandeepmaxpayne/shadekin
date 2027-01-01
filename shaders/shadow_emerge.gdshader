shader_type canvas_item;

// Smooth ink-tendril shadow reveal: starts at Kira's feet/back and grows outward
// to materialize Umbra and its curling dark tendrils while she holds the lantern.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * noise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec4 full_col = texture(TEXTURE, UV);
	vec2 uv = UV;

	// Two curved emergence origins from Kira:
	// 1. Feet/ground shadow -> curls left -> lifts upward into Umbra
	// 2. Shoulder/back wisp -> sweeps right -> arches up behind Kira
	float n = fbm(uv * 8.5 + vec2(time_sec * 0.14, -time_sec * 0.22));
	float d_feet = length((uv - vec2(0.50, 0.72)) * vec2(1.05, 1.15));
	float d_curl = length((uv - vec2(0.36, 0.58)) * vec2(1.2, 1.0)) + 0.16;
	float d_umbra = length((uv - vec2(0.37, 0.40)) * vec2(1.15, 1.0)) + 0.30;
	float d_back = length((uv - vec2(0.62, 0.46)) * vec2(1.15, 1.0)) + 0.22;
	float d_eyes = length((uv - vec2(0.367, 0.375)) * vec2(1.6, 1.6)) + 0.52;

	float field = min(min(d_feet, d_curl), min(d_umbra, min(d_back, d_eyes)));
	field += (n - 0.5) * 0.16;

	// Normalize field so progress 0 hides everything and progress 1 reveals 100%
	float front = progress * 1.18 - 0.06;
	float mask = smoothstep(front + 0.075, front - 0.045, field);

	// Subtle glowing cyan-indigo edge right along the creeping shadow front
	float edge = smoothstep(front + 0.08, front, field) * smoothstep(front - 0.08, front, field);
	edge *= smoothstep(0.02, 0.18, progress) * (1.0 - smoothstep(0.86, 1.0, progress));

	// Add warm-to-cyan energy glow on emerging silhouette
	vec3 glow_col = vec3(0.20, 0.86, 0.90) * edge * 0.85;
	vec3 out_rgb = full_col.rgb + glow_col;
	COLOR = vec4(out_rgb, full_col.a * mask);
}
