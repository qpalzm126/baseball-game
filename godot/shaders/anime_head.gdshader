shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// 匯入人物的臉和頭髮（tools/bake_anime.gd 產生）。UV2.x 是部位編號，UV2.y 是頭髮貼圖的第幾層。
// 貼圖只存明暗和形狀，膚色、髮色、瞳色在這裡上。

#include "toon.gdshaderinc"

uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray strands : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 skin : source_color;
uniform vec3 hair : source_color;
uniform vec3 eye_color : source_color;
// 捏角色的調整，全部是 0 就是烤好的原樣
uniform float eye_size;         // −1 細長、1 圓大
uniform float eye_tilt;         // −1 下垂、1 上揚
uniform float brow_tilt;        // −1 溫和、1 英氣
uniform float brow_drop = 0.008;    // 眉毛放低一點，帽簷才不會整條遮掉
uniform float eye_gap;          // −1 靠近、1 分開
uniform float eye_height;       // −1 低、1 高
uniform float brow_height;      // −1 低、1 高
uniform float mouth_size;       // −1 小、1 大
uniform float mouth_height;     // −1 低、1 高
uniform float jaw;              // −1 尖、1 圓
uniform float cheek;            // −1 削瘦、1 圓潤
uniform float blush;
uniform int mark;               // 1 雀斑、2 淚痣、3 眼黑、4 鼻貼
uniform vec3 sway;              // 往下 30 公分的髮尾現在偏了多少（頭的座標），skinned_character.gd 算
uniform vec4 tip : source_color = vec4(0.0);    // 髮尾顏色，a 是多明顯

const vec2 EYE = vec2(0.043, 0.002);
const vec2 MOUTH = vec2(0.0, -0.057);
const vec2 EYE_MOVE = vec2(0.0045, 0.005);     // 眼距、眼睛高低拉到底移動多少（公尺）

varying flat vec2 part;
varying vec3 at;

void vertex() {
	part = UV2;
	at = VERTEX;
	if (part.x > 5.5) {
		float down = clamp((0.02 - VERTEX.y) / 0.30, 0.0, 1.0);
		VERTEX += sway * down * sqrt(down);
	}
	if (part.x < 5.5) {
		float side = VERTEX.x < 0.0 ? -1.0 : 1.0;
		vec2 q = vec2(abs(VERTEX.x), VERTEX.y);
		float front = smoothstep(-0.03, -0.06, VERTEX.z);
		if (part.x > 4.5) {
			q.y += (q.x - EYE.x) * brow_tilt * 0.30 + max(eye_size, 0.0) * 0.004 - brow_drop;
			q += vec2(eye_gap, eye_height) * EYE_MOVE + vec2(0.0, brow_height * 0.007);
		} else {
			// 眼睛周圍的皮膚、眼白、睫毛一起動，才不會裂開
			vec2 d = q - EYE;
			float w = (1.0 - smoothstep(0.7, 1.7, length(d / vec2(0.040, 0.027)))) * front;
			q += d * w * eye_size * (eye_size > 0.0 ? vec2(0.13, 0.26) : vec2(-0.04, 0.24));
			q.y += d.x * w * eye_tilt * 0.17;
			// 正中間不能左右移，不然兩半邊會裂開
			q += vec2(eye_gap * smoothstep(0.0, 0.02, q.x), eye_height) * EYE_MOVE * w;
			vec2 m = q - MOUTH;
			float near_mouth = (1.0 - smoothstep(0.6, 1.6, length(m / vec2(0.032, 0.020)))) * front;
			q += m * near_mouth * mouth_size * vec2(0.30, 0.22);
			q.y += near_mouth * mouth_height * 0.006;
			q.x *= 1.0 + cheek * 0.085 * smoothstep(0.045, 0.0, abs(VERTEX.y + 0.032)) * front;
			q.x *= 1.0 + jaw * (jaw > 0.0 ? 0.20 : 0.22) * smoothstep(-0.02, -0.075, VERTEX.y) * front;
		}
		VERTEX.xy = vec2(q.x * side, q.y);
		// 整張臉幾乎朝同一個方向受光，才不會被切成一半亮一半暗
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 0.15, -1.0), 0.6));
	}
}

// 皮膚上的腮紅和記號，p 是頭的座標
vec3 paint(vec3 col, vec3 p) {
	if (p.z > -0.045) {
		return col;
	}
	vec2 q = vec2(abs(p.x), p.y);
	float rosy = 1.0 - smoothstep(0.2, 1.0, length((q - vec2(0.053, -0.031)) / vec2(0.024, 0.014)));
	col = mix(col, col * vec3(1.0, 0.56, 0.58), rosy * blush);
	float e = fwidth(p.x) + 1e-5;
	if (mark == 1) {
		const vec2 dots[6] = vec2[](vec2(0.018, -0.024), vec2(0.028, -0.029), vec2(0.037, -0.025), vec2(0.046, -0.031), vec2(0.024, -0.036), vec2(0.038, -0.037));
		float near = 1.0;
		for (int i = 0; i < 6; i++) {
			near = min(near, length(q - dots[i]) - (i % 2 == 0 ? 0.0017 : 0.0013));
		}
		col = mix(col, col * vec3(0.72, 0.50, 0.42), 1.0 - smoothstep(-e, e, near));
	} else if (mark == 2) {
		col = mix(col, vec3(0.10, 0.05, 0.05), 1.0 - smoothstep(-e, e, length(p.xy - vec2(0.052, -0.030)) - 0.0019));
	} else if (mark == 3) {
		vec2 d = abs(q - vec2(0.046, -0.032 + (q.x - 0.046) * 0.12)) - vec2(0.015, 0.0036);
		col = mix(col, vec3(0.035), 1.0 - smoothstep(-e, e, length(max(d, 0.0)) - 0.0012));
	} else if (mark == 4) {
		vec2 d = abs(p.xy - vec2(0.0, -0.022)) - vec2(0.019, 0.0040);
		col = mix(col, q.x < 0.0075 ? vec3(0.97, 0.90, 0.80) : vec3(0.90, 0.70, 0.52), 1.0 - smoothstep(-e, e, length(max(d, 0.0)) - 0.0016));
	}
	return col;
}

void fragment() {
	int id = int(part.x + 0.5);
	vec3 col;
	float glow = 0.20;
	vec3 ink = hair * 0.22 + vec3(0.02, 0.01, 0.015);
	if (id == 6) {
		vec4 t = texture(strands, vec3(UV, floor(part.y + 0.5)));
		if (t.a < 0.4) {
			discard;
		}
		// 暗部加深並偏向自己的顏色，亮的那一帶是髮絲光澤
		float v = t.r;
		vec3 hair_here = mix(hair, tip.rgb, tip.a * smoothstep(0.02, -0.09, at.y));
		col = hair_here * mix(0.50, 1.18, smoothstep(0.12, 0.55, v));
		col = mix(col, min(hair_here * 1.2 + 0.38, vec3(1.0)), smoothstep(0.55, 0.95, v) * 0.8);
		// 邊緣壓深，看起來像描過線
		float facing = abs(dot(NORMAL, VIEW));
		col *= mix(0.62, 1.0, smoothstep(0.08, 0.42, facing));
		glow = 0.08;
	} else {
		vec4 t = texture(face, UV);
		if (id == 0) {
			col = mix(ink * 1.6, warm_skin(skin * t.rgb), t.a);
			// 後頸正對著陽光會被洗白，帶一點跟耳朵一樣的血色（身體那一段在 player_body.gdshaderinc）
			col *= mix(vec3(1.0), vec3(0.90, 0.74, 0.64), smoothstep(-0.01, 0.03, at.z) * t.a);
			// 帽簷和瀏海底下的淡影
			col *= mix(vec3(1.0), vec3(0.86, 0.76, 0.80), smoothstep(0.015, 0.05, at.y));
			col = paint(col, at);
		} else if (id == 1) {
			vec3 deep = eye_color * 0.22;
			vec3 light = min(eye_color * 1.25 + 0.22, vec3(1.0));
			col = mix(deep, eye_color, smoothstep(0.08, 0.34, t.r));
			col = mix(col, light, smoothstep(0.36, 0.70, t.r));
			col = mix(col, vec3(1.0), smoothstep(0.25, 0.7, t.g));
			col = mix(vec3(0.95), col, smoothstep(0.1, 0.7, t.a));
			glow = 0.22;
		} else if (id == 2) {
			col = t.rgb * vec3(0.96, 0.97, 1.0);
			glow = 0.18;
		} else if (id == 3) {
			col = t.rgb;
		} else {
			// 眉毛的貼圖很淡，加濃；睫毛太淡的邊緣不畫，才不會有白點
			float ink_here = id == 5 ? min(t.a * 2.2, 1.0) : t.a - 0.2;
			if (ink_here < 0.18) {
				discard;
			}
			vec3 line = id == 5 ? hair * 0.55 : mix(t.rgb * 0.5, ink, 0.5);
			col = mix(warm_skin(skin), line, id == 5 ? smoothstep(0.18, 0.65, ink_here) : smoothstep(0.05, 0.40, ink_here));
		}
	}
	ALBEDO = col * 0.92;
	EMISSION = col * glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (id == 6 && !FRONT_FACING) {
		ALBEDO *= 0.6;
	}
}

void light() {
	DIFFUSE_LIGHT += toon(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION);
}
