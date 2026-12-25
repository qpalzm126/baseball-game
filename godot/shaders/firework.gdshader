shader_type spatial;
// 一發煙火：每顆火花是一條會拖尾的光帶，位置直接用時間算出來，整發只要畫一次。
// 網格：NORMAL 是火花飛的方向，UV 是（左右, 尾到頭），UV2 是（亂數, 0 火花 / 1 中心的光暈）。
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float age = -1.0;       // 秒；小於 0 是還在往上升
uniform float life = 2.4;
uniform float radius = 26.0;
uniform float gravity = 4.0;
uniform float tail = 0.36;      // 尾巴有多長（秒）
uniform float width = 0.62;
uniform float ring = 0.0;       // 1：排成一圈
uniform vec3 axis = vec3(0.0, 1.0, 0.0);
uniform float inner = 0.0;      // 這個比例的火花飛得比較近，用第二個顏色
uniform float climb = 34.0;     // 從多低的地方升上來
uniform vec3 color_a : source_color = vec3(1.0);
uniform vec3 color_b : source_color = vec3(1.0);
uniform float confetti = 0.0;

varying vec3 tint;
varying float bright;
varying float glow;

float hash(float p) {
	return fract(sin(p * 127.1) * 43758.5453);
}

vec3 place(vec3 dir, float reach, float t) {
	return dir * reach * (1.0 - exp(-2.6 * t)) - vec3(0.0, gravity * t * t * 0.5, 0.0);
}

void vertex() {
	float id = UV2.x;
	glow = UV2.y;
	vec3 dir = NORMAL;
	vec3 flat_dir = normalize(dir - axis * dot(dir, axis) + vec3(0.0001));
	dir = normalize(mix(dir, flat_dir, ring));
	bool core = hash(id + 3.7) < inner;
	float reach = radius * (0.90 + 0.16 * hash(id + 1.3)) * (core ? 0.52 : 1.0);
	tint = core ? color_b : color_a;
	if (confetti > 0.5) {
		tint = clamp(abs(fract(hash(id + 9.1) + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.15, 1.0);
	}
	vec3 at;
	vec3 along;
	float wide;
	if (glow > 0.5) {
		at = vec3(0.0);
		float flash = age < 0.0 ? 0.0 : exp(-age * 3.2);
		bright = flash * 0.75;
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		vec3 up = INV_VIEW_MATRIX[1].xyz;
		VERTEX = (right * (UV.x - 0.5) + up * (UV.y - 0.5)) * radius * 2.0 * (flash > 0.01 ? 1.0 : 0.0);
	} else {
		if (age < 0.0) {
			// 升空：只有第一顆看得到，其他先收起來
			float t = age - (1.0 - UV.y) * 0.16;
			at = vec3(0.35 * sin(t * 26.0) * -t, -climb * t * t * 2.0, 0.0);
			along = vec3(0.0, 1.0, 0.0);
			wide = id < 0.5 ? width * 0.8 * UV.y : 0.0;
			tint = vec3(1.0, 0.86, 0.62);
			bright = UV.y * 0.9;
		} else {
			float t = max(age - (1.0 - UV.y) * tail * (1.0 + age * 0.5), 0.0);
			at = place(dir, reach, t);
			along = normalize(place(dir, reach, t + 0.03) - at);
			float left = 1.0 - smoothstep(0.55, 1.0, age / (life * (0.80 + 0.20 * hash(id + 5.5))));
			float twinkle = mix(1.0, 0.35 + 0.65 * step(0.45, fract(age * 9.0 + hash(id))), smoothstep(0.45, 0.7, age / life));
			wide = left > 0.0 ? width * (0.25 + 0.75 * UV.y) : 0.0;
			bright = left * twinkle * pow(UV.y, 1.4);
			tint = mix(tint, vec3(1.0), exp(-age * 9.0) + 0.55 * smoothstep(0.80, 1.0, UV.y));
		}
		vec3 eye = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(at, 1.0)).xyz;
		VERTEX = at + normalize(cross(along, eye) + vec3(0.00001)) * wide * (UV.x * 2.0 - 1.0);
	}
}

void fragment() {
	float soft;
	if (glow > 0.5) {
		float r = length(UV - 0.5) * 2.0;
		soft = pow(max(1.0 - r, 0.0), 2.2);
	} else {
		float x = abs(UV.x * 2.0 - 1.0);
		// 頭是圓的
		float tip = max(UV.y - 0.88, 0.0) / 0.12;
		soft = 1.0 - smoothstep(0.35, 1.0, length(vec2(x, tip)));
	}
	ALBEDO = tint * 1.35;
	ALPHA = clamp(soft * bright, 0.0, 1.0);
}
