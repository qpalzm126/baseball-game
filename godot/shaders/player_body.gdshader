shader_type spatial;
// 球員身體：COLOR.a = 1 的頂點是布料（顏色在 COLOR.rgb，線性色彩空間），0 是皮膚（用模型貼圖）。
// 布料把底模的肌肉法線壓平大部分，只留一點起伏當作衣服皺摺。

uniform sampler2D skin_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_roughness : hint_default_white, filter_linear_mipmap;

void fragment() {
	float cloth = COLOR.a;
	ALBEDO = mix(texture(skin_albedo, UV).rgb, COLOR.rgb, cloth);
	ROUGHNESS = mix(texture(skin_roughness, UV).g, 0.82, cloth);
	SPECULAR = mix(0.5, 0.25, cloth);
	NORMAL_MAP = mix(texture(skin_normal, UV).rgb, vec3(0.5, 0.5, 1.0), cloth * 0.8);
	RIM = 0.2;
	RIM_TINT = 0.6;
}
