shader_type spatial;
// 全壘打牆和本壘後方的護墊。UV = (這一塊護墊的 0–1, 離地公尺數)，COLOR 是底色；黃色的是牆頂邊線。
render_mode cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	if (COLOR.r < 0.5) {
		float fw = fwidth(UV.x);
		float side = min(UV.x, 1.0 - UV.x);
		float seam = 1.0 - smoothstep(0.012, 0.03 + fw, side);
		float grime = texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y * 2.0) / 6.0).r;
		c *= (0.86 + 0.28 * grime) * mix(0.72, 1.12, smoothstep(0.0, 0.9, UV.y));   // 靠地面的地方沾了土、比較暗
		c = mix(c, c * 0.45, seam * (1.0 - smoothstep(0.1, 0.4, fw)));
		c = mix(c, vec3(0.20, 0.13, 0.08), 0.35 * (1.0 - smoothstep(0.02, 0.28, UV.y + 0.2 * (grime - 0.5))));
		// 護墊中間微微鼓起來，上緣反一點天光
		c *= 1.0 + 0.22 * smoothstep(0.0, 0.5, side);
	}
	NORMAL = normalize(mix(NORMAL, up, 0.45));      // 背光的那一面也有天光，不會整片黑掉
	ALBEDO = c;
	ROUGHNESS = 0.7;
	SPECULAR = 0.25;
}
