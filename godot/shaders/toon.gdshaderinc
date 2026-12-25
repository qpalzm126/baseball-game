// 動漫式打光：亮面和暗面分成兩塊，中間只有一點點過渡。
// 暗面不會全黑，而且偏暖或偏冷由 toon_shade 決定。

uniform vec3 toon_shade : source_color = vec3(0.62, 0.52, 0.60);

// 球場的色調對應會把膚色洗得灰白，先把血色加回來。
vec3 warm_skin(vec3 c) {
	return clamp(mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 1.45), vec3(0.0), vec3(1.0));
}

vec3 toon(vec3 normal, vec3 light, vec3 light_color, float attenuation) {
	float lit = smoothstep(-0.02, 0.16, dot(normal, light) + 0.06) * smoothstep(0.25, 0.6, attenuation);
	return light_color / PI * mix(toon_shade * 0.25, vec3(0.75), lit);
}
