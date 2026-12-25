shader_type canvas_item;
// 球員卡的底：金屬邊框、背景光束、名字下面的深色底板。圖案全部用算的，放多大都不會糊。
// COLOR 是球員所屬聯盟的顏色；level 是等級（0 N、1 R、2 SR、3 SSR），同等級的卡共用一份材質。

uniform vec3 tint : source_color = vec3(0.4, 0.45, 0.55);
uniform int level = 0;
uniform bool back = false;         // 畫卡背（獎勵還沒翻開時）

const vec2 BASE = vec2(120.0, 156.0);
varying vec2 world;
varying vec3 league;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	league = COLOR.rgb;
}

float box(vec2 p, vec2 a, vec2 b, float r) {
	vec2 h = (b - a) * 0.5;
	vec2 q = abs(p - (a + b) * 0.5) - h + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// 一道斜光掃過整個畫面，經過的卡片依序亮起來
float sweep(vec2 w) {
	float d = fract((w.x + w.y * 0.45) / 1500.0 - TIME * 0.16);
	return smoothstep(0.0, 0.035, d) * smoothstep(0.08, 0.035, d);
}

vec3 metal(vec2 p) {
	float s = 0.5 + 0.5 * sin((p.x * 0.8 + p.y) * 0.052 + 0.6);
	float t = 0.5 + 0.5 * sin((p.x - p.y * 0.7) * 0.11);
	vec3 low = tint * 0.42;
	vec3 high = mix(tint, vec3(1.0), 0.58);
	vec3 c = mix(low, tint, smoothstep(0.0, 0.5, s));
	c = mix(c, high, smoothstep(0.55, 1.0, s) * 0.9);
	if (level == 2) {              // SR：邊框帶一點虹彩
		c = mix(c, vec3(0.35, 0.80, 1.0), t * 0.38);
	}
	if (level == 3) {
		c = mix(c, vec3(1.0, 0.97, 0.80), t * 0.35);
	}
	return c;
}

vec3 art(vec2 p) {
	vec2 c = vec2(60.0, 62.0);
	vec2 d = p - c;
	float r = length(d * vec2(1.0, 0.9));
	vec3 deep = mix(tint, league, 0.25) * 0.20;
	vec3 col = mix(deep, tint * 0.62, smoothstep(112.0, 8.0, r + (p.y - 40.0) * 0.35));
	// 斜紋
	float hatch = smoothstep(0.42, 0.5, abs(fract((p.x + p.y) / 9.0) - 0.5));
	col += tint * hatch * 0.045;
	// 光束
	if (level > 0) {
		float a = atan(d.y, d.x) + (level > 1 ? TIME * 0.07 : 0.3);
		float n = level == 1 ? 7.0 : (level == 2 ? 10.0 : 14.0);
		float ray = smoothstep(0.15, 0.75, 0.5 + 0.5 * sin(a * n));
		ray *= smoothstep(4.0, 34.0, r) * smoothstep(96.0, 40.0, r);
		col += mix(tint, vec3(1.0), 0.25) * ray * (0.10 + 0.07 * float(level));
	}
	// 人物背後的光暈
	col += mix(tint, vec3(1.0), 0.35) * exp(-r * r / 1100.0) * (0.22 + 0.10 * float(level));
	if (level == 3) {              // SSR：閃爍的金粉
		vec2 cell = floor(p / 8.0);
		float h = hash(cell);
		vec2 at = (cell + 0.25 + 0.5 * vec2(hash(cell + 3.1), hash(cell + 7.7))) * 8.0;
		float tw = pow(max(0.0, sin(TIME * 1.6 + h * 40.0)), 6.0);
		col += vec3(1.0, 0.92, 0.62) * step(0.72, h) * tw * smoothstep(1.5, 0.2, length(p - at));
	}
	return col;
}

vec3 back_art(vec2 p, float aa) {
	vec2 d = p - BASE * 0.5;
	vec3 col = mix(vec3(0.03, 0.06, 0.13), vec3(0.09, 0.17, 0.32), smoothstep(90.0, 0.0, length(d)));
	vec2 q = abs(fract(vec2(p.x + p.y, p.x - p.y) / 13.0) - 0.5);
	col += vec3(0.10, 0.16, 0.28) * smoothstep(0.44, 0.5, max(q.x, q.y)) * 0.8;
	float r = length(d);
	col = mix(col, vec3(0.03, 0.05, 0.10), smoothstep(36.0 + aa, 36.0 - aa, r));
	col = mix(col, metal(p), smoothstep(1.6 + aa, 1.6 - aa, abs(r - 35.0)));
	vec3 ball = mix(vec3(0.98, 0.97, 0.93), vec3(0.62, 0.64, 0.70), smoothstep(-20.0, 34.0, d.x * 0.6 + d.y));
	col = mix(col, ball, smoothstep(26.0 + aa, 26.0 - aa, r));
	for (float s = -1.0; s < 2.0; s += 2.0) {       // 兩道縫線
		vec2 e = d - vec2(s * 33.0, 0.0);
		float seam = abs(length(e) - 21.0);
		float stitch = step(0.45, fract(atan(e.y, e.x) * 7.0));
		float in_ball = smoothstep(25.0 + aa, 25.0 - aa, r);
		col = mix(col, vec3(0.80, 0.15, 0.16), smoothstep(0.7 + aa, 0.7 - aa, seam) * in_ball);
		col = mix(col, vec3(0.80, 0.15, 0.16), smoothstep(2.6 + aa, 2.6 - aa, seam) * stitch * in_ball * 0.85);
	}
	return col;
}

void fragment() {
	vec2 p = UV * BASE;
	float aa = max(fwidth(p.x), 0.001) * 0.75;
	float outer = box(p, vec2(0.0), BASE, 10.0);
	float inner = box(p, vec2(4.2), BASE - 4.2, 6.5);
	vec3 col;
	if (back) {
		col = back_art(p, aa);
	} else {
		col = art(p);
		// 底板：上緣斜切，壓一條聯盟色的線
		float edge = p.y - (110.0 - (p.x - 60.0) * 0.05);
		vec3 plate = mix(vec3(0.075, 0.095, 0.145), vec3(0.025, 0.035, 0.06), smoothstep(110.0, 152.0, p.y));
		plate += league * 0.16 * smoothstep(46.0, 0.0, edge) + tint * 0.05;
		col = mix(col, plate, smoothstep(-aa, aa, edge));
		vec3 line = mix(league, vec3(1.0), 0.25) * mix(1.0, 0.35, smoothstep(10.0, 112.0, p.x));
		col = mix(col, line, smoothstep(1.0 + aa, 1.0 - aa, abs(edge)));
	}
	if (level > 1 || back) {
		col += mix(tint, vec3(1.0), 0.6) * sweep(world) * 0.20;
	}
	// 邊框：外側亮、內側暗，看起來有厚度
	col *= 1.0 - 0.55 * smoothstep(-5.0, 0.0, inner);
	vec3 m = metal(p);
	float depth = clamp(-outer / 4.2, 0.0, 1.0);
	m *= mix(1.25, 0.70, depth);
	m += vec3(0.35) * smoothstep(0.35, 0.0, abs(depth - 0.28)) * smoothstep(156.0, 0.0, p.x + p.y * 0.6);
	if (level > 1 || back) {
		m += vec3(0.7) * sweep(world);
	}
	col = mix(col, m, smoothstep(-aa, aa, inner));
	col = mix(col, vec3(0.02, 0.025, 0.04), smoothstep(-1.0 - aa, -1.0 + aa, outer) * 0.75);
	COLOR = vec4(col, smoothstep(aa, -aa, outer));
}
