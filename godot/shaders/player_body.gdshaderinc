// 球員身體。CUSTOM0 是靜止姿勢（T-pose、面向 +Z、公尺）的座標，衣服的分界、條紋、背號、隊名
// 都用它逐像素決定，所以邊緣銳利，而且會跟著布料一起彎。模型由 tools/bake_player.gd 產生。

uniform sampler2D atlas : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D folds : filter_linear_mipmap, repeat_enable;

uniform vec3 skin : source_color;
uniform vec3 jersey : source_color;
uniform vec3 pants : source_color;
uniform vec3 trim : source_color;
uniform vec3 socks : source_color;
uniform vec3 shoe : source_color;
uniform vec3 under : source_color;       // 內搭長袖
uniform vec3 glove : source_color;       // 打擊手套
uniform vec3 outline : source_color;     // 背號的外框
uniform vec3 gear : source_color;        // 捕手護具
uniform vec2 sleeves = vec2(0.0);        // 左、右手有沒有穿長袖內搭
uniform float gloved = 0.0;
uniform float pinstripe = 0.0;
uniform float long_pants = 0.0;          // 1 = 褲管蓋到鞋子，0 = 露出長襪
uniform float catcher = 0.0;
uniform float bulk = 0.0;                // 體型：正的比較壯，負的比較瘦（公尺）
uniform float arm_bulk = 0.0;            // 手臂、腿再粗一點或細一點（公尺）
uniform float leg_bulk = 0.0;
uniform float gender = 0.0;              // 1 = 男、-1 = 女、0 = 中性（以前捏的人物）。只有動漫造型用
uniform float dirt = 0.0;                // 0–1，滑壘或飛撲之後弄髒
uniform vec2 digits = vec2(1.0, 7.0);    // 十位、個位；十位是 -1 就只有一個數字
uniform float word = 0.0;                // 隊名在 atlas 的第幾格；-1 是裁判，沒有隊名和背號

varying vec3 rp;

float leg_z(float y) { return mix(-0.088, -0.028, smoothstep(0.25, 0.8, y)); }

// 以 center 為中心、half_width 寬的平滑隆起
float bump(float v, float center, float half_width) { return smoothstep(half_width, 0.0, abs(v - center)); }

void vertex() {
	rp = CUSTOM0.xyz;
	float ax = abs(rp.x);
	float leg = step(ax, 0.3) * smoothstep(0.42, 0.75, rp.y) * smoothstep(1.0, 0.9, rp.y);
	float torso = smoothstep(0.92, 1.05, rp.y) * smoothstep(1.52, 1.4, rp.y) * smoothstep(0.3, 0.18, ax);
	float belly = torso * smoothstep(1.32, 1.12, rp.y) * smoothstep(-0.05, 0.08, rp.z);
	float arm = smoothstep(0.24, 0.32, ax) * smoothstep(0.68, 0.6, ax) * step(1.2, rp.y);
	float push = bulk * (torso * 0.8 + leg * 0.7 + arm * 0.35) + max(bulk, 0.0) * belly * 1.4;
	float shin = step(ax, 0.3) * smoothstep(0.08, 0.12, rp.y) * smoothstep(0.6, 0.55, rp.y) * smoothstep(-0.03, 0.02, rp.z - leg_z(rp.y));
	float chest = smoothstep(1.0, 1.04, rp.y) * smoothstep(1.5, 1.46, rp.y) * smoothstep(0.19, 0.16, ax) * smoothstep(-0.03, 0.01, rp.z);
	push += catcher * (shin * 0.022 + chest * 0.026);
	// 手掌和腳掌不跟著變，手套和鞋子才合
	float whole_leg = step(ax, 0.3) * smoothstep(0.10, 0.20, rp.y) * smoothstep(0.98, 0.88, rp.y);
	push += arm_bulk * arm + leg_bulk * whole_leg;
#ifdef ANIME
	// 底模是壯漢：脖子、肩膀、手臂、手掌收細，才配得上動漫臉
	float neck = smoothstep(1.47, 1.53, rp.y) * smoothstep(0.13, 0.08, ax);
	float shoulder = smoothstep(0.10, 0.17, ax) * smoothstep(0.34, 0.26, ax) * smoothstep(1.32, 1.42, rp.y);
	float limb = smoothstep(0.24, 0.34, ax) * step(1.2, rp.y);
	float shank = step(ax, 0.3) * smoothstep(0.12, 0.2, rp.y) * smoothstep(0.55, 0.45, rp.y);
	push -= neck * mix(0.012, 0.034, smoothstep(1.55, 1.60, rp.y)) + shoulder * 0.010 + limb * mix(0.012, 0.0, smoothstep(0.58, 0.68, ax)) + shank * 0.006;
	float man = max(gender, 0.0);
	float woman = max(-gender, 0.0);
	float body = smoothstep(0.24, 0.19, ax);
	float hips = step(ax, 0.3) * bump(rp.y, 0.92, 0.17);
	float waist = body * bump(rp.y, 1.11, 0.13);
	float upper = body * bump(rp.y, 1.36, 0.16);
	// 男：肩膀、胸背和手臂厚一點，脖子粗一點
	push += man * (shoulder * 0.012 + upper * 0.008 + limb * mix(0.007, 0.0, smoothstep(0.58, 0.68, ax)) + neck * 0.006 + shank * 0.004);
	// 女：肩膀、手臂和小腿細，腰收進去，臀部寬一點
	float bust = (1.0 - catcher) * bump(rp.y, 1.33, 0.10) * bump(ax, 0.075, 0.085) * smoothstep(-0.02, 0.05, rp.z);
	push += woman * (hips * 0.012 - waist * 0.018 + bust * 0.016 - shoulder * 0.006 - limb * mix(0.005, 0.002, smoothstep(0.58, 0.68, ax)) - shank * 0.003);
#endif
	VERTEX += NORMAL * push;
}

float band(float v, float a, float b) {
	float w = fwidth(v) + 1e-5;
	return smoothstep(a - w, a + w, v) * (1.0 - smoothstep(b - w, b + w, v));
}

float above(float v, float a) {
	float w = fwidth(v) + 1e-5;
	return smoothstep(a - w, a + w, v);
}

// 細條紋：繞著身體一圈分成 n 條，轉到側面也一樣寬。p 是離軸心的位置，r 是那一圈的半徑
float stripes(vec2 p, vec2 r, float n) {
	vec2 q = normalize(p / r + vec2(1e-5));
	float turn = n / TAU;
	float w = (length(dFdx(q)) + length(dFdy(q))) * turn + 1e-4;
	float d = abs(fract(atan(q.x, q.y) * turn) - 0.5);
	// 遠到分不出一條一條的時候，淡成平均的顏色，才不會閃
	return mix(1.0 - smoothstep(0.045 - w * 0.7, 0.045 + w * 0.7, d), 0.09, smoothstep(0.35, 0.8, w));
}

// 在 center 為中心、size 大小的範圍印上 atlas 的一格；回傳 (字, 字加外框)
vec2 print_cell(vec2 p, vec2 center, vec2 size, vec4 cell) {
	vec2 q = (p - center) / size + 0.5;
	vec2 inside = step(vec2(0.0), q) * step(q, vec2(1.0));
	vec2 uv = cell.xy + vec2(q.x, 1.0 - q.y) * cell.zw;
	return textureLod(atlas, uv, clamp(log2(max(fwidth(q.x) * cell.z * 1024.0, 1e-4)), 0.0, 5.0)).rg * inside.x * inside.y;
}

vec4 digit_cell(float d) { return vec4(d * 0.0996, 0.0, 0.0996, 0.375); }

vec2 print_number(vec2 p, vec2 center, float w) {
	vec2 size = vec2(w, w * 1.75);
	if (digits.x < 0.0) {
		return print_cell(p, center, size, digit_cell(digits.y));
	}
	vec2 a = print_cell(p, center - vec2(w * 0.47, 0.0), size, digit_cell(digits.x));
	vec2 b = print_cell(p, center + vec2(w * 0.47, 0.0), size, digit_cell(digits.y));
	return max(a, b);
}

void fragment() {
	float ax = abs(rp.x);
	float front = step(-0.025, rp.z);
	bool leg = rp.y < 0.970 && ax < 0.3;
	vec3 col;
	float cloth = 1.0;       // 1 = 布料、0 = 皮膚
	float rough = 0.86;
	float fold = 1.0;

	if (leg) {
		float z = rp.z - leg_z(rp.y);
		float out_x = ax - 0.114;
		float cuff = mix(0.40, 0.125, long_pants);
		col = pants;
		// 側邊滾條
		col = mix(col, trim, band(z, -0.013, 0.013) * step(0.0, out_x));
		if (pinstripe > 0.0) {
			col = mix(col, trim, pinstripe * 0.8 * stripes(vec2(out_x, z), vec2(0.075, 0.085), 12.0));
		}
		float sock = 1.0 - above(rp.y, cuff);
		col = mix(col, socks, sock);
		col = mix(col, pants, band(rp.y, 0.335, 0.35) * sock);
		fold = mix(1.0, 0.25, sock) * (0.7 + 0.8 * smoothstep(0.2, 0.0, abs(rp.y - 0.52)));
		// 球鞋：鞋帶、側邊條紋、白色鞋底
		float shoe_top = 0.118 - 0.25 * max(rp.z + 0.05, 0.0);
		float is_shoe = 1.0 - above(rp.y, max(shoe_top, 0.06));
		if (is_shoe > 0.0) {
			vec3 s = shoe;
			s = mix(s, vec3(0.9), band(abs(fract((rp.z - rp.y * 0.8) * 22.0) - 0.5), -1.0, 0.16) * band(rp.z, -0.09, -0.005) * band(rp.y, 0.03, 0.075));
			s = mix(s, vec3(0.92), band(abs(fract(rp.z * 48.0) - 0.5), -1.0, 0.2) * band(out_x, -0.022, 0.022) * band(rp.z, -0.03, 0.06) * above(rp.y, 0.045));
			s = mix(s, vec3(0.93), 1.0 - above(rp.y, 0.022));
			col = mix(col, s, is_shoe);
			rough = mix(rough, 0.45, is_shoe);
			fold *= 1.0 - is_shoe;
		}
		if (catcher > 0.5) {
			float guard = above(z, -0.012) * band(rp.y, 0.1, 0.575);
			vec3 g = gear;
			g *= 1.0 - 0.45 * band(abs(fract(rp.y * 14.0) - 0.5), -1.0, 0.07) * step(rp.y, 0.46);
			g = mix(g, outline, 0.85 * band(length(vec2(out_x, rp.y - 0.52)), 0.03, 0.037));
			col = mix(col, g, guard);
			rough = mix(rough, 0.35, guard);
			fold *= 1.0 - guard;
		}
	} else {
		col = jersey;
		float sleeve = above(ax, 0.205) * step(1.2, rp.y);
		if (pinstripe > 0.0) {
			float line = stripes(vec2(rp.x, rp.z + mix(0.02, 0.06, smoothstep(1.38, 1.5, rp.y))), vec2(0.17, 0.13), 24.0);
			line = mix(line, stripes(vec2(rp.y - 1.455, rp.z + 0.075), vec2(0.085, 0.078), 12.0), sleeve);
			col = mix(col, trim, pinstripe * 0.8 * line);
		}
		// 袖子接縫
		col *= 1.0 - 0.22 * band(ax, 0.203, 0.207) * step(1.2, rp.y);
		// 前襟：兩條滾邊、扣子
		float placket = front * band(ax, 0.013, 0.0185) * step(rp.y, 1.5);
		col = mix(col, trim, placket);
		col = mix(col, outline * 0.85, front * (1.0 - above(length(vec2(rp.x, (fract(rp.y * 11.0) - 0.5) / 11.0)), 0.0055)) * step(1.03, rp.y));
		// 袖口
		col = mix(col, trim, band(ax, 0.322, 0.332) + band(ax, 0.342, 0.358));
		// 胸前隊名、左腹小背號、背後大背號（號碼跟隊名同一個顏色）
		vec2 ink = vec2(0.0);
		if (word < -0.5) {
			ink = vec2(0.0);
		} else if (front > 0.5) {
			float w = floor(word + 0.5);
			vec4 cell = vec4(mod(w, 2.0) * 0.5, 0.375 + floor(w * 0.5) * 0.207, 0.5, 0.207);
			vec2 p = vec2(rp.x, rp.y - rp.x * 0.09);
			ink = print_cell(p, vec2(0.0, 1.355), vec2(0.37, 0.088), cell);
			ink = max(ink, print_number(rp.xy, vec2(0.082, 1.225), 0.052));
		} else {
			ink = print_number(vec2(-rp.x, rp.y), vec2(0.0, 1.30), 0.135);
		}
		col = mix(col, outline, ink.g);
		col = mix(col, trim, ink.r);
		// 腰帶與帶頭
		// 蹲下時臀部的布料會被拉長，所以用實際的距離量寬度，腰帶才會一樣粗
		vec3 bx = dFdx(VERTEX);
		vec3 by = dFdy(VERTEX);
		vec3 up = (dFdx(rp.y) * cross(by, NORMAL) + dFdy(rp.y) * cross(NORMAL, bx)) / max(abs(dot(bx, cross(by, NORMAL))), 1e-12);
		float belt = band((rp.y - 1.000) / clamp(length(up), 0.3, 1.5), -0.0155, 0.0155);
		col = mix(col, pants, 1.0 - above(rp.y, 0.999));
		vec3 leather = mix(vec3(0.03, 0.03, 0.04), pants * 0.9, band(abs(fract(rp.x * 11.0 + 0.5) - 0.5), 0.38, 0.45));
		leather = mix(leather, vec3(0.75, 0.72, 0.62), front * band(ax, -1.0, 0.02));
		col = mix(col, leather, belt);
		rough = mix(rough, 0.45, belt);
		fold = (0.65 + 0.9 * smoothstep(1.18, 1.05, rp.y) + 0.6 * smoothstep(0.14, 0.2, ax)) * (1.0 - belt);
		// 領口：前面比較低
		float neck = rp.y + 0.42 * max(rp.z + 0.06, 0.0) + 0.3 * max(ax - 0.06, 0.0) * -1.0;
		float collar = step(ax, 0.13);
		col = mix(col, trim, collar * band(neck, 1.532, 1.546));
		float bare = collar * above(neck, 1.546);
		// 手臂
		float s = rp.x > 0.0 ? sleeves.x : sleeves.y;
		float arm = above(ax, 0.36) * step(1.2, rp.y);
		col = mix(col, under, arm);
		fold = mix(fold, 0.35, arm);
		bare = max(bare, arm * (1.0 - s));
		float hand = above(ax, 0.685) * step(1.2, rp.y);
		vec3 gl = mix(glove, trim, band(ax, 0.685, 0.715));
		gl = mix(gl, glove * 0.45, step(0.78, ax) * 0.35);
		col = mix(col, gl, hand);
		bare = mix(bare, 1.0 - gloved, hand);
		fold = mix(fold, 0.2, hand);
		if (catcher > 0.5) {
			float w = 0.15 + 0.02 * smoothstep(1.3, 1.42, rp.y);
			float pad = above(rp.z, -0.005) * (1.0 - above(ax, w)) * band(rp.y, 1.03, 1.475);
			vec3 g = gear;
			g *= 1.0 - 0.45 * band(abs(fract(rp.y * 13.0 + ax * 1.5) - 0.5), -1.0, 0.07);
			g *= 1.0 - 0.45 * band(abs(ax - 0.055), -1.0, 0.004);
			g = mix(g, outline, band(ax, w - 0.014, w));
			col = mix(col, g, pad);
			rough = mix(rough, 0.5, pad);
			fold *= 1.0 - pad * 0.8;
			bare *= 1.0 - pad;
		}
		cloth = 1.0 - bare;
	}
	// 弄髒：膝蓋、大腿側面、胸口沾上紅土
	if (dirt > 0.0) {
		float n = texture(folds, rp.xy * 2.3).b * 0.6 + texture(folds, rp.zy * 5.1).b * 0.4;
		float where = leg ? smoothstep(0.1, 0.35, rp.y) * 0.9 : front * smoothstep(1.5, 1.2, rp.y) * 0.6;
		col = mix(col, vec3(0.30, 0.15, 0.07), cloth * smoothstep(1.0 - dirt * 0.75, 1.15 - dirt * 0.5, n * 0.75 + where * 0.4) * 0.8);
	}
	ALBEDO = mix(skin, col, cloth) * 0.9;
	ROUGHNESS = mix(0.58, rough, cloth);
	SPECULAR = mix(0.4, 0.25, cloth);
#ifdef ANIME
	// 皮膚跟臉同一個算法；邊緣壓深，像描過線
	// 後頸正對著陽光會被洗白，跟耳朵一樣帶一點血色
	vec3 tone = warm_skin(skin) * mix(vec3(1.0), vec3(0.90, 0.74, 0.64), smoothstep(0.0, -0.05, rp.z) * smoothstep(1.36, 1.46, rp.y) * (1.0 - smoothstep(0.09, 0.14, abs(rp.x))));
	ALBEDO = mix(tone * 0.92, ALBEDO, cloth) * mix(0.6, 1.0, smoothstep(0.05, 0.38, abs(dot(NORMAL, VIEW))));
	EMISSION = ALBEDO * mix(0.20, 0.08, cloth);
	SPECULAR = 0.0;
#else
	RIM = 0.2;
	RIM_TINT = 0.6;
#endif

	// 布料皺摺：貼圖存的是斜率，換算成螢幕空間的高度變化再擾動法線
	float side = smoothstep(0.35, 0.75, abs(rp.z + 0.02) * 6.0);
	vec2 uv_a = rp.zy * vec2(3.0, 2.6);
	vec2 uv_b = rp.xy * vec2(2.6, 2.6) + 0.37;
	vec2 slope_a = (texture(folds, uv_a).rg - 0.502) * (1.0 - side);
	vec2 slope_b = (texture(folds, uv_b).rg - 0.502) * side;
	float amp = 0.009 * 48.0 * fold * cloth;
#ifdef ANIME
	amp *= 0.45;
#endif
	float hx = amp * (dot(slope_a, dFdx(uv_a)) + dot(slope_b, dFdx(uv_b)));
	float hy = amp * (dot(slope_a, dFdy(uv_a)) + dot(slope_b, dFdy(uv_b)));
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	vec3 grad = sign(det) * (hx * r1 + hy * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);
}

#ifdef ANIME
void light() {
	DIFFUSE_LIGHT += toon(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION);
}
#endif
