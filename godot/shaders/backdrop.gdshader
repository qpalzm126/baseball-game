shader_type spatial;
// 球場外的遠景：一大圈圓筒，上面畫雲、遠山和城市天際線。UV = (繞一圈 0–1, 仰角)。
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, blend_mix;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 horizon : source_color = vec3(0.70, 0.80, 0.90);
uniform vec3 sunlight : source_color = vec3(1.0, 0.96, 0.88);
uniform float night = 0.0;
uniform float clouds = 1.0;

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

// 一排大樓的高度（仰角），x 是第幾度
float tower(float x, float width, float seed, float low, float high) {
	float id = floor(x / width);
	float h = hash(id + seed);
	float gap = step(0.12, hash(id * 1.7 + seed + 3.0));
	return mix(low, high, h * h) * gap;
}

void fragment() {
	float deg = UV.x * 360.0;
	float el = UV.y;
	// 雲：兩層雜訊，越靠近地平線越扁、越淡
	vec2 q = vec2(UV.x * 7.0, 0.55 / (el + 0.16)) ;
	float n = texture(noise, q + vec2(TIME * 0.0009, 0.0)).r * 0.68 + texture(noise, q * vec2(3.0, 2.3) + vec2(TIME * 0.0016, 0.3)).r * 0.32;
	float puff = smoothstep(0.50, 0.70, n) * smoothstep(0.03, 0.22, el) * smoothstep(1.0, 0.72, el);
	float body = smoothstep(0.52, 0.80, n);
	vec3 bright = mix(horizon * 0.9 + 0.12, sunlight, 0.55) ;
	vec3 c = mix(bright * 1.02, mix(horizon, vec3(0.62, 0.68, 0.78) * (1.0 - night), 0.45), body * 0.55);
	c = mix(c, horizon * 0.75 + 0.02, night);
	float a = puff * clouds * mix(0.88, 0.35, night);

	// 遠山
	float ridge = 0.050 + 0.075 * texture(noise, vec2(UV.x * 3.0, 0.13)).r + 0.012 * texture(noise, vec2(UV.x * 17.0, 0.71)).r;
	float aa = fwidth(el) + 0.0005;
	float hill = smoothstep(ridge + aa, ridge - aa, el);
	vec3 far = mix(horizon, vec3(0.20, 0.34, 0.42) * mix(1.0, 0.10, night), 0.50);
	c = mix(c, far, hill);
	a = max(a, hill);

	// 城市：後排淡、前排深，晚上窗戶會亮
	for (int i = 0; i < 2; i++) {
		float f = float(i);
		float w = 1.5 - 0.35 * f;
		float grow = 0.35 + 0.65 * smoothstep(0.35, 0.62, texture(noise, vec2(UV.x * 2.0, 0.4 + f * 0.2)).r);
		float top = tower(deg + f * 0.7, w, 11.0 + f * 40.0, 0.045 - 0.01 * f, 0.185 - 0.06 * f) * grow;
		float b = smoothstep(top + aa, top - aa, el);
		vec3 wall = mix(horizon, vec3(0.24, 0.31, 0.40) * mix(1.0, 0.14, night), 0.55 + 0.2 * f);
		vec2 cell = vec2((deg + f * 0.7) / 0.21, el / 0.0062);
		float pane = step(0.25, fract(cell.x)) * step(0.35, fract(cell.y));
		float on = step(0.62, hash(floor(cell.x) * 3.1 + floor(cell.y) * 57.3 + f * 9.0));
		float detail = 1.0 - smoothstep(0.35, 0.9, fwidth(cell.x));
		// 每棟樓顏色不同、左邊受光，越高越亮；樓頂有一條收邊
		float id = floor((deg + f * 0.7) / w);
		float across = fract((deg + f * 0.7) / w);
		vec3 tint = mix(vec3(0.86, 0.95, 1.08), vec3(1.12, 1.02, 0.90), hash(id * 2.3 + f * 5.0));
		wall *= mix(vec3(1.0), tint * mix(1.16, 0.86, smoothstep(0.60, 0.64, across)) * (0.90 + 0.9 * el), 1.0 - night);
		wall = mix(wall, wall * mix(0.70, 0.80, hash(id + 7.0)), pane * mix(0.45, 1.0, detail) * (1.0 - night));
		wall = mix(wall, wall * 1.18, smoothstep(top - 0.006, top - 0.004, el) * (1.0 - night));
		wall += vec3(1.0, 0.78, 0.45) * mix(0.09, pane * on * 0.85, detail) * night;
		c = mix(c, wall, b);
		a = max(a, b);
	}
	ALBEDO = c;
	ALPHA = a;
}
