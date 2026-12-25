shader_type canvas_item;
// 選單上的小插圖：左邊淡出，右邊兩個角是圓的。

uniform vec2 size = vec2(200.0, 100.0);
uniform float radius = 10.0;

varying vec2 at;      // 圖會裁切成滿版，UV 只涵蓋一部分，所以用頂點位置

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 p = at;
	vec2 q = vec2(p.x - (size.x - radius), abs(p.y - size.y * 0.5) - (size.y * 0.5 - radius));
	float d = length(max(q, 0.0)) - radius;
	COLOR.a *= smoothstep(0.0, 0.42, at.x / size.x) * (1.0 - smoothstep(-0.8, 0.8, d));
}
