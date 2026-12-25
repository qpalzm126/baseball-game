shader_type canvas_item;
// 修煉場的背景：水墨畫風的天空、三層山、霧、地面和紙紋，整張一次畫完。
// 位置用畫面高度的比例（0 上、1 下）；size 是畫面的單位大小，見 drill.gd。

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 size = vec2(540.0, 960.0);
uniform vec3 sky_a : source_color = vec3(0.96, 0.78, 0.56);
uniform vec3 sky_b : source_color = vec3(0.99, 0.92, 0.82);
uniform vec3 sun_color : source_color = vec3(0.93, 0.42, 0.29);
uniform vec3 sun = vec3(0.78, 0.2, 34.0);          // x、y（比例）、半徑（單位）；半徑 0 = 沒有
uniform vec3 far_color : source_color = vec3(0.72, 0.65, 0.66);
uniform vec3 near_color : source_color = vec3(0.42, 0.48, 0.50);
uniform vec3 mist : source_color = vec3(0.98, 0.90, 0.80);
uniform float hills = 0.5;                          // 山腳的高度
uniform float rise = 0.16;                          // 山有多高（畫面高度的比例）
uniform float ground = 2.0;                         // 地面從哪裡開始，大於 1 = 沒有
uniform vec3 ground_a : source_color = vec3(0.44, 0.56, 0.35);
uniform vec3 ground_b : source_color = vec3(0.30, 0.42, 0.26);
uniform float stars = 0.0;
uniform float seed = 0.0;

float n1(vec2 p) { return texture(noise_tex, p).r; }

void fragment() {
	vec2 u = UV * size;
	float y = UV.y;
	float grain = texture(noise_tex, u / 210.0).g - 0.5;
	float wash = n1(u / 900.0 + seed) - 0.5;
	vec3 c = mix(sky_a, sky_b, smoothstep(0.0, hills, y + wash * 0.10));
	// 淡淡的橫雲
	float cloud = n1(vec2(u.x / 1100.0, u.y / 330.0) + seed + 0.3);
	c = mix(c, mix(sky_b, vec3(1.0), 0.35), smoothstep(0.52, 0.80, cloud) * 0.55 * (1.0 - stars * 0.75));
	if (stars > 0.0) {
		vec2 cell = floor(u / 26.0);
		vec2 jitter = vec2(fract(sin(dot(cell, vec2(12.9, 78.2))) * 4375.5), fract(sin(dot(cell, vec2(39.3, 11.1))) * 2375.5));
		float d = length(fract(u / 26.0) - 0.15 - 0.7 * jitter) * 26.0;
		c += vec3(0.9, 0.9, 1.0) * stars * (1.0 - smoothstep(0.5, 1.5, d)) * step(0.62, jitter.x) * (1.0 - smoothstep(0.2, hills, y));
	}
	if (sun.z > 0.0) {
		float d = length(u - sun.xy * size);
		c = mix(c, sun_color, 0.42 * exp(-max(d - sun.z, 0.0) / (sun.z * 1.5)));
		float disc = 1.0 - smoothstep(sun.z - 1.0, sun.z + 1.0, d);
		c = mix(c, sun_color * (1.0 + 0.10 * wash) + 0.05 * (1.0 - smoothstep(0.0, sun.z, d)), disc);
	}
	// 三層山：越遠越淡，山腳都泡在霧裡
	for (int i = 0; i < 3; i++) {
		float f = float(i) / 2.0;
		float x = u.x / mix(1500.0, 900.0, f) + seed + f * 3.7;
		float peak = n1(vec2(x, 0.13 + f * 0.31)) * 0.75 + n1(vec2(x * 3.1, 0.47)) * 0.25;
		float jag = (texture(noise_tex, vec2(x * 4.0, 0.7)).b - 0.5) * 0.10 + grain * 0.02;
		float top = hills - rise * mix(1.0, 0.35, f) * clamp((peak - 0.22) * 2.0 + jag, 0.0, 1.6) + rise * 0.18 * f;
		float edge = 1.4 / size.y;
		float in_hill = smoothstep(top - edge, top + edge, y);
		float depth = (y - top) / rise;
		vec3 col = mix(far_color, near_color, f);
		// 皴法：順著山勢往下的筆觸，山脊顏色最重
		float stroke = texture(noise_tex, vec2(x * 7.0 + depth * 0.25, depth * 0.22 + f)).b - 0.5;
		col *= 0.90 + 0.65 * stroke * exp(-depth * 1.6) + 0.10 * smoothstep(0.0, 0.25, depth);
		col = mix(col, mist, smoothstep(0.10, 1.05, depth + 0.5 * wash) * mix(0.92, 0.70, f));
		c = mix(c, col, in_hill);
	}
	if (y > ground) {
		float far = (y - ground) / max(1.0 - ground, 0.01);
		float z = 1.0 / (0.12 + far);                  // 越靠近下面越近
		vec2 q = vec2((u.x - size.x * 0.5) * z / 420.0, z * 1.4);
		float patches = n1(q * 0.35 + seed);
		float blades = texture(noise_tex, q * vec2(2.6, 1.3)).b - 0.5;
		c = mix(ground_a, ground_b, clamp(far * 0.8 + (patches - 0.5) * 0.9, 0.0, 1.0));
		c *= 1.0 + 0.42 * blades + 0.10 * grain;
		c = mix(mix(mist, ground_a, 0.55), c, smoothstep(0.0, 0.10, far));
	}
	// 宣紙的紋理和四角壓暗
	c *= 1.0 + 0.055 * grain;
	vec2 e = UV - 0.5;
	c *= 1.0 - 0.32 * dot(e, e);
	COLOR = vec4(c, 1.0);
}
