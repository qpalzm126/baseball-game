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

varying flat vec2 part;
varying vec3 at;

void vertex() {
	part = UV2;
	at = VERTEX;
	if (part.x < 5.5) {
		// 整張臉幾乎朝同一個方向受光，才不會被切成一半亮一半暗
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 0.15, -1.0), 0.6));
	}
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
		col = hair * mix(0.50, 1.18, smoothstep(0.12, 0.55, v));
		col = mix(col, min(hair * 1.2 + 0.38, vec3(1.0)), smoothstep(0.55, 0.95, v) * 0.8);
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
			if (t.a < 0.18) {
				discard;
			}
			vec3 line = id == 5 ? hair * 0.55 : mix(t.rgb * 0.5, ink, 0.5);
			col = mix(warm_skin(skin), line, smoothstep(0.18, 0.65, t.a));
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
