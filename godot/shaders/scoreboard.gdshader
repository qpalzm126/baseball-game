shader_type spatial;
// 計分板的螢幕。離屏畫面沒有 mipmap，縮小時自己取好幾點平均，遠看字才不會碎掉；靠近時看得到一顆一顆的燈。
render_mode unshaded, fog_disabled, shadows_disabled;

uniform sampler2D face : source_color, filter_linear;

void fragment() {
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec3 c = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		for (int j = 0; j < 4; j++) {
			c += texture(face, UV + dx * (float(i) - 1.5) * 0.25 + dy * (float(j) - 1.5) * 0.25).rgb;
		}
	}
	c /= 16.0;
	vec2 cell = UV * vec2(341.0, 128.0);
	float near = 1.0 - smoothstep(0.15, 0.45, fwidth(cell.x));
	float led = 1.0 - smoothstep(0.30, 0.55, length(fract(cell) - 0.5));
	ALBEDO = c * mix(1.0, 0.45 + 0.95 * led, near) + vec3(0.006, 0.009, 0.016);
}
