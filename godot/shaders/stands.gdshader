shader_type spatial;
// 看台。UV = (沿著看台的公尺數, 沿著剖面的公尺數)，UV2.x 是材質種類，COLOR 是底色。
render_mode cull_disabled, shadows_disabled;

uniform float night = 0.0;         // 0 白天，1 晚上
uniform float party = 0.0;         // 歡呼時燈帶閃動
uniform vec3 ribbon_a : source_color = vec3(0.03, 0.16, 0.42);
uniform vec3 ribbon_b : source_color = vec3(0.98, 0.75, 0.14);

varying flat float part;

const float SEAT = 0.62;
const float AISLE = 9.3;

void vertex() { part = UV2.x; }

void fragment() {
	vec3 c = COLOR.rgb;
	vec2 fw = fwidth(UV);
	float near_u = 1.0 - smoothstep(0.15, 0.6, fw.x / SEAT);
	float m = mod(UV.x, AISLE);
	float edge = max(fw.x, 0.03);
	float aisle = 1.0 - smoothstep(0.5, 0.5 + edge, min(m, AISLE - m));
	vec3 glow = vec3(0.0);
	if (part < 0.5) {
		// 踏面：水泥，走道比較亮
		c *= mix(0.9, 1.18, aisle);
	} else if (part < 1.5) {
		// 立面：椅背一格一格，走道是階梯
		float s = abs(fract(UV.x / SEAT) - 0.5);
		float back = smoothstep(0.46, 0.40, s) * smoothstep(0.16, 0.22, UV.y) * smoothstep(0.86, 0.80, UV.y);
		vec3 seat = c * (0.75 + 0.35 * UV.y);
		vec3 gap = vec3(0.13, 0.15, 0.18);
		vec3 row = mix(mix(gap, seat, 0.62), mix(gap, seat, back), near_u);
		float tread = step(0.5, fract(UV.y / 0.44));
		c = mix(row, vec3(0.42, 0.44, 0.47) * (0.8 + 0.3 * tread), aisle);
	} else if (part < 2.5) {
		c *= 0.92 + 0.08 * step(0.03, abs(fract(UV.x / 4.0) - 0.5));
	} else if (part < 3.5) {
		// 二樓看台前緣的 LED 燈帶
		float run = UV.x / 7.0 - TIME * (0.12 + 0.5 * party);
		float chevron = smoothstep(0.06, 0.03, abs(fract(run + abs(UV.y - 0.55) * 0.12) - 0.5) - 0.12);
		vec3 lit = mix(ribbon_a, ribbon_b, chevron * (0.55 + 0.45 * party));
		c = lit * 0.25;
		glow = lit * mix(0.55, 1.25, max(night, party));
	} else if (part < 4.5) {
		// 屋頂底面：桁架
		float beam = step(abs(fract(UV.x / 5.0) - 0.5), 0.05);
		c = mix(c, vec3(0.50, 0.53, 0.57), beam);
		glow = c * 0.35 * night;
	} else {
		// 包廂玻璃，晚上會透光
		float frame = step(abs(fract(UV.x / 3.0) - 0.5), 0.47) * step(0.25, UV.y) * step(UV.y, 2.3);
		float on = step(0.35, fract(sin(floor(UV.x / 3.0 + 0.5) * 91.7) * 437.5));
		c = mix(vec3(0.24, 0.26, 0.30), vec3(0.05, 0.08, 0.12), frame);
		glow = vec3(1.0, 0.80, 0.48) * frame * on * mix(0.08, 0.75, night);
	}
	NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.35));   // 背光的看台也有一點天光
	ALBEDO = c;
	EMISSION = glow;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
