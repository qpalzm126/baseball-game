shader_type canvas_item;
// 圓形頭像：從球員照裡裁出頭和肩膀，外面一圈亮邊。COLOR 是這位球員的代表色。

varying vec3 tint;

void vertex() { tint = COLOR.rgb; }

void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d);
	float aa = fwidth(UV.x);
	vec3 col = mix(mix(tint, vec3(1.0), 0.15) * 0.75, tint * 0.18, smoothstep(0.0, 0.62, length(UV - vec2(0.5, 0.38))));
	vec2 uv = vec2(0.5, 0.42) + d * vec2(0.52, 0.565);
	float shade = textureLod(TEXTURE, uv - vec2(0.02, 0.025), 2.0).a;
	col *= 1.0 - 0.45 * shade;
	vec4 c = texture(TEXTURE, uv);
	vec3 body = mix(c.rgb, c.rgb * c.rgb * (3.0 - 2.0 * c.rgb), 0.45);
	col = mix(col, body, c.a);
	vec3 ring = mix(tint, vec3(1.0), 0.45 - UV.y * 0.55 + 0.1);
	col = mix(col, ring, smoothstep(0.455 - aa, 0.455 + aa, r));
	COLOR = vec4(col, smoothstep(0.5, 0.5 - aa * 1.5, r));
}
