shader_type spatial;
// 木棒：UV.y 是離握把底幾公尺。木紋、棒身的商標環、棒頭的深色漆。

uniform vec3 wood : source_color = vec3(0.80, 0.58, 0.32);
uniform vec3 paint : source_color = vec3(0.13, 0.08, 0.05);

varying vec3 lp;

void vertex() { lp = VERTEX; }

void fragment() {
	float grain = sin(lp.x * 420.0 + sin(lp.y * 9.0) * 3.0) * 0.5 + 0.5;
	vec3 col = wood * (0.86 + 0.16 * grain);
	float w = fwidth(UV.y) + 1e-4;
	float ring = smoothstep(0.013 + w, 0.013, abs(UV.y - 0.50));
	float ring2 = smoothstep(0.004 + w, 0.004, abs(UV.y - 0.53));
	col = mix(col, paint, max(ring, ring2));
	// 商標
	vec2 q = vec2((UV.x - 0.5) * 0.18, UV.y - 0.62) / vec2(0.018, 0.045);
	float oval = dot(q, q);
	col = mix(col, paint, smoothstep(1.0, 0.92, oval) * smoothstep(0.6, 0.68, oval) + smoothstep(0.3, 0.24, oval) * 0.8);
	ALBEDO = col;
	ROUGHNESS = 0.3;
	CLEARCOAT = 0.5;
	CLEARCOAT_ROUGHNESS = 0.15;
}
