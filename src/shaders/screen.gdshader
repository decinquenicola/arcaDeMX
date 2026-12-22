// Schermi della postazione: grafica animata generata, un disegno per tipo.
shader_type spatial;
uniform int kind = 0;
uniform vec4 tint : source_color = vec4(0.12, 0.75, 1.0, 1.0);
instance uniform float hover = 0.0;
varying vec3 v_pos;

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

void vertex() { v_pos = VERTEX; }

void fragment() {
	vec2 size = kind == 1 ? vec2(0.375, 0.232) : (kind == 2 ? vec2(0.13, 0.72) : vec2(0.50, 0.22));
	vec2 uv = v_pos.xy / size + 0.5;
	vec3 col = vec3(0.006, 0.010, 0.016);
	if (kind == 0) {
		vec2 c = vec2(uv.x * 10.0, uv.y * 5.0);
		vec2 id = floor(c);
		vec2 f = fract(c);
		float on = step(0.45, hash(id.x + id.y * 13.0 + floor(TIME * 0.7) * 3.0));
		float box = step(0.08, f.x) * step(f.x, 0.92) * step(0.12, f.y) * step(f.y, 0.88);
		vec3 hue = 0.5 + 0.5 * cos(6.2831 * (id.x * 0.1 + vec3(0.0, 0.33, 0.67)));
		col += box * mix(vec3(0.03, 0.05, 0.07), mix(tint.rgb, hue, 0.55) * 0.7, on);
	} else if (kind == 1) {
		float x = uv.x * 70.0;
		float h = 0.10 + 0.34 * hash(floor(x) + floor(TIME * 1.5)) * (0.5 + 0.5 * sin(floor(x) * 0.3));
		float bar = step(abs(uv.y - 0.62), h * 0.6) * step(0.25, fract(x));
		col += bar * tint.rgb * 0.9;
		col += step(abs(uv.x - fract(TIME * 0.05)), 0.004) * vec3(1.0, 0.35, 0.2);
		float row = floor(uv.y * 14.0);
		float clip = step(uv.y, 0.30) * step(hash(row) * 0.5, uv.x) * step(uv.x, hash(row) * 0.5 + 0.3) * step(0.15, fract(uv.y * 14.0));
		col += clip * (0.5 + 0.5 * cos(row * 2.0 + vec3(0.0, 2.0, 4.0))) * 0.5;
	} else if (kind == 2) {
		vec2 c = vec2(uv.x * 6.0, uv.y * 36.0);
		vec2 id = floor(c);
		float on = step(0.35, hash(id.x * 7.0 + id.y + floor(TIME * 8.0) * 0.37));
		vec2 f = fract(c) - 0.5;
		col += (1.0 - smoothstep(0.22, 0.34, length(f))) * mix(vec3(0.03), vec3(0.15, 1.0, 0.45), on);
	} else {
		vec2 id = floor(v_pos.xz / 0.040 + 0.5);
		vec3 hue = 0.5 + 0.5 * cos(6.2831 * (id.x * 0.13 + id.y * 0.21 + vec3(0.0, 0.33, 0.67)));
		col = hue * (0.10 + 0.7 * step(0.6, hash(id.x * 5.0 + id.y * 11.0 + floor(TIME * 2.0))));
	}
	ALBEDO = vec3(0.01);
	ROUGHNESS = 0.25;
	EMISSION = col * (0.7 + hover * 0.8);
}
