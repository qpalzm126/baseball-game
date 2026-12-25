shader_type spatial;
// 棒球：兩條紅色縫線。用球面上到縫線曲線的距離畫，轉起來看得出旋轉方向。

uniform float golden = 0.0;   // 1 = 全壘打大賽的黃金球
varying vec3 n;

void vertex() { n = normalize(VERTEX); }

void fragment() {
	// 縫線曲線：把球分成兩片一樣的皮
	float seam = 1.0;
	for (int i = 0; i < 24; i++) {
		float t = 6.28318 * float(i) / 24.0;
		vec3 c = vec3(0.74 * cos(t) + 0.26 * cos(3.0 * t), 0.74 * sin(t) - 0.26 * sin(3.0 * t), 0.877 * sin(2.0 * t) * 0.96);
		float t2 = t + 6.28318 / 24.0;
		vec3 d = vec3(0.74 * cos(t2) + 0.26 * cos(3.0 * t2), 0.74 * sin(t2) - 0.26 * sin(3.0 * t2), 0.877 * sin(2.0 * t2) * 0.96);
		c = normalize(c);
		d = normalize(d);
		vec3 e = d - c;
		float h = clamp(dot(n - c, e) / dot(e, e), 0.0, 1.0);
		seam = min(seam, length(n - c - e * h));
	}
	float w = fwidth(seam) + 0.01;
	float red = 1.0 - smoothstep(0.075, 0.075 + w, seam);
	ALBEDO = mix(mix(vec3(0.95, 0.94, 0.90), vec3(0.97, 0.52, 0.02), golden), vec3(0.72, 0.06, 0.06), red);
	EMISSION = ALBEDO * mix(0.35, 0.9, golden);
	ROUGHNESS = 0.45;
}
