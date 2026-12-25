shader_type spatial;
// 觀眾：每人只有一張面向鏡頭的四邊形，人的形狀在這裡畫，比畫模型省很多。
// 每個人的髮型、帽子、衣服、體型和手上的東西都由編號決定；excitement（0–1）決定多激動，main 依歡呼聲大小調整。
// COLOR.rgb 是衣服，COLOR.a 是這一區球迷的主色深淺（帽子和加油棒用）。
render_mode cull_disabled, shadows_disabled;

uniform float excitement = 0.0;

varying flat vec3 shirt;
varying flat vec4 who;     // 膚色、髮色、舉手、頭上的樣子
varying flat vec4 kit;     // 衣服樣式、手上的東西、胖瘦、臉朝左右
varying flat vec4 pose;    // 身體往哪邊歪、轉向哪邊、手怎麼放、一點點隨機
varying vec2 at;

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	float id = float(INSTANCE_ID % 4099);
	float beat = TIME * (7.0 + 4.0 * hash(id));
	float keen = smoothstep(hash(id + 0.5) * 0.7, 1.0, excitement * 1.3);
	float hop = max(0.0, sin(beat + id * 1.73)) * keen;
	who = vec4(hash(id + 1.0), hash(id + 2.0), keen * (0.75 + 0.25 * sin(beat * 1.3)), hash(id + 3.0));
	kit = vec4(hash(id + 4.0), hash(id + 5.0), hash(id + 6.0), (hash(id + 7.0) - 0.5) * 0.09);
	shirt = COLOR.rgb;
	at = VERTEX.xy;
	pose = vec4((hash(id + 9.0) - 0.5) * 0.30, (hash(id + 10.0) - 0.5) * 2.0, hash(id + 11.0), hash(id + 12.0));
	// 只繞垂直軸轉向鏡頭
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 to_cam = normalize(vec3(CAMERA_POSITION_WORLD.x - c.x, 0.0, CAMERA_POSITION_WORLD.z - c.z));
	vec3 right = vec3(to_cam.z, 0.0, -to_cam.x);
	float tall = length(MODEL_MATRIX[1].xyz);
	float sway = 0.025 * sin(TIME * (0.8 + hash(id + 8.0)) + id);
	vec3 w = c + right * (VERTEX.x * tall + sway * VERTEX.y) + vec3(0.0, VERTEX.y * tall + hop * 0.22, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	// 法線幾乎朝上：不管看台在哪一邊都有一樣的光，不會有一整片黑掉
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * normalize(to_cam * 0.45 + vec3(0.0, 1.0, 0.0)));
}

float seg(vec2 q, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(q - a - d * clamp(dot(q - a, d) / dot(d, d), 0.0, 1.0));
}

void fragment() {
	// 每個人坐得不一樣：往旁邊歪、轉向隔壁說話
	float turn = pose.y * abs(pose.y);
	vec2 p = at;
	p.x -= pose.x * (p.y + 0.12) * (1.0 - 0.5 * who.z);
	float soft = fwidth(at.x);
	float fat = mix(0.145, 0.215, kit.z) * (1.0 - 0.20 * abs(turn));
	// 身體：肩膀圓、腰細一點；頭；從放在腿上到高舉的手
	float shoulder = fat - 0.55 * max(p.y - 0.17, 0.0) - 1.6 * max(p.y - 0.245, 0.0);
	float body = max(abs(p.x) - shoulder + 0.10 * max(0.05 - p.y, 0.0), p.y - 0.315);
	float look = kit.w + turn * 0.045;      // 臉朝哪邊
	vec2 h = p - vec2(look * 0.45, 0.435 - 0.02 * pose.w);
	float head = length(h / vec2(0.84, 1.0)) - 0.112;
	float neck = max(abs(p.x) - 0.045, abs(p.y - 0.32) - 0.04);
	vec2 q = vec2(abs(p.x), p.y);
	float one = (kit.y > 0.55 && p.x < 0.0) ? 0.15 : 1.0;      // 有些人只舉一隻手
	float up = who.z * one;
	// 沒舉手的時候：放腿上、抱胸、托腮、看手機、撐膝蓋
	vec2 rest = vec2(0.10, -0.11);
	vec2 bend = vec2(fat + 0.055, 0.03);
	if (pose.z < 0.18) {
		rest = vec2(-0.05, 0.09);
	} else if (pose.z < 0.34) {
		rest = p.x * (pose.w - 0.5) > 0.0 ? vec2(0.055, 0.315) : vec2(-0.02, 0.01);
		bend.x -= 0.02;
	} else if (pose.z < 0.48) {
		rest = vec2(0.035, 0.12);
	} else if (pose.z < 0.66) {
		rest = vec2(0.16, -0.20);
		bend.x += 0.03;
	}
	vec2 elbow = mix(bend, vec2(fat + 0.085, 0.40), up);
	vec2 hand = mix(rest, vec2(fat + 0.02, 0.66), up);
	float upper = seg(q, vec2(fat - 0.02, 0.215), elbow) - 0.052;
	float fore = seg(q, elbow, hand) - 0.037;
	// 腿：坐著，膝蓋朝前，只看得到大腿
	float legs = max(abs(abs(p.x) - 0.085) - 0.075, max(p.y + 0.10, -0.31 - p.y));

	// 頭髮和帽子
	float style = who.w;
	float hair = 1.0;
	if (style < 0.34) {                                       // 棒球帽
		hair = max(length((h - vec2(0.0, 0.012)) / vec2(0.90, 1.0)) - 0.122, 0.030 - h.y);
		hair = min(hair, max(abs(h.x - look * 0.6) - 0.105, abs(h.y - 0.032) - 0.017));
	} else if (style < 0.62) {                                // 短髮
		hair = max(length((h - vec2(0.0, 0.014)) / vec2(0.92, 1.0)) - 0.120, 0.034 + 0.35 * (h.x * sign(look)) - h.y);
	} else if (style < 0.86) {                                // 長髮
		hair = min(length((h - vec2(0.0, 0.014)) / vec2(0.95, 1.0)) - 0.124, max(abs(h.x) - 0.115, abs(h.y + 0.075) - 0.085));
		float face = length((h - vec2(look * 0.4, -0.026)) / vec2(0.80, 1.05)) - 0.082;
		hair = max(hair, -face);
	} else {                                                  // 包頭或光頭
		hair = style < 0.94 ? min(length(h - vec2(0.0, 0.135)) - 0.045, max(length(h / vec2(0.9, 1.0)) - 0.119, 0.04 - h.y)) : 1.0;
	}
	// 手上的東西：加油棒、毛巾、圓扇、飲料
	float item = 1.0;
	vec3 item_col = vec3(1.0);
	vec2 side_hand = vec2(hand.x, hand.y);
	if (kit.y < 0.16) {
		item = seg(q, side_hand, side_hand + mix(vec2(0.02, 0.09), vec2(-0.05, 0.17), up)) - 0.024;
		item_col = COLOR.a > 0.5 ? vec3(0.95, 0.70, 0.08) : vec3(0.85, 0.12, 0.10);
	} else if (kit.y < 0.24 && who.z > 0.3) {
		item = max(abs(p.y - 0.70 - 0.02 * sin(p.x * 14.0 + TIME * 6.0)) - 0.055, abs(p.x) - fat - 0.03);
		item_col = COLOR.a > 0.5 ? vec3(0.05, 0.18, 0.55) : vec3(0.70, 0.08, 0.08);
	} else if (kit.y > 0.93 && p.x > 0.0) {
		item = min(length(p - side_hand - vec2(0.0, 0.11)) - 0.078, seg(p, side_hand, side_hand + vec2(0.0, 0.06)) - 0.012);
		item_col = vec3(0.90, 0.60, 0.06);
	} else if (kit.y > 0.84 && p.x > 0.0) {
		item = max(abs(p.x - side_hand.x) - 0.030, abs(p.y - side_hand.y - 0.04) - 0.05);
		item_col = vec3(0.86);
	}

	float d = min(min(min(body, head), min(upper, fore)), min(min(neck, hair), min(legs, item)));
	if (d > soft * 0.35) { discard; }

	vec3 skin = mix(vec3(0.80, 0.53, 0.37), vec3(0.24, 0.12, 0.07), who.x * who.x * who.x);
	vec3 hair_col = mix(vec3(0.018, 0.013, 0.010), vec3(0.23, 0.11, 0.04), who.y * who.y * who.y);
	vec3 col = mix(vec3(0.05, 0.07, 0.13), vec3(0.24, 0.21, 0.17), step(0.55, kit.z));     // 褲子
	if (body < 0.0) {
		col = shirt;
		float cx = abs(p.x);
		if (kit.x < 0.22) {
			col = mix(shirt, vec3(0.82), step(0.5, fract(p.x * 17.0)) * 0.55);               // 直條紋球衣
			col = mix(col, vec3(0.05, 0.08, 0.2), step(cx, 0.008));
		} else if (kit.x < 0.42) {
			col = mix(shirt, vec3(0.85), step(cx, 0.045 + 0.10 * max(p.y - 0.1, 0.0)));      // 敞開的外套
		} else if (kit.x < 0.60) {
			col = mix(shirt, shirt * 0.35 + 0.02, step(abs(p.y - 0.10), 0.055) * step(cx, 0.085));   // 胸前的字
		} else if (kit.x < 0.72) {
			col = mix(shirt, vec3(0.80), step(0.5, fract(p.y * 9.0)) * 0.6);                 // 橫條紋
		}
		col = mix(col, skin, step(length((p - vec2(0.0, 0.325)) / vec2(1.0, 0.9)), 0.055));  // 領口
		// 光從左上來：身體像圓筒一樣有明暗，下巴和手臂在衣服上有影子，再加一點皺褶
		float round_x = clamp(p.x / max(shoulder, 0.01), -1.0, 1.0);
		col *= 0.62 + 0.52 * sqrt(max(1.0 - (round_x + 0.35) * (round_x + 0.35) * 0.55, 0.0));
		col *= 1.0 - 0.35 * smoothstep(0.10, 0.0, length((p - vec2(0.02, 0.29)) / vec2(1.3, 0.8)));
		col *= 1.0 - 0.38 * smoothstep(0.045, 0.0, min(upper, fore));
		col *= 1.0 + 0.10 * sin(p.y * 46.0 + p.x * 30.0 + pose.w * 40.0) * smoothstep(0.012, 0.004, soft);
	}
	if (upper < 0.0 && body > -0.012) { col = shirt * (kit.x < 0.60 && kit.x > 0.42 ? 0.45 : 0.92) * (0.72 + 0.42 * clamp(-upper / 0.052, 0.0, 1.0)); }
	if (fore < 0.0 && upper > 0.0) { col = (kit.x > 0.22 && kit.x < 0.42) ? shirt * 0.8 : skin;
		col *= 0.74 + 0.40 * clamp(-fore / 0.037, 0.0, 1.0); }
	if (neck < 0.0 && body > 0.0) { col = skin * 0.72; }
	if (head < 0.0) {
		col = skin * (1.08 - 0.42 * smoothstep(-0.01, 0.11, h.x - look * 0.3) - 0.12 * smoothstep(0.0, -0.10, h.y));
		// 夠近才看得到五官
		float detail = 1.0 - smoothstep(0.012, 0.026, soft);
		vec2 e = vec2(abs(h.x - look) - 0.036, h.y + 0.004);
		col = mix(col, vec3(0.02), detail * (1.0 - smoothstep(0.009, 0.014, length(e / vec2(1.0, 1.25)))));
		float mouth = length((h - vec2(look, -0.052)) / vec2(1.6, mix(0.5, 1.5, who.z))) - 0.016;
		col = mix(col, vec3(0.30, 0.05, 0.05), detail * (1.0 - smoothstep(-0.002, 0.004, mouth)) * 0.85);
	}
	if (hair < 0.0) {
		vec3 team = COLOR.a > 0.5 ? vec3(0.03, 0.10, 0.36) : vec3(0.55, 0.05, 0.05);
		col = style < 0.34 ? mix(team, vec3(0.6), step(0.75, who.y)) : hair_col;
		col *= 0.80 + 2.4 * max(h.y - 0.02, 0.0) - 1.2 * max(h.x, 0.0);
	}
	if (item < 0.0) { col = item_col; }
	// 下半身被前排的椅背擋住光
	col *= mix(0.42, 1.0, smoothstep(-0.30, 0.16, p.y));
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
