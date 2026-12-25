shader_type spatial;
// 揚起的塵土：每一團形狀不同，上面受光、下面偏暗，邊緣先散掉。
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;

uniform float light = 1.0;

varying float seed;
varying float worn;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	seed = hash(vec2(float(INSTANCE_ID), 3.1)) * 40.0;
	worn = INSTANCE_CUSTOM.y;
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = noise(UV * 3.2 + seed) * 0.65 + noise(UV * 7.5 - seed) * 0.35;
	float body = 1.0 - smoothstep(0.25, 1.0, length(p) + (n - 0.5) * 0.7);
	body *= smoothstep(worn * 0.55 - 0.1, worn * 0.55 + 0.35, n * 0.6 + body * 0.5);
	float shade = mix(1.16, 0.74, clamp(UV.y * 0.8 + (0.5 - n) * 0.7, 0.0, 1.0));
	ALBEDO = COLOR.rgb * shade * light;
	ALPHA = COLOR.a * body;
}
