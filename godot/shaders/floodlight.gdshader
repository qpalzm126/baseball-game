shader_type spatial;
// 燈塔的燈面（UV2.x = 0）和外圍的光暈（UV2.x = 1，永遠面向鏡頭）。
render_mode unshaded, cull_disabled, fog_disabled, blend_add, depth_draw_never, shadows_disabled;

uniform float night = 0.0;

varying flat float halo;

void vertex() {
	halo = UV2.x;
	if (halo > 0.5) {
		// CUSTOM0 是光暈中心，頂點往鏡頭的右、上方撐開
		vec3 c = (VIEW_MATRIX * MODEL_MATRIX * vec4(CUSTOM0.xyz, 1.0)).xyz;
		VERTEX = (inverse(VIEW_MATRIX * MODEL_MATRIX) * vec4(c + vec3((UV - 0.5) * vec2(38.0, 30.0), 0.0), 1.0)).xyz;
	}
}

void fragment() {
	if (halo > 0.5) {
		float d = length(UV - 0.5) * 2.0;
		float g = pow(max(1.0 - d, 0.0), 2.6);
		ALBEDO = vec3(0.75, 0.86, 1.0) * g * 0.55 * night;
	} else {
		vec2 cell = fract(UV * vec2(8.0, 5.0)) - 0.5;
		float bulb = smoothstep(0.46, 0.30, length(cell));
		ALBEDO = vec3(0.95, 0.98, 1.0) * mix(0.16, 0.45 + 1.6 * bulb, night) * mix(1.0, bulb, 1.0 - night);
	}
}
