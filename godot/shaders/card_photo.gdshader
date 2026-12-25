shader_type canvas_item;
// 球員照：加上陰影、描邊光和一點對比，讓人物從背景裡跳出來；下緣淡進底板。

uniform vec3 tint : source_color = vec3(0.5, 0.55, 0.65);
uniform int level = 0;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float sweep(vec2 w) {
	float d = fract((w.x + w.y * 0.45) / 1500.0 - TIME * 0.16);
	return smoothstep(0.0, 0.035, d) * smoothstep(0.08, 0.035, d);
}

void fragment() {
	vec2 px = vec2(1.0 / 114.0, 1.0 / 105.0);      // 卡片上的一個單位
	vec4 c = texture(TEXTURE, UV);
	float near = 0.0;
	float glow = textureLod(TEXTURE, UV, 4.0).a;      // 縮小很多倍的圖本身就是模糊的光暈
	for (int i = 0; i < 6; i++) {
		vec2 dir = vec2(cos(float(i) * 1.0472), sin(float(i) * 1.0472));
		near += textureLod(TEXTURE, UV + dir * px * 0.9, 0.0).a;
	}
	near = clamp(near * 0.45, 0.0, 1.0);
	float shadow = textureLod(TEXTURE, UV - vec2(3.0, 3.6) * px, 2.0).a * 0.5;
	// 對比和飽和度
	vec3 body = c.rgb;
	body = mix(body, body * body * (3.0 - 2.0 * body), 0.55) * 0.97;
	body = mix(vec3(dot(body, vec3(0.3, 0.59, 0.11))), body, 1.18);
	// 左上打進來的輪廓光
	float rim = clamp(c.a - textureLod(TEXTURE, UV + vec2(-1.7, -1.9) * px, 1.0).a, 0.0, 1.0);
	body += mix(tint, vec3(1.0), 0.55) * rim * 0.55;
	if (level > 1) {
		body += vec3(1.0, 0.98, 0.92) * sweep(world) * 0.24;
	}
	vec3 edge = level == 0 ? vec3(0.03, 0.04, 0.07) : mix(tint, vec3(1.0), 0.5);
	float edge_a = near * (level == 0 ? 0.55 : 0.60 + 0.12 * float(level));
	vec4 o = vec4(vec3(0.01, 0.015, 0.03), shadow);
	float g = glow * 0.10 * float(level);
	o = vec4(mix(o.rgb, edge, g), max(o.a, g));
	o = vec4(mix(o.rgb, edge, edge_a), o.a + edge_a * (1.0 - o.a));
	o = vec4(mix(o.rgb, body, c.a), o.a + c.a * (1.0 - o.a));
	// 圓角和下緣
	vec2 q = abs(UV - 0.5) * vec2(114.0, 105.0) - vec2(57.0, 52.5) + 5.0;
	float corner = length(max(q, 0.0)) - 5.0;
	o.a *= smoothstep(0.6, -0.6, corner) * smoothstep(1.0, 0.94, UV.y);
	COLOR = vec4(o.rgb, o.a * COLOR.a);
}
