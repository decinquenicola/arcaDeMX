// Bagliore della lente: un quadrato rivolto alla camera per ogni luce accesa.
// COLOR.rgb colore * intensita', COLOR.a raggio della lente.
// INSTANCE_CUSTOM.xyz direzione del fascio (mondo), .w semi-angolo coseno.
shader_type spatial;
render_mode blend_add, depth_draw_never, depth_test_disabled, cull_disabled, unshaded, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float haze = 0.6;

varying flat vec3 v_color;
varying flat float v_view_z;
varying vec2 v_uv;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - center;
	float dist = length(to_cam);
	float facing = dot(to_cam / max(dist, 0.001), INSTANCE_CUSTOM.xyz);
	float cone = INSTANCE_CUSTOM.w;
	// Dentro il cono la luce abbaglia, fuori resta un alone debole.
	float glare = smoothstep(cone - 0.10, min(cone + 0.02, 0.9999), facing);
	float side = 0.10 + 0.20 * max(facing, 0.0);
	float amount = facing > -0.15 ? side + glare * 1.6 : 0.0;
	float size = COLOR.a * (3.0 + glare * 13.0) * (1.0 + dist * 0.012);
	v_color = COLOR.rgb * amount;
	vec4 vp = VIEW_MATRIX * vec4(center, 1.0);
	v_view_z = vp.z;
	vp.xy += VERTEX.xy * size * (amount > 0.0 ? 1.0 : 0.0);
	v_uv = VERTEX.xy;
	POSITION = PROJECTION_MATRIX * vp;
}

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_z = depth <= 0.0000001 ? -1.0e6 : vp.z / vp.w;
	if (scene_z > v_view_z + 0.30) { discard; }
	float r = length(v_uv);
	if (r > 1.0) { discard; }
	float core = exp(-r * r * 70.0) * 2.2;
	float halo = pow(1.0 - r, 3.0) * 0.16 * (0.5 + haze);
	float ang = atan(v_uv.y, v_uv.x);
	float rays = pow(max(cos(ang * 3.0), 0.0), 18.0) * exp(-r * 5.0) * 0.35;
	ALBEDO = v_color * (core + halo + rays);
	ALPHA = 1.0;
}
