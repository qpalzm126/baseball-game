shader_type canvas_item;
// 遊戲標題：白到金的漸層字，偶爾有一道光掃過。描邊是深色的，不受影響。

uniform float height = 90.0;
varying vec2 at;
varying vec4 ink;

void vertex() {
	at = VERTEX;
	ink = COLOR;
}

void fragment() {
	float light = step(0.5, ink.r);
	float t = clamp(at.y / height, 0.0, 1.0);
	vec3 col = mix(vec3(1.0, 1.0, 0.97), vec3(1.0, 0.86, 0.48), smoothstep(0.30, 0.62, t));
	col = mix(col, vec3(0.98, 0.60, 0.14), smoothstep(0.60, 0.95, t));
	float d = fract((at.x + at.y * 0.5) / 1400.0 - TIME * 0.16);
	col += vec3(0.5) * smoothstep(0.0, 0.02, d) * smoothstep(0.05, 0.02, d);
	COLOR.rgb = mix(COLOR.rgb, col, light);
}
