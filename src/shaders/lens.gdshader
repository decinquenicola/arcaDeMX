// Lente: vetro scuro da spenta, sorgente brillante da accesa.
shader_type spatial;
instance uniform vec4 glow : source_color = vec4(0.0);

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.05, 0.055, 0.07);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	EMISSION = glow.rgb * glow.a * mix(1.0, 0.45, f) + vec3(0.02, 0.03, 0.05) * f;
}
