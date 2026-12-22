// Fascio di luce volumetrico. Ogni istanza del MultiMesh e' un tronco di cono:
// il fragment calcola ingresso e uscita del raggio di vista e integra la
// densita' lungo il tratto, limitata dalla profondita' della scena.
//
// COLOR.rgb          colore * intensita'
// COLOR.a            tangente del semi-angolo
// INSTANCE_CUSTOM.x  raggio della lente (m)
// INSTANCE_CUSTOM.y  indice gobo (0 = aperto)
// INSTANCE_CUSTOM.z  rotazione gobo (rad)
// INSTANCE_CUSTOM.w  morbidezza del bordo (0 netto .. 1 morbido)
// |colonna Y|        lunghezza geometrica: finisce alla prima superficie
// |colonna X|        portata, la distanza a cui il fascio svanisce
shader_type spatial;
render_mode blend_add, depth_draw_never, depth_test_disabled, cull_front, unshaded, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2DArray gobos : filter_linear_mipmap, repeat_disable;
uniform sampler3D haze_noise : filter_linear, repeat_enable;

uniform float haze = 0.6;
uniform float haze_contrast = 0.6;
uniform vec3 haze_offset = vec3(0.0);
uniform int steps_open = 8;
uniform int steps_gobo = 20;
uniform bool use_noise = true;
// Riflesso sul palco lucido: la geometria e' specchiata su mirror_y e il
// disegno resta solo dove la superficie visibile e' il piano del palco.
uniform bool mirrored = false;
uniform float mirror_y = 0.0;
uniform vec4 mirror_rect = vec4(-8.0, -5.0, 8.0, 5.0);
uniform float mirror_strength = 0.35;

varying flat vec3 v_color;
varying flat float v_tan;
varying flat vec4 v_params;
varying flat vec2 v_range;
varying flat vec3 v_cam;
varying flat mat3 v_to_local;
varying flat vec3 v_origin;
varying vec3 v_local;

void vertex() {
	float r0 = INSTANCE_CUSTOM.x;
	float len = length(MODEL_MATRIX[1].xyz);
	float reach = length(MODEL_MATRIX[0].xyz);
	v_range = vec2(len, reach);
	float y = VERTEX.y * len;
	// 1.09 circoscrive il poligono a 16 lati al cerchio reale.
	float r = (r0 + COLOR.a * y) * 1.09;
	vec3 p = vec3(VERTEX.x * r, y, VERTEX.z * r);
	v_color = COLOR.rgb;
	v_tan = COLOR.a;
	v_params = INSTANCE_CUSTOM;
	mat3 basis = mat3(MODEL_MATRIX[0].xyz / reach, MODEL_MATRIX[1].xyz / len, MODEL_MATRIX[2].xyz);
	v_origin = MODEL_MATRIX[3].xyz;
	if (mirrored) {
		v_origin.y = 2.0 * mirror_y - v_origin.y;
		basis[0].y = -basis[0].y;
		basis[1].y = -basis[1].y;
		basis[2].y = -basis[2].y;
	}
	v_to_local = transpose(basis);
	v_cam = v_to_local * (CAMERA_POSITION_WORLD - v_origin);
	v_local = p;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_origin + basis * p, 1.0);
}

float ign(vec2 px) {
	return fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715))));
}

float gobo_mask(vec2 q, float idx, float rot) {
	float c = cos(rot);
	float s = sin(rot);
	vec2 uv = vec2(c * q.x - s * q.y, s * q.x + c * q.y) * 0.5 + 0.5;
	return textureLod(gobos, vec3(uv, idx), 0.0).r;
}

void fragment() {
	float r0 = v_params.x;
	float k = v_tan;
	float len = v_range.x;
	vec3 o = v_cam;
	vec3 d = normalize(v_local - v_cam);

	// Profondita' della scena convertita in distanza lungo il raggio.
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 view_pos = vp.xyz / vp.w;
	bool sky = depth <= 0.0000001;
	float t_scene = sky ? 1.0e6 : length(view_pos);

	// Intersezione con x^2 + z^2 = (r0 + k y)^2, y in [0, len].
	float ro = r0 + k * o.y;
	float a = d.x * d.x + d.z * d.z - k * k * d.y * d.y;
	float b = o.x * d.x + o.z * d.z - k * d.y * ro;
	float c = o.x * o.x + o.z * o.z - ro * ro;
	float t0 = -1.0e6;
	float t1 = 1.0e6;
	float disc = b * b - a * c;
	if (abs(a) < 1.0e-7) {
		if (abs(b) < 1.0e-9) { discard; }
		float t = -c / (2.0 * b);
		if (b > 0.0) { t1 = t; } else { t0 = t; }
	} else {
		if (disc < 0.0) { if (a > 0.0) { discard; } }
		else {
			float sq = sqrt(disc);
			float ta = (-b - sq) / a;
			float tb = (-b + sq) / a;
			float lo = min(ta, tb);
			float hi = max(ta, tb);
			if (a > 0.0) { t0 = lo; t1 = hi; }
			else {
				// Raggio piu' ripido del cono: l'interno sta fuori da [lo, hi].
				// Tiene il ramo sul lato fisico (raggio positivo).
				float yhi = o.y + d.y * hi;
				if (r0 + k * yhi > 0.0 && d.y > 0.0) { t0 = hi; }
				else { t1 = lo; }
			}
		}
	}
	// Fette di base e fine.
	if (abs(d.y) > 1.0e-6) {
		float ty0 = -o.y / d.y;
		float ty1 = (len - o.y) / d.y;
		t0 = max(t0, min(ty0, ty1));
		t1 = min(t1, max(ty0, ty1));
	} else if (o.y < 0.0 || o.y > len) { discard; }
	t0 = max(t0, 0.0);

	vec3 world_dir = normalize((INV_VIEW_MATRIX * vec4(view_pos, 0.0)).xyz);
	vec3 surf_world = (INV_VIEW_MATRIX * vec4(view_pos, 1.0)).xyz;
	float strength = 1.0;
	if (mirrored) {
		// Oltre la superficie del palco si vede il mondo specchiato.
		if (sky || abs(surf_world.y - mirror_y) > 0.02) { discard; }
		if (surf_world.x < mirror_rect.x || surf_world.x > mirror_rect.z
			|| surf_world.z < mirror_rect.y || surf_world.z > mirror_rect.w) { discard; }
		t0 = max(t0, t_scene);
		float fres = pow(1.0 - clamp(-world_dir.y, 0.0, 1.0), 3.0);
		strength = mirror_strength * mix(0.25, 1.0, fres);
	} else {
		t1 = min(t1, t_scene);
	}

	// Normale ricavata dalla profondita': evita un passaggio di rendering in piu'.
	vec3 surf_normal = cross(dFdx(surf_world), dFdy(surf_world));
	surf_normal *= sign(-dot(surf_normal, world_dir)) / max(length(surf_normal), 1.0e-9);

	float edge = clamp(v_params.w, 0.02, 1.0);
	float gobo = floor(v_params.y + 0.5);
	bool has_gobo = gobo > 0.5;
	float light = 0.0;

	if (t1 > t0) {
		// Tratti corti e morbidi si integrano bene con pochi campioni.
		float r_mid = max(r0 + k * (o.y + d.y * 0.5 * (t0 + t1)), 0.05);
		float thick = (t1 - t0) / r_mid;
		int steps = has_gobo ? clamp(int(6.0 + thick * 5.0), 8, steps_gobo) : clamp(int(3.0 + thick * 1.2), 4, steps_open);
		float seg = (t1 - t0) / float(steps);
		float t = t0 + seg * ign(FRAGCOORD.xy);
		for (int i = 0; i < steps; i++) {
			vec3 p = o + d * t;
			float r = max(r0 + k * p.y, 0.001);
			vec2 q = p.xz / r;
			float rad = length(q);
			float m = 1.0 - smoothstep(1.0 - edge, 1.0, rad);
			if (m > 0.0) {
				if (has_gobo) { m *= gobo_mask(q, gobo, v_params.z); }
				// Energia per sezione con attenuazione dolce sulla distanza.
				float area = r + 0.10;
				float fall = 1.0 / (area * area);
				float y = clamp(p.y / v_range.y, 0.0, 1.0);
				fall *= (1.0 - y * y) * (1.0 - y * y);
				light += m * fall;
			}
			t += seg;
		}
		light *= seg;
		if (use_noise && light > 0.0) {
			vec3 wm = v_origin + transpose(v_to_local) * (o + d * mix(t0, t1, 0.5));
			float n = textureLod(haze_noise, wm * vec3(0.055, 0.085, 0.055) + haze_offset, 0.0).r;
			n = 0.65 * n + 0.35 * textureLod(haze_noise, wm * vec3(0.17, 0.23, 0.17) - haze_offset * 1.7, 0.0).r;
			light *= mix(1.0, smoothstep(0.18, 0.82, n) * 1.7, haze_contrast);
		}
		// Il fumo diffonde soprattutto in avanti: i fasci verso chi guarda brillano.
		float cosang = -d.y;
		float g = 0.45;
		float hg = (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * cosang, 1.5);
		light *= haze * 0.020 * (0.55 + 0.45 * hg) * strength;
	}

	// Disegno del gobo sulle superfici, nitido e senza mappe d'ombra.
	float surface = 0.0;
	// Vale anche per i fasci stretti, che non hanno una luce reale dedicata.
	bool narrow = k < 0.07;
	if ((has_gobo || narrow) && !mirrored && !sky) {
		vec3 lp = v_to_local * (surf_world - v_origin);
		if (lp.y > 0.05 && lp.y < len) {
			float r = r0 + k * lp.y;
			vec2 q = lp.xz / r;
			float rad = length(q);
			if (rad < 1.0) {
				vec3 ln = v_to_local * surf_normal;
				float ndl = max(dot(ln, normalize(-lp)), 0.0);
				float m = 1.0 - smoothstep(1.0 - max(edge, 0.12), 1.0, rad);
				if (has_gobo) { m *= gobo_mask(q, gobo, v_params.z); }
				surface = m * sqrt(ndl) * (narrow ? 0.05 : 0.13) / (r * r + 0.05);
			}
		}
	}

	ALBEDO = v_color * (light + surface);
	ALPHA = 1.0;
}
