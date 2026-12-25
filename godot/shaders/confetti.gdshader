shader_type spatial;
// 彩帶：每張小紙片自己翻轉，轉到正對光的時候閃一下。
render_mode unshaded, cull_disabled, shadows_disabled;

varying float flash;

float hash(float p) {
	return fract(sin(p * 91.7) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID);
	float a = TIME * mix(2.5, 7.0, hash(id)) + id;
	float b = TIME * mix(1.0, 3.0, hash(id + 4.0)) + id * 2.0;
	vec3 v = VERTEX;
	v.y += sin(v.x * 22.0) * 0.012;
	v = vec3(v.x, v.y * cos(a) - v.z * sin(a), v.y * sin(a) + v.z * cos(a));
	v = vec3(v.x * cos(b) + v.z * sin(b), v.y, -v.x * sin(b) + v.z * cos(b));
	vec3 n = vec3(sin(b) * cos(a), -sin(a), cos(b) * cos(a));
	flash = abs(dot(n, normalize(vec3(0.3, 0.8, 0.5))));
	v.x += sin(TIME * 1.7 + id) * 0.18;
	VERTEX = v;
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(0.55, 1.05, flash) + pow(flash, 12.0) * 0.45;
}
