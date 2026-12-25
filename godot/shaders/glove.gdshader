shader_type spatial;
render_mode cull_disabled;
// 棒球手套。頂點色 r 是皮革深淺、g 是皮繩（tools/bake_glove.gd 產生），打光跟球員的身體同一套。
#include "toon.gdshaderinc"

uniform vec3 leather : source_color = vec3(0.55, 0.30, 0.13);
uniform vec3 lace : source_color = vec3(0.86, 0.70, 0.46);

void fragment() {
	float edge = smoothstep(0.05, 0.40, abs(dot(NORMAL, VIEW)));
	ALBEDO = mix(leather * COLOR.r * 1.2, lace, COLOR.g) * mix(0.55, 1.0, edge);
	EMISSION = ALBEDO * 0.10;
	ROUGHNESS = 0.5;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += toon(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION);
	// 皮革的一點光澤
	float shine = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 28.0);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * 0.22 * shine * ATTENUATION;
}
