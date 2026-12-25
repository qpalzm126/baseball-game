shader_type spatial;
// 球的軌跡：中間亮、兩側是柔和的光暈，靠近球的地方最亮。
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float core = 1.0 - smoothstep(0.20, 0.50, x);
	float halo = (1.0 - x) * (1.0 - x) * 0.55;
	ALBEDO = mix(COLOR.rgb, vec3(1.0), core * 0.45 * UV.y);
	ALPHA = COLOR.a * max(core, halo);
}
