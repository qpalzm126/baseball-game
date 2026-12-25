shader_type spatial;
// 整個球場的地面：草皮、紅土、警戒區和粉筆線都在這裡算，一次畫完。
// 形狀用距離公式算，邊緣可以長出草、磨掉粉筆，遠看也不會閃。座標是世界座標（公尺），本壘在原點，往外野是 -z。
render_mode cull_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;   // R 大塊深淺、G 砂粒、B 草葉
uniform vec3 grass_a : source_color = vec3(0.19, 0.36, 0.12);
uniform vec3 grass_b : source_color = vec3(0.27, 0.46, 0.17);
uniform vec3 base : source_color = vec3(0.56, 0.36, 0.23);
uniform float dry = 1.0;           // 曬黃的程度，人工草皮和月球是 0
uniform vec3 track : source_color = vec3(0.52, 0.35, 0.23);

varying vec3 wpos;

const float RUBBER_Z = -18.44;
const float MOW = 7.0;             // 割草機一趟的寬度

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

// 一條一條的割草紋，邊緣依遠近柔化才不會閃
float stripe(float v) {
	float w = clamp(fwidth(v) * 1.5, 0.03, 0.5);
	return smoothstep(0.5 - w, 0.5 + w, abs(fract(v) - 0.5) * 2.0);
}

float box(vec2 p, vec2 half_size) {
	vec2 d = abs(p) - half_size;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// 粉筆框：框線中心的距離
float frame(vec2 p, vec2 half_size) { return abs(box(p, half_size)); }

void fragment() {
	vec2 q = wpos.xz;
	float px = max(fwidth(q.x), fwidth(q.y));
	float near = 1.0 - smoothstep(0.006, 0.05, px);
	vec2 m = vec2(abs(q.x), q.y);                      // 左右對稱，只算一邊
	float cloud = texture(noise_tex, q / 23.0).r;
	float cloud2 = texture(noise_tex, q / 5.3 + 0.37).r;
	float grain = texture(noise_tex, q / 0.9).g;
	float sand = texture(noise_tex, q.yx / 0.37 + 0.5).g;                 // 更細的一層，近看才不會糊
	float rough = (cloud2 - 0.5) * 0.22 + (grain - 0.5) * 0.20;   // 草和土交界的參差

	// ---- 哪裡是紅土（負的是土）
	float foul = (m.x + q.y) * 0.70711;                // 到界外線的距離，界內是負的
	float arc = max(length(q - vec2(0.0, RUBBER_Z)) - 29.0, foul - 1.1);
	vec2 d = vec2(m.x, q.y + 19.4);
	float diamond = (abs(d.x) + abs(d.y) - 16.1) * 0.70711;      // 內野草皮
	float dirt = max(arc, -diamond);
	dirt = min(dirt, length(q) - 3.96);
	dirt = min(dirt, length(m - vec2(19.4, -19.4)) - 3.1);
	dirt = min(dirt, length(q - vec2(0.0, RUBBER_Z)) - 2.85);
	// 牆前的警戒區。牆的距離跟 wall_radius、outer_wall_radius 是同一條公式
	float deg = degrees(atan(m.x, -q.y));
	float k = min(deg / 45.0, 1.0);
	float wall = deg <= 45.0 ? 99.0 + 23.0 * (1.0 - k * k) : mix(99.0, 24.0, clamp((deg - 45.0) / 90.0, 0.0, 1.0));
	float inside = wall - length(q);
	float edge = max(px, 0.035);
	float is_track = 1.0 - smoothstep(-edge, edge, inside - 4.6 + rough);
	float is_dirt = max(1.0 - smoothstep(-edge, edge, dirt + rough * 0.45), is_track);

	// ---- 草
	float s1 = stripe((q.x + q.y) * 0.70711 / (MOW * 2.0));
	float s2 = stripe((q.x - q.y) * 0.70711 / (MOW * 2.0));
	float mow = diamond < 0.0 ? stripe(q.x / 5.2 + 0.25) : 0.62 * s1 + 0.38 * s2;
	vec3 grass = mix(grass_a, grass_b, mow);
	float blade = texture(noise_tex, vec2(q.x / 0.62, q.y / 0.95)).b - 0.5;
	float tuft = texture(noise_tex, q / 2.1 + 0.2).b - 0.5;
	grass *= 0.86 + 0.28 * cloud + 0.16 * (cloud2 - 0.5) + 0.22 * tuft + 1.05 * blade * near;
	grass = mix(grass, grass * vec3(1.22, 1.06, 0.72), smoothstep(0.52, 0.78, cloud) * 0.45 * dry);   // 有些地方曬得比較黃
	grass *= mix(1.0, 0.72, (1.0 - smoothstep(0.0, 0.16, dirt + rough * 0.45)) * near);           // 草皮邊緣比土高，壓出一條暗邊

	// ---- 土
	vec3 soil = mix(base, track, is_track * step(0.0, dirt));
	float packed = texture(noise_tex, q / 11.0 + 0.6).r;
	soil *= 0.80 + 0.26 * packed + 0.18 * cloud2;
	float emboss = grain - texture(noise_tex, (q + vec2(0.006, 0.009)) / 0.9).g;       // 顆粒朝太陽那一側比較亮
	soil *= 1.0 + near * (0.22 * (grain - 0.5) + 0.42 * emboss);
	soil *= 1.0 + near * 0.26 * (sand - 0.5);
	// 耙子的痕跡繞著投手丘一圈一圈
	soil *= 1.0 + 0.045 * near * sin(length(q - vec2(0.0, RUBBER_Z)) * 30.0 + cloud2 * 9.0);
	// 灑過水、又被踩來踩去的地方顏色深：打擊區、投手丘前緣、壘包之間的跑道
	float worn = 1.0 - smoothstep(0.35, 1.15, length((m - vec2(0.95, 0.05)) / vec2(0.75, 1.0)));
	worn = max(worn, 0.8 * (1.0 - smoothstep(0.2, 0.9, length((q - vec2(0.0, RUBBER_Z + 1.1)) / vec2(0.8, 1.3)))));
	float scuff = smoothstep(0.50, 0.70, texture(noise_tex, q / 1.7 + 0.11).r + 0.3 * (grain - 0.5));
	soil *= 1.0 - worn * (0.10 + 0.22 * scuff) - 0.08 * scuff * near;
	vec3 c = mix(grass, soil, is_dirt);

	// ---- 粉筆線
	float chalk = 1.0;                                 // 到最近一條線邊緣的距離
	if (abs(foul) < 1.0 && q.y < -0.35 && inside > 0.0) {
		chalk = abs(foul + 0.04) - 0.045;
	}
	if (m.x < 2.2 && abs(q.y) < 3.2) {
		chalk = min(chalk, frame(m - vec2(0.976, 0.0), vec2(0.61, 0.915)) - 0.035);           // 打擊區
		if (q.y > 0.9) { chalk = min(chalk, max(frame(q - vec2(0.0, 1.6), vec2(0.55, 0.95)) - 0.035, 0.94 - q.y)); }   // 捕手區
	}
	if (q.y < -10.0 && q.y > -28.0 && m.x > 20.0) {   // 跑壘指導員的框
		vec2 e = m - vec2(23.6, -16.6);
		e = vec2(e.x + e.y, e.y - e.x) * 0.70711;
		chalk = min(chalk, max(frame(e, vec2(1.5, 3.0)) - 0.035, -e.x - 1.4));
	}
	float line = 1.0 - smoothstep(-px * 0.6, px * 0.6 + 0.012, chalk + (grain - 0.5) * 0.05 * near);
	float rubbed = 1.0 - (0.55 * worn + 0.25) * smoothstep(0.42, 0.66, scuff * 0.6 + cloud2 * 0.5) * near;
	c = mix(c, vec3(0.86, 0.86, 0.83) * (0.94 + 0.12 * grain), line * rubbed);

	c = mix(c, vec3(0.05, 0.10, 0.05), step(inside, -3.0));   // 看台後面看不到的地方是樹叢
	ALBEDO = c;
	ROUGHNESS = mix(0.86, 1.0, is_dirt);
	SPECULAR = mix(0.25, 0.08, is_dirt);
}
