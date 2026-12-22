shader_type sky;
render_mode use_half_res_pass;

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(vec3(0.030, 0.034, 0.062), vec3(0.004, 0.006, 0.016), pow(h, 0.45));
	col += vec3(0.055, 0.030, 0.018) * exp(-h * 9.0);
	vec3 cell = floor(EYEDIR * 150.0);
	vec3 f = fract(EYEDIR * 150.0) - 0.5;
	float s = step(0.9965, hash(cell)) * smoothstep(0.32, 0.0, length(f));
	col += vec3(0.75, 0.85, 1.0) * s * 0.55 * smoothstep(0.05, 0.35, h);
	// Sotto l'orizzonte la foschia sfuma nel buio: niente striscia nera in fondo.
	float d = clamp(-EYEDIR.y, 0.0, 1.0);
	COLOR = mix(vec3(0.010, 0.011, 0.014), col, exp(-d * 22.0));
}
