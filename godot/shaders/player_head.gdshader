shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// 整顆頭一個網格：UV2.x 是部位編號（player_parts.gd 的 PART_*），UV 是從頭中心看出去的方位角與仰角（弧度）。
// 五官、鬍子、眼下黑膏、帽徽都用 UV 畫。shadows_disabled：帽簷的影子會把整張臉遮暗。

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform vec3 skin : source_color;
uniform vec3 hair : source_color;
uniform vec3 hat : source_color;
uniform vec3 brim : source_color;
uniform vec3 logo : source_color;
uniform vec3 logo_edge : source_color;
uniform vec3 eye_color : source_color = vec3(0.09, 0.06, 0.05);
uniform float anime = 0.0;         // 1 = 匯入人物的動漫臉（大眼睛）
uniform float glossy = 0.0;        // 1 = 頭盔
uniform float word = 0.0;          // 帽徽字母
uniform float beard = 0.0;         // 0 沒有、1 鬍渣、2 山羊鬍、3 落腮鬍
uniform float eye_black = 0.0;
uniform float brow_weight = 1.0;
uniform float blink_phase = 0.0;
uniform float mood = 0.0;          // 0 微笑、1 專注、2 開心大笑、3 難過
uniform vec2 gaze = vec2(0.0);     // 眼睛看的方向

varying flat float part;

void vertex() { part = UV2.x; }

float ell(vec2 p, vec2 c, vec2 r) { vec2 d = (p - c) / r; return dot(d, d); }

float line(float d, float w) { float a = fwidth(d) + 0.002; return 1.0 - smoothstep(w - a, w + a, abs(d)); }

void fragment() {
	vec3 col = skin;
	float rough = 0.6;
	float glow = 0.10;
	vec2 p = UV;
	int id = int(part + 0.5);
	if (id == 0) {
		vec2 q = vec2(abs(p.x), p.y);
		bool happy = mood > 1.5 && mood < 2.5;
		bool sad = mood > 2.5;
		bool focus = mood > 0.5 && mood < 1.5;
		// 鬍子
		float jaw = smoothstep(-0.18, -0.30, p.y + 0.10 * smoothstep(0.45, 0.95, q.x) * -2.6);
		float mouth_gap = smoothstep(0.9, 1.3, ell(p, vec2(0.0, -0.33), vec2(0.15, 0.055)));
		float full = max(jaw * smoothstep(1.35, 1.2, q.x), line(p.y + 0.225 + 0.5 * p.x * p.x, 0.035) * step(q.x, 0.24)) * mouth_gap;
		float goatee = max((1.0 - smoothstep(0.8, 1.1, ell(p, vec2(0.0, -0.52), vec2(0.17, 0.14)))), line(p.y + 0.225 + 0.5 * p.x * p.x, 0.028) * step(q.x, 0.2)) * mouth_gap;
		float hairy = beard < 0.5 ? 0.0 : (beard < 1.5 ? full * 0.28 : (beard < 2.5 ? goatee * 0.92 : full * 0.95));
		col = mix(col, hair, hairy);
		// 腮紅
		float blush = 1.0 - smoothstep(0.0, 1.0, ell(q, vec2(0.52, -0.2), vec2(0.15, 0.09)));
		col = mix(col, col * vec3(1.25, 0.72, 0.68), blush * (happy ? 0.7 : 0.4));
		// 眼下黑膏
		col = mix(col, vec3(0.02), eye_black * line(q.y + 0.155, 0.026) * step(abs(q.x - 0.33), 0.1));
		// 眼睛：眨眼時壓扁；大笑時瞇成彎月
		float t = fract(TIME * 0.23 + blink_phase);
		float open = 1.0 - smoothstep(0.0, 0.012, t) * (1.0 - smoothstep(0.02, 0.035, t));
		vec2 g = gaze * vec2(0.07, 0.05);
		vec2 ec = vec2(0.31, 0.02);
		vec2 e2 = vec2(abs(p.x - g.x), p.y - g.y);
		if (happy) {
			vec2 m = q - ec + vec2(0.0, 0.05);
			float arc = line(length(m) - 0.095, 0.022) * step(0.0, m.y);
			col = mix(col, eye_color, arc);
		} else if (anime > 0.5) {
			// 動漫眼：上眼線粗、虹膜上深下淺、兩點高光
			vec2 c2 = vec2(0.33, -0.05);
			float h = max((focus ? 0.165 : 0.2) * open, 0.012);
			float shape = ell(q, c2, vec2(0.135, h));
			float a = fwidth(shape) + 0.02;
			float in_eye = 1.0 - smoothstep(1.0 - a, 1.0 + a, shape);
			col = mix(col, vec3(0.97), in_eye);
			vec2 ic = vec2(abs(p.x - g.x), p.y - g.y);
			float iris = ell(ic, c2 + vec2(-0.012, 0.0), vec2(0.098, 0.172));
			float ia = fwidth(iris) + 0.02;
			float in_iris = (1.0 - smoothstep(1.0 - ia, 1.0 + ia, iris)) * in_eye;
			float down = smoothstep(0.12, -0.16, p.y);
			vec3 tint = mix(eye_color * 0.35, min(eye_color * 1.35 + 0.08, vec3(1.0)), down);
			tint = mix(tint, eye_color * 0.25, smoothstep(0.72, 0.95, iris));
			tint = mix(tint, eye_color * 0.12, 1.0 - smoothstep(0.8, 1.1, ell(ic, c2 + vec2(-0.012, 0.0), vec2(0.042, 0.08))));
			col = mix(col, tint, in_iris);
			vec2 hp = vec2(p.x - g.x - sign(p.x) * 0.318, p.y);
			float shine = 1.0 - smoothstep(0.7, 1.1, ell(hp, vec2(0.036, 0.03), vec2(0.032, 0.045)));
			shine = max(shine, 1.0 - smoothstep(0.7, 1.1, ell(hp, vec2(-0.034, -0.12), vec2(0.018, 0.024))));
			col = mix(col, vec3(1.0), shine * in_eye * open);
			float lash = line(shape - 1.0, 0.24) * smoothstep(-0.02, 0.05, p.y - c2.y + 0.05 * step(0.4, q.x) - (1.0 - open) * -0.1);
			col = mix(col, mix(vec3(0.07, 0.05, 0.07), hair * 0.3, 0.4), lash);
			rough = mix(rough, 0.25, in_eye);
		} else {
			float lid = focus ? 0.82 : 1.0;
			float e = ell(e2, ec, vec2(0.082, max(0.125 * open * lid, 0.014)));
			float a = fwidth(e) + 0.02;
			float eye = 1.0 - smoothstep(1.0 - a, 1.0 + a, e);
			float white = 1.0 - smoothstep(1.0 - a, 1.0 + a, ell(q, ec, vec2(0.125, max(0.15 * open * lid, 0.014))));
			col = mix(col, vec3(0.93, 0.93, 0.91), white * open);
			col = mix(col, eye_color, eye);
			float hl = ell(vec2(p.x - g.x, e2.y), vec2(sign(p.x) * 0.31 + 0.028, 0.065), vec2(0.028, 0.034));
			col = mix(col, vec3(1.0), (1.0 - smoothstep(0.7, 1.0, hl)) * eye * open);
			rough = mix(rough, 0.15, max(eye, white) * open);
		}
		// 眉毛
		float bx = q.x - 0.31;
		float tilt = focus ? 0.42 : (sad ? -0.45 : 0.06);
		float by = q.y - ((focus ? 0.21 : 0.255) + anime * 0.05 - 1.3 * bx * bx + tilt * bx);
		col = mix(col, hair * 0.8, line(by, 0.022 * brow_weight) * (1.0 - smoothstep(0.11, 0.13, abs(bx))));
		// 嘴巴
		if (happy) {
			vec2 m = p - vec2(0.0, -0.26);
			float open_mouth = (1.0 - smoothstep(0.92, 1.05, ell(m, vec2(0.0), vec2(0.17, 0.15)))) * step(m.y, 0.0);
			col = mix(col, vec3(0.28, 0.05, 0.06), open_mouth);
			col = mix(col, vec3(0.95), open_mouth * step(-0.045, m.y));
			col = mix(col, vec3(0.75, 0.25, 0.25), open_mouth * (1.0 - smoothstep(0.8, 1.0, ell(m, vec2(0.0, -0.14), vec2(0.09, 0.06)))));
		} else {
			float curve = sad ? -2.2 : (focus ? 0.15 : 2.0);
			float half_w = focus ? 0.085 : 0.125;
			float y = p.y - (-0.345 + curve * p.x * p.x + (sad ? 0.03 : 0.0));
			col = mix(col, vec3(0.30, 0.09, 0.08), line(y, 0.015) * (1.0 - smoothstep(half_w, half_w + 0.02, q.x)));
		}
	} else if (id == 1) {
		col = skin * vec3(0.97, 0.90, 0.88);
	} else if (id == 2) {
		col = hair * (0.85 + 0.3 * smoothstep(-0.4, 0.4, sin(p.x * 42.0 + sin(p.y * 9.0) * 1.5)));
		rough = 0.55;
		glow = 0.03;
	} else if (id == 3 || id == 4 || id == 5) {
		col = id == 3 ? hat : brim;
		rough = glossy > 0.5 ? 0.22 : 0.85;
		glow = 0.03;
		if (id == 3) {
			float seam = abs(fract(p.x / 1.0472 + 0.5) - 0.5) * 1.0472 * cos(p.y);
			if (glossy < 0.5) {
				col *= 1.0 - 0.3 * line(seam, 0.012);
				col *= 1.0 - 0.5 * (1.0 - smoothstep(0.7, 1.1, ell(vec2(abs(seam - 0.32), p.y), vec2(0.0, 0.95), vec2(0.03))));
				// 帽子後面的調整帶
				float back = 3.14159 - abs(p.x);
				float hole = 1.0 - smoothstep(0.92, 1.05, ell(vec2(back, p.y), vec2(0.0, -0.05), vec2(0.42, 0.24)));
				col = mix(col, hair, hole);
				col = mix(col, brim * 0.85, step(p.y, -0.08) * step(back, 0.5));
			} else {
				// 頭盔的通氣孔
				col *= 1.0 - 0.75 * (1.0 - smoothstep(0.7, 1.1, ell(vec2(abs(abs(p.x) - 1.15), p.y), vec2(0.13, 0.62), vec2(0.055, 0.035))));
			}
			// 帽徽
			vec2 k = (vec2(-p.x * cos(p.y), p.y) - vec2(0.0, 0.52)) / vec2(0.52, 0.54) + 0.5;
			if (word > -0.5 && abs(p.x) < 0.8 && k.x > 0.0 && k.x < 1.0 && k.y > 0.0 && k.y < 1.0) {
				vec2 uv = vec2(0.5 + (word + k.x) * 0.0996, 0.789 + (1.0 - k.y) * 0.207);
				vec2 ink = textureLod(atlas, uv, clamp(log2(max(fwidth(k.x) * 102.0, 1e-4)), 0.0, 4.0)).rg;
				col = mix(col, logo_edge, ink.g);
				col = mix(col, logo, ink.r);
			}
		}
	} else if (id == 6) {
		col = vec3(0.10, 0.10, 0.11);
		rough = 0.3;
		METALLIC = 0.6;
		glow = 0.0;
	} else {
		col = hat * 0.5;
		rough = 0.8;
		glow = 0.0;
	}
	ALBEDO = col * 0.9;
	EMISSION = col * glow;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	RIM = 0.2;
	RIM_TINT = 0.6;
	if (!FRONT_FACING) {
		ALBEDO *= 0.45;
	}
}
