shader_type canvas_item;
// 全螢幕頁面的背景：夜晚的球場燈光。COLOR 的透明度就是整張背景的透明度。

uniform vec3 warm : source_color = vec3(1.0, 0.72, 0.36);

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = UV * size / min(size.x, size.y);
	vec2 far = size / min(size.x, size.y);
	vec3 col = mix(vec3(0.075, 0.125, 0.225), vec3(0.020, 0.035, 0.070), smoothstep(0.0, 0.85, UV.y));
	// 兩側的燈塔往場內打
	for (float s = 0.0; s < 2.0; s += 1.0) {
		vec2 at = vec2(s * far.x, -0.06);
		vec2 d = p - at;
		float a = atan(d.y, d.x * (1.0 - 2.0 * s));
		float beam = smoothstep(0.42, 0.0, abs(a - 0.72 - 0.05 * sin(TIME * 0.13 + s * 2.0)));
		col += vec3(0.30, 0.46, 0.78) * beam * exp(-length(d) * 1.5) * 0.30;
		col += warm * exp(-dot(d, d) * 9.0) * 0.16;
	}
	// 斜紋和一道棒球縫線
	float hatch = smoothstep(0.47, 0.5, abs(fract((p.x + p.y) * 14.0) - 0.5));
	col += vec3(0.35, 0.50, 0.80) * hatch * 0.022;
	vec2 e = p - vec2(far.x + 0.28, far.y + 0.10);
	float r = length(e);
	float seam = smoothstep(0.004, 0.001, abs(r - 0.78));
	float stitch = smoothstep(0.034, 0.030, abs(r - 0.78)) * step(0.72, fract(atan(e.y, e.x) * 14.0 + abs(r - 0.78) * 9.0));
	col += vec3(0.55, 0.66, 0.90) * (seam + stitch) * 0.055;
	col *= 1.0 - 0.32 * smoothstep(0.35, 0.75, length(UV - 0.5));
	col += (hash(FRAGCOORD.xy) - 0.5) / 160.0;       // 打散漸層的色階
	COLOR = vec4(col, COLOR.a);
}
