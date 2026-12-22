// Raggio laser: nastro rivolto alla camera, mai piu' sottile di un pixel e mezzo.
// COLOR.rgb colore, INSTANCE_CUSTOM.x lunghezza.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

uniform sampler3D haze_noise : filter_linear, repeat_enable;
uniform vec3 haze_offset = vec3(0.0);
uniform float haze = 0.6;

varying flat vec3 v_color;
varying vec2 v_uv;
varying vec3 v_world;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 dir = MODEL_MATRIX[1].xyz;
	float len = INSTANCE_CUSTOM.x;
	vec3 p = origin + dir * VERTEX.y * len;
	vec3 to_cam = CAMERA_POSITION_WORLD - p;
	vec3 side = cross(dir, to_cam);
	float sl = length(side);
	side = sl > 1.0e-5 ? side / sl : vec3(1.0, 0.0, 0.0);
	float dist = max(-(VIEW_MATRIX * vec4(p, 1.0)).z, 0.1);
	float px = 2.0 * dist / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float want = 0.022;
	float half_w = max(want, px * 1.6);
	v_color = COLOR.rgb * (want / half_w);
	v_uv = vec2(VERTEX.x, VERTEX.y);
	v_world = p;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p + side * VERTEX.x * half_w, 1.0);
}

void fragment() {
	float core = exp(-v_uv.x * v_uv.x * 7.0);
	float n = textureLod(haze_noise, v_world * vec3(0.12, 0.16, 0.12) + haze_offset, 0.0).r;
	ALBEDO = v_color * core * mix(0.45, 1.5, smoothstep(0.2, 0.8, n)) * (0.25 + haze);
	ALPHA = 1.0;
}
