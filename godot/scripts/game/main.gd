extends Node3D
## 主場景。打擊：投手投球 → 玩家瞄準與揮棒；投球：玩家選球種、瞄準、抓出手時機 → AI 打者判斷與揮棒。
## 比賽模式把兩者串起來：玩家是主隊，上半局投球、下半局打擊。
## 球打進場內之後交給 PlaySim 一次算完守備與跑壘，再由 Squad 照著播放。

const BallPhysics := preload("res://scripts/physics/ball_physics.gd")
const PitchLibrary := preload("res://scripts/physics/pitch_library.gd")
const BatModel := preload("res://scripts/physics/bat_model.gd")
const Contact := preload("res://scripts/physics/contact.gd")
const BatterBody := preload("res://scripts/physics/batter_body.gd")
const PitchPlan := preload("res://scripts/sim/pitch_plan.gd")
const MindGame := preload("res://scripts/sim/mind_game.gd")
const PitchControl := preload("res://scripts/sim/pitch_control.gd")
const WindowSize := preload("res://scripts/game/window_size.gd")
const BatView := preload("res://scripts/sim/bat_view.gd")
const FieldBuilder := preload("res://scripts/game/field_builder.gd")
const Sfx := preload("res://scripts/game/sfx.gd")
const Hud := preload("res://scripts/game/hud.gd")
const Trail := preload("res://scripts/game/ball_trail.gd")
const PitchPath := preload("res://scripts/game/pitch_path.gd")
const Character := preload("res://scripts/game/skinned_character.gd")
const Poses := preload("res://scripts/game/poses.gd")
const Menu := preload("res://scripts/game/menu.gd")
const PlaySim := preload("res://scripts/sim/play_sim.gd")
const GameState := preload("res://scripts/sim/game_state.gd")
const Victory := preload("res://scripts/game/victory.gd")
const Fireworks := preload("res://scripts/game/fireworks.gd")
const StarTeam := preload("res://scripts/modes/star_team.gd")
const DerbyTargets := preload("res://scripts/game/derby_targets.gd")
const Squad := preload("res://scripts/game/squad.gd")
const CardRules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const TeamScreen := preload("res://scripts/game/team_screen.gd")
const BatMesh := preload("res://scripts/game/bat_mesh.gd")
const BatterMotion := preload("res://scripts/game/batter_motion.gd")
const SwingFx := preload("res://scripts/game/swing_fx.gd")
const CameraRig := preload("res://scripts/game/camera_rig.gd")
const Quality := preload("res://scripts/game/quality.gd")
const PlayFrame := preload("res://scripts/game/play_frame.gd")
const Parks := preload("res://scripts/modes/parks.gd")
const SpecialPitch := preload("res://scripts/modes/special_pitch.gd")
const Session := preload("res://scripts/modes/session.gd")
const Challenge := preload("res://scripts/modes/challenge.gd")
const Progress := preload("res://scripts/modes/progress.gd")
const Tour := preload("res://scripts/modes/tour.gd")
const TourSession := preload("res://scripts/modes/tour_session.gd")
const Career := preload("res://scripts/modes/career.gd")
const CareerScreen := preload("res://scripts/game/career_screen.gd")
const Dojo := preload("res://scripts/dojo/dojo.gd")
const OverlayScreen := preload("res://scripts/game/overlay_screen.gd")
const DojoScreen := preload("res://scripts/game/dojo_screen.gd")
const LegendScreen := preload("res://scripts/game/legend_screen.gd")
const GrowthScreen := preload("res://scripts/game/growth_screen.gd")
const AlbumScreen := preload("res://scripts/game/album_screen.gd")
const Wishes := preload("res://scripts/cards/wishes.gd")
const Quotes := preload("res://scripts/cards/quotes.gd")
const StaffScreen := preload("res://scripts/game/staff_screen.gd")
const PactScreen := preload("res://scripts/game/pact_screen.gd")
const GiftScreen := preload("res://scripts/game/gift_screen.gd")
const GuideScreen := preload("res://scripts/game/guide_screen.gd")
const ClubhouseScreen := preload("res://scripts/game/clubhouse_screen.gd")
const ModelScreen := preload("res://scripts/game/model_screen.gd")
const ImportScreen := preload("res://scripts/game/import_screen.gd")
const Device := preload("res://scripts/game/device.gd")
const Look := preload("res://scripts/game/player_look.gd")
const Season := preload("res://scripts/modes/season.gd")
const SeasonSession := preload("res://scripts/modes/season_session.gd")
const SeasonScreen := preload("res://scripts/game/season_screen.gd")
const TourScreen := preload("res://scripts/game/tour_screen.gd")
const ChallengeScreen := preload("res://scripts/game/challenge_screen.gd")
const BattingExtras := preload("res://scripts/game/batting_extras.gd")
const BattingCoach := preload("res://scripts/game/batting_coach.gd")
const BattingTutorial := preload("res://scripts/game/batting_tutorial.gd")
const TutorialPanel := preload("res://scripts/game/tutorial_panel.gd")
const BattingAssist := preload("res://scripts/game/batting_assist.gd")

enum State { WAIT, WINDUP, PITCH, IN_PLAY, RESULT, REPLAY }
enum Mode { MENU, PLAY, PAUSED }
## 主選單的模式。CHALLENGE、TOUR、SEASON 只用在選單：真正開打時 kind 是 GAME，差別放在 session。
enum GameKind { GAME, BAT_PRACTICE, PITCH_PRACTICE, DERBY, CHALLENGE, TOUR, SEASON }
## 全壘打大賽：沒打成全壘打的揮棒都算出局，幾個出局結束。
const DERBY_OUTS := 10
const DERBY_GOLD_EVERY := 5      # 每幾球來一顆黃金球
const DERBY_GOLD_POINTS := 3
const DERBY_COMBO := 3           # 連續幾支以後，每支再多 1 分
const RECORDS_PATH := "user://records.cfg"
const SETTINGS_PATH := "user://settings.cfg"
## 球探幣：一般比賽（三局制，六局以上加倍）、闖關、挑戰的新星星。
const WIN_COINS := 80
const LOSS_COINS := 30
const STAGE_COINS := 50
const BOSS_COINS := 200
const STAR_COINS := 25
const SEASON_COINS := 400         # 球季總冠軍
const SEASON_END_COINS := 120     # 打完一季但沒奪冠
const GUEST_K_COINS := 15         # 三振對手請來的明星
const DERBY_COINS := 4            # 全壘打大賽每分
const SAVED_SETTINGS := ["innings", "opponent", "rival", "park"]   # 下次打開還記得的選單設定（打擊的設定和難度在 _save_batting_prefs）
enum Role { BAT, PITCH }
## 目前用哪一種鏡頭。換鏡頭時如果要轉很大的角度就直接切（見 _update_camera）。
enum Shot { MENU, PLATE, THROW, FOLLOW, HR_WIDE, REPLAY }
## 你在投球時，球被打出去後先停在投手視角這麼久，看得到擊球，再切到本壘後方追球。
const MENU_SHOT_TIME := 9.0       # 選單背景每個鏡頭停多久（秒）
const PITCH_CONTACT_HOLD := 0.2
## 球離本壘這麼近時，重播沿用本壘後方的追球鏡頭。
const REPLAY_NEAR_HOME := 15.0

const SIM_DT := 1.0 / 960.0
const MAX_SIM_STEPS := 64
const RUBBER_Z := -18.44
const PLATE_HALF := 0.216
const ZONE_BOTTOM := 0.48
const ZONE_TOP := 1.07
const CATCHER_Z := 0.95
const WAIT_TIME := 1.2          # 新打者上場到投手開始動作
const WAIT_TIME_NEXT_PITCH := 0.7
const PATH_SPACING := 0.4        # 球路輔助每隔幾公尺取一個點
const KNUCKLE_FLUTTER := 9.0     # 蝴蝶球飄動的強度（m/s²），見 BallPhysics.flutter_acceleration
## 猜球要時間想：換了猜的球路之後投手至少等 GUESS_SETTLE 秒；帶著上一球的猜測進下一球時多等 GUESS_REVIEW 秒看新的機率。
const GUESS_SETTLE := 1.5
const GUESS_REVIEW := 1.0
## 調整打擊視角或站位之後，投手至少再等這麼多秒才投。
const ADJUST_SETTLE := 1.0
## 打擊時每一球前多等幾秒；索引是 tempo，跟 menu.gd 的 TEMPO_NAMES 同順序。
const TEMPO_EXTRA := [0.0, 1.2, 2.5]
## 觸控時瞄準點在手指上方多遠（畫面高度的比例），手指才不會擋住球和瞄準框。
const TOUCH_AIM_LIFT := 0.12
## 完美時機：球棒到擊球點的時間差在這麼多毫秒以內，擊球初速乘上 PERFECT_BOOST。
const PERFECT_MS := 7.0
const PERFECT_BOOST := 1.05
const HINT_ALLOWED := [true, true, false]
const ASSIST_PER_STRIKEOUT := 0.34
const ASSIST_PER_HIT := 0.5
const TAKE_HOLD := 0.75
## 時機圈變綠的範圍：離該揮棒的時間前後這麼多秒。
const RING_READY := 0.03
## 電腦打者分不清楚貼著好球帶邊緣的球：剛好出界的球有 AI_EDGE_SWING 的機率照樣出棒，
## 離邊緣每多 AI_EDGE_BLUR 公尺（選球眼越好越短）機率降到 1/e，再遠就只剩一般的追打。
const AI_EDGE_SWING := 0.55
const AI_EDGE_BLUR := 0.05
## 守備動畫要連點兩下才快轉：單點留給關鍵時刻，點早了或習慣性多點一下不會讓整個 play 變三倍速。
const FAST_FORWARD_DOUBLE_TAP_MS := 350
## 關鍵時刻：提示提早多久出現、各難度的判定時間（前後各這麼多秒）、飛撲前的慢動作。
const BASE_NAMES := ["", "一壘", "二壘", "三壘", "本壘"]
const MOMENT_LEAD := 1.0
const MOMENT_WINDOW := {"catch": [0.16, 0.11, 0.075], "throw": [0.2, 0.14, 0.09]}
const DIVE_SLOW_TIME := 0.45
const DIVE_SLOW_SCALE := 0.45
const SWING_MISS_HOLD := 1.1   # 比沒揮棒久：留時間看揮空的原因
const FOUL_HOLD := 1.0
const RELEASE_TIME := 1.0
## 電腦投手每一球完全失控、往打者身上跑的機率。大聯盟大約每 300 球有一次觸身球。
const CPU_WILD_INSIDE := 0.004
const BAT_CAM_POS := Vector3(0.32, 1.78, 4.1)
const BAT_CAM_LOOK := Vector3(0.12, 0.92, RUBBER_Z)
const BAT_CAM_FOV := 40.0
# 直式（手機）畫面比較窄：鏡頭退後、移到打者與本壘板之間並往下壓，
# 讓打者整個入鏡、好球帶落在畫面中間，天空也少一些
const BAT_CAM_POS_PORTRAIT := Vector3(-0.1, 1.85, 5.5)
const BAT_CAM_LOOK_PORTRAIT := Vector3(-0.1, -2.0, RUBBER_Z)
const BAT_CAM_FOV_PORTRAIT := 46.0
const LANDSCAPE_UI_SIZE := Vector2i(1600, 900)
const PAGE_UI_SIZE := Vector2i(1080, 608)      # 橫拿手機看全螢幕頁面（養成、球季、修煉場……）時用比較小的基準，字才夠大
const PORTRAIT_UI_SIZE := Vector2i(540, 960)
const MPH := 2.23694
const FT := 3.28084

const PITCH_CAM_POS := Vector3(0.75, 2.95, RUBBER_Z - 6.5)
const PITCH_CAM_LOOK := Vector3(0.0, 0.95, 0.0)
const PITCH_CAM_FOV := 16.0
const PITCH_CAM_FOV_PORTRAIT := 19.0
const METER_TIME := 0.9        # 出手時機條從 0 跑到 1 的時間
const METER_SWEET := 0.8       # 最佳出手點
## 瞄準圈的半徑是完美出手時散布（標準差）的幾倍。
const AIM_RING_SPREADS := 3.0
const AI_MEMORY := 8          # 電腦打者記得玩家最近幾球
const AI_EXPECT_MPH := 92.0    # 電腦打者預設等的球速
const STANDARD_AVG_MPH := 87.8 # PITCH_KEYS 五種球的平均球速
const PITCH_KEYS := ["FF", "SI", "SL", "CU", "CH"]

## 兩隊：索引 0 是客隊（電腦），1 是主隊（玩家）。
## 電腦對手。mods：乘在打線的選球眼／準度／力量上，steal 乘在盜壘機率，velo、control 乘在電腦投手的球速與控球誤差。
## 改這裡要同步改 menu.gd 的 OPPONENT_NAMES。
const OPPONENTS := [
	{
		"name": "赤狐", "short": "狐", "color": Color("dc2626"),
		"colors": { "word": 1,
			"jersey": Color(0.62, 0.64, 0.67), "pants": Color(0.62, 0.64, 0.67), "socks": Color(0.72, 0.1, 0.13),
			"trim": Color(0.72, 0.1, 0.13), "skin": Color(0.74, 0.55, 0.42), "shoe": Color(0.08, 0.08, 0.1),
			"hat": Color(0.72, 0.1, 0.13), "gloves": Color(0.72, 0.1, 0.13),
		},
		"numbers": [2, 8, 31, 44, 25, 13, 6, 19, 5],
		"names": ["高嘉佑", "方子軒", "石磊", "羅一鳴", "葉承恩", "蘇威", "白宇", "簡廷", "曾立"],
		"style": "均衡", "mods": {"eye": 1.0, "contact": 1.0, "power": 1.0, "steal": 1.0, "velo": 1.0, "control": 1.0, "speed": 1.0},
	},
	{
		"name": "黑熊", "short": "熊", "color": Color("a16207"),
		"colors": { "word": 2,
			"jersey": Color(0.12, 0.12, 0.13), "pants": Color(0.85, 0.83, 0.78), "socks": Color(0.85, 0.62, 0.1),
			"trim": Color(0.85, 0.62, 0.1), "skin": Color(0.62, 0.45, 0.34), "shoe": Color(0.08, 0.08, 0.1),
			"hat": Color(0.12, 0.12, 0.13), "gloves": Color(0.12, 0.12, 0.13),
		},
		"numbers": [34, 12, 50, 27, 3, 22, 17, 41, 11],
		"names": ["江河", "雷鎮東", "莊厚德", "郭鐵山", "馬大維", "范剛", "杜漢", "邱石", "戴勇"],
		"style": "強打", "mods": {"eye": 0.9, "contact": 0.94, "power": 1.07, "steal": 0.5, "velo": 0.99, "control": 1.1, "speed": 0.985},
	},
	{
		"name": "綠隼", "short": "隼", "color": Color("16a34a"),
		"colors": { "word": 3,
			"jersey": Color(0.95, 0.96, 0.94), "pants": Color(0.95, 0.96, 0.94), "socks": Color(0.06, 0.45, 0.22),
			"trim": Color(0.06, 0.45, 0.22), "skin": Color(0.8, 0.62, 0.48), "shoe": Color(0.08, 0.08, 0.1),
			"hat": Color(0.06, 0.45, 0.22), "gloves": Color(0.06, 0.45, 0.22),
		},
		"numbers": [7, 1, 4, 18, 26, 9, 14, 21, 3],
		"names": ["柳迅", "燕青", "沈飛", "凌雲", "池遠", "祁風", "穆安", "童捷", "夏羽"],
		"style": "速度", "mods": {"eye": 1.1, "contact": 1.06, "power": 0.93, "steal": 2.6, "velo": 0.98, "control": 1.0, "speed": 1.02},
	},
	{
		"name": "紫龍", "short": "龍", "color": Color("7c3aed"),
		"colors": { "word": 4,
			"jersey": Color(0.36, 0.2, 0.55), "pants": Color(0.9, 0.9, 0.92), "socks": Color(0.95, 0.75, 0.2),
			"trim": Color(0.95, 0.75, 0.2), "skin": Color(0.7, 0.52, 0.4), "shoe": Color(0.08, 0.08, 0.1),
			"hat": Color(0.36, 0.2, 0.55), "gloves": Color(0.95, 0.75, 0.2),
		},
		"numbers": [18, 5, 30, 55, 8, 16, 2, 24, 6],
		"names": ["段雲", "慕容楓", "歐陽烈", "上官青", "鍾離", "華岳", "秦川", "韓墨", "顏朔"],
		"style": "王牌投手", "mods": {"eye": 1.0, "contact": 0.98, "power": 0.98, "steal": 0.8, "velo": 1.04, "control": 0.7, "speed": 1.0},
	},
]
const HOME_TEAM := {
		"name": "藍鯨", "short": "鯨", "color": Color("2563eb"),
		"colors": { "word": 0, "pinstripe": true,
			"jersey": Color(0.96, 0.96, 0.95), "pants": Color(0.93, 0.93, 0.92), "socks": Color(0.07, 0.13, 0.32),
			"trim": Color(0.07, 0.13, 0.32), "skin": Color(0.78, 0.58, 0.44), "shoe": Color(0.08, 0.08, 0.1),
			"hat": Color(0.07, 0.13, 0.32), "gloves": Color(0.85, 0.85, 0.88),
		},
		"numbers": [1, 7, 27, 10, 33, 23, 9, 15, 4],
	}
## 比賽中的兩隊：[客隊（電腦對手）, 主隊（玩家）]。
var teams_def: Array = [OPPONENTS[0], HOME_TEAM]
var opponent := 0
## 強敵等級（只有一般比賽）：對手整體變強，球探幣和修煉點也變多。贏了目前最高的一級就解鎖下一級。
const RIVAL_MAX := 5
## 每一級讓對手的 mods 增加多少。失分主要看力量，接觸要配合力量才有感；control 是失投的程度，越小越準。
const RIVAL_UP := {"eye": 0.06, "contact": 0.2, "power": 0.06, "velo": 0.02, "control": -0.09}
const RIVAL_COINS := 0.3
const RIVAL_GROWTH := 0.25
var rival := 0
var park := 0                  # 選單選的球場（Parks.LIST 的索引），等於 LIST.size() 是每場隨機
var park_def: Dictionary = Parks.LIST[0]   # 這場比賽的球場
var _look := -1
var _built_opponent := 0
var force_guest := ""             # 測試用：指定對手請來的明星
## 電腦打線：左右打、選球眼（越高越不追壞球）、擊球準度、力量（乘在揮棒速度上）、腳程（乘在跑壘極速上）。
const CPU_LINEUP := [
	{"side": -1, "eye": 1.25, "contact": 1.15, "power": 0.93, "speed": 1.034},
	{"side": 1, "eye": 1.1, "contact": 1.08, "power": 0.97, "speed": 1.017},
	{"side": -1, "eye": 1.15, "contact": 1.12, "power": 1.05, "speed": 1.0},
	{"side": 1, "eye": 0.95, "contact": 1.0, "power": 1.1, "speed": 0.972},
	{"side": 1, "eye": 0.9, "contact": 0.98, "power": 1.07, "speed": 0.977},
	{"side": -1, "eye": 1.0, "contact": 0.95, "power": 1.0, "speed": 1.0},
	{"side": 1, "eye": 0.9, "contact": 0.92, "power": 0.98, "speed": 1.006},
	{"side": 1, "eye": 0.85, "contact": 0.9, "power": 0.95, "speed": 0.966},
	{"side": -1, "eye": 0.85, "contact": 0.88, "power": 0.92, "speed": 1.028},
]
## 電腦跑者盜壘的意願 ∝ 腳程的這個次方：1.04 的快腿約 1.6 倍，0.96 的慢腿約 0.6 倍。
const CPU_STEAL_SPEED_POWER := 12.0
## 球員卡特殊能力在比賽裡的效果（說明在 card_data.gd 的 TRAITS）。
const PERFECT_BOOST_TRAIT := 1.10
const STEAL_TRAIT_JUMP := 0.08        # 盜壘大師早多少秒起跑
const CATCHER_TRAIT_STEAL := 0.3      # 鐵捕：電腦盜壘意願乘上這個比例
const BUNT_TRAIT_FOUL := 0.35         # 觸擊職人：點壞的機率乘上這個比例
const SINKER_TRAIT_AIM := 0.022       # 滾地球工廠：電腦打者瞄準的位置高了多少公尺

## 打者在打擊區內可以移動的範圍（公尺，相對預設站位）。
## x：負 = 靠近本壘板，正 = 站遠；y：負 = 往投手方向（站前面），正 = 往捕手方向（站後面）。
const STANCE_MIN := Vector2(-0.20, -0.50)
const STANCE_MAX := Vector2(0.30, 0.40)
const STANCE_SPEED := 0.6      # 按住方向鍵時每秒移動的距離

## 打擊模式用 speed / forgive / swing（玩家的投手與球棒），以及三種輔助：
##   lift：把擊中位置往球的下緣修正多少（rho），瞄準球心也打得出平飛球，不用自己學會瞄球的下緣；
##   square：擊中位置偏離球心的程度乘上這個比例，越小越容易打得紮實（少一點滾地球和內野高飛球）；
##   assist：連續被三振時擊球判定最多再放寬的比例；
##   reveal：投手出手時就顯示球種與球速（否則等這一球結束才顯示）。
## 投球模式用 ai_*（AI 打者的擊球判定、時機誤差、追打壞球、被變化球騙的程度）。
const DIFFICULTIES := [
	{"name": "輕鬆", "speed": 0.72, "forgive": 2.4, "swing": 0.72, "lift": 0.16, "square": 0.45, "assist": 0.35, "reveal": true, "ai_forgive": 0.9, "ai_timing": 0.034, "ai_aim": 0.065, "ai_chase": 1.5, "ai_fool": 0.55},
	{"name": "標準", "speed": 0.86, "forgive": 1.7, "swing": 0.86, "lift": 0.1, "square": 0.68, "assist": 0.2, "reveal": true, "ai_forgive": 1.15, "ai_timing": 0.026, "ai_aim": 0.05, "ai_chase": 1.0, "ai_fool": 0.38},
	{"name": "職業", "speed": 1.00, "forgive": 1.15, "swing": 1.0, "lift": 0.0, "square": 1.0, "assist": 0.0, "reveal": false, "ai_forgive": 1.4, "ai_timing": 0.018, "ai_aim": 0.036, "ai_chase": 0.6, "ai_fool": 0.24},
]

var state: int = State.WAIT
var mode: int = Mode.MENU
var role: int = Role.BAT
var kind: int = GameKind.GAME
var innings := 3
var game: GameState            # 練習模式是 null
var session: Session           # 挑戰關卡等特殊比賽，一般比賽是 null
var progress := Progress.new()
var challenge_screen: ChallengeScreen
var career: Career
var career_screen: CareerScreen
var dojo: Dojo
var dojo_screen: DojoScreen
var quality: Quality
var skill := {}                  # 這場帶的功法（Dojo.SKILLS），沒有就是空的
var tour: Tour
var tour_screen: TourScreen
var season: Season
var season_screen: SeasonScreen
## 選單設定的左右打、左右投：0 = 依球員卡（練習模式當成右邊），1 / -1 = 固定右 / 左。
var pref_batter_side := 0      # 自己的打者（投球練習時是 AI 打者）
var pref_pitcher_hand := 0     # 自己的投手（打擊練習時是電腦投手）
## 玩家的球隊。比賽開始時把陣容抄進 my_hitters（依打序）和 my_pitchers（先發加三位後援），見 Roster.hitters()。
var roster := Roster.new()
var team_screen: TeamScreen
var growth_screen: GrowthScreen
var clubhouse_screen: ClubhouseScreen
var import_screen: ImportScreen
var model_screen: ModelScreen
var album_screen: AlbumScreen
var staff_screen: StaffScreen
var guide_screen: GuideScreen
var gift_screen: GiftScreen
var pact_screen: PactScreen
var legend_screen: LegendScreen
var _offers: Array = []          # 比賽結束後還沒挑的卡
var _offers_title := ""
var _gifts: Array = []           # 卡片都收藏完了，改成還沒挑的禮物
var batter_override := 0         # 比賽中按 B 換左右打：只管這個打席，0 = 沒有換
var my_hitters: Array = []
var my_pitchers: Array = []
var my_arm := 0                # 場上投手在 my_pitchers 的索引
var arms_used: Array[int] = [0]
var cpu_pitcher_hand := 1
var rng := RandomNumberGenerator.new()
var menu: Menu
var state_time := 0.0
var result_hold := 1.5
var sim_accum := 0.0
var difficulty := 1
var batter_side := 1
var stance := Vector2.ZERO   # 玩家打者的站位（見 STANCE_MIN / STANCE_MAX）
var pitcher_hand := 1
var show_hint := false
var show_ring := true          # 時機圈：外圈縮到內圈就是該揮棒的時候
var bat_style: int = BattingAssist.Style.LOCK
var batting := BattingAssist.new()
var extras := BattingExtras.new()   # 專注力與猜球
var coach := BattingCoach.new()     # 打擊練習的球速等級與建議
var tutorial: BattingTutorial       # 正在教學才有；借用打擊練習的流程
var tutorial_panel: TutorialPanel
var tutorial_seen := false          # 學過或略過了，不再主動問
var _tutorial_next: int = GameKind.GAME   # 教學結束後要開始的模式
var swing_late := 0.0               # 這次揮棒比理想晚幾毫秒（校正之後）
var show_zone := true
var autoplay := false
var debug_pitches: Array = []
var debug_cam: Array = []   # 截圖除錯用的固定鏡頭
var shot_path := ""
var shot_times: Array[float] = [3.0]
var _shot_index := 0
var _shot_clock := 0.0
var _pause_demo := false
## 截圖與除錯用：每一球都在本壘板前直接擊出指定的球（初速 mph、仰角、方向），以及開局的壘上跑者與半局。
var force_hit := Vector3.ZERO
var force_bases: Array[int] = []
var force_bottom := false
var force_steal := false
var force_bunt := false
var force_hbp := false
var force_special := false

var ball := BallPhysics.Ball.new()
var ball_active := false
var bat := BatModel.new()
var aim := Vector3(0.0, 0.78, 0.0)
var raw_aim := Vector3(0.0, 0.78, 0.0)   # 玩家指的位置；aim 是加上打擊輔助之後的
var flight_time := 0.0        # 這一球從出手到擊球點要飛幾秒
var mouse_pos := Vector2(-1, -1)

# 每一球
var pitch_key := "FF"
var pitch_def: Dictionary = {}
var pitch_mph := 0.0
var pitch_target := Vector2.ZERO
var predicted_cross := Vector3.ZERO
var crossed_plate := false
var crossing := Vector3.ZERO
var swung := false
var swing_time := -1.0
var made_contact := false
var body_hit := {}            # 這一球打到打者身體（BatterBody.check 的結果），沒有就是空的
var passed_hands := false
var miss_note := ""

# 投球模式
var sel_pitch := 0                  # _pitch_keys() 的索引
var pitch_aim := Vector2(0.0, 0.78) # 玩家瞄準的進壘點（本壘板平面）
var meter_value := 0.0
var meter_locked := -1.0
var meter_quality := 0.0
var last_pitch_mph := 0.0      # 這個打席上一球的球速，0 = 這位打者還沒看過球
var last_cross := Vector2.INF   # 這個打席上一球的進壘點
var batter_zones := PackedInt32Array()   # 現在這位電腦打者的冷熱區，見 PitchPlan.zones
var special := SpecialPitch.new()   # 投手的氣勢
var _runs_seen := 0                 # 已經記進生涯統計的得分
var special_type := ""              # 這一球是哪一種必殺球，空字串 = 一般的球
var ai_plan := {}
var _auto_press := 0.8
var practice_slot := 0
var derby_hr := 0
var derby_outs := 0
var derby_longest := 0.0
var derby_score := 0             # 全壘打 1 分，加上黃金球、連轟和空中目標
var derby_combo := 0             # 連續幾支全壘打
var derby_pitches := 0
var derby_golden := false        # 這一球是黃金球：全壘打算 3 分
var derby_bonus := 0             # 這一球打中空中目標的分數
var derby_targets: DerbyTargets
var _derby_prev := Vector3.ZERO
var records := ConfigFile.new()
var prefs := ConfigFile.new()
var bat_view := 0                # BatView.PRESETS 的索引
var view_nudge := Vector3.ZERO   # 玩家用按鍵微調的打擊視角（BatView 的 shift 座標）
var tempo := 0                   # TEMPO_EXTRA 的索引；記在 SETTINGS_PATH
var window_size := WindowSize.DEFAULT   # WindowSize.NAMES 的索引；記在 SETTINGS_PATH
var background_sound := true     # 觀眾聲、歡呼與風琴；記在 SETTINGS_PATH

# 擊出去的球：PlaySim 算好的整個 play 與播放時間
var hit := {}
var play := {}
var play_t := 0.0
var _events := {}             # 已經顯示過的出局／得分提示
var slowmo := false
var slowmo_used := false
var hitstop := false
var half_break := false       # 這個 RESULT 結束後要換局
var replay_pending := false   # 結果顯示一下之後播精彩重播
var replay_end := 0.0
var replay_cam := Vector3.ZERO
var replay_near_home := false
var replay_land := Vector3.ZERO
var play_speed := 1.0
var _last_play_tap_ms := -100000
## 關鍵時刻：玩家的操作寫進 play_force，再用擊球當下的亂數狀態重算整個 play（_resimulate）。
## 時刻之前的部分重算後不變，所以畫面可以直接換成新的 play 接著播。
## 連續被三振時偷偷放寬擊球判定（0 = 沒有放寬，1 = 放到該難度的上限），打出安打就收回來。
var assist := 0.0
var _pitch_info := ""          # 這一球的球種與球速；不提早顯示的難度等球結束才放上去
var play_force := {}
var moment_used := {}          # 這個 play 已經按過的時刻（"catch" / "throw" / "send"）
var moment_slow := false
var _resimulate: Callable
## 量測難度用的模擬玩家（--bot=時機誤差ms,瞄準誤差cm,看球誤差cm,瞄球下緣的程度 0–1,固定晚按 ms；誤差都是標準差）：
## 用有誤差的時機與位置揮棒，並依「看到的」進壘點決定要不要揮。空陣列 = 原本的自動打者。
var bot: Array[float] = []
var bot_extras := false          # --extras：模擬玩家會用專注，也會猜球
var _bot_pitch := -1
var _bot_late := 0.0
var _bot_seen := Vector2.ZERO
var _bot_take := false
var moments_auto := ""         # 除錯用（--moments=good / bad）：自動對戰時替玩家按關鍵時刻
var recent_pitches: Array[String] = []
var player_recent: Array[String] = []   # 玩家最近投的球種，見 _ai_read
var wary := {}                  # 電腦投手這個打席對各類球路的調整，見 MindGame.adapt
var guess_odds := PackedFloat32Array()   # 這一球各類球路的機率，出手時結算猜球用
var guess_settle := 0.0         # 投手還要等玩家幾秒（猜球、調視角或站位之後）
var ai_sit: int = BattingExtras.Guess.NONE        # 電腦打者這一球在等哪一類
var ai_sit_odds := PackedFloat32Array()   # 他這一球等各類的機率，畫面上顯示的就是這個
var ai_fooled_by: int = BattingExtras.Guess.NONE  # 上一球騙到這位打者的那一類
## 比賽中玩家自己的成績，分打擊和投球（stats 是練習模式的累計，兩邊混在一起）。
var box := {}
var today := {}                  # 本場每位打者的成績：key = 隊伍 * 9 + 棒次
var _last_cue := ""
var pa_pitches: Array = []
var pickoffs_pa := 0     # 這個打席牽制過幾次：電腦跑者會變保守
var pa_new := false   # 下一球是新打席：進 WAIT 時清空配球圖
## 投手用球數（依球隊），換投就歸零。體力用到六成以後球速和控球開始變差。
var pitch_count: Array[int] = [0, 0]
var pitch_lines := {}            # 本場自己每位投手的紀錄：my_pitchers 的索引 → {pa, k, …}
var pitchers_used: Array[int] = [1, 1]
const BULLPEN := 3
## 強力揮棒：球棒速度快一成，但碰得到球的範圍小很多。
var power_swing := false
const BUNT_Z := -0.35            # 觸擊時球棒在本壘板前方多遠
var bunting := false             # 擺出觸擊姿勢（整個打席保持，直到收回或打席結束）
var bunt_shown := false          # 這一球出手前就擺出來了：內野前壓
var bunt_play := false           # 目前的 play 是觸擊打出去的
var ai_bunt := false             # 電腦打者這個打席要觸擊
const POWER_SPEED := 1.1
## AI 打者瞄準球心下方多少公尺（打到球的下半部才飛得起來）。
var ai_undercut := 0.055
const POWER_FORGIVE := 0.55
var steal_from := -1          # 這一球有跑者盜壘：他原本在哪個壘
var steal_jump := 0.0         # 盜壘跑者起跑時間，相對投手出手

# 球數與統計
var balls := 0
var strikes := 0
var stats := {}

# 節點
var cam: Camera3D
var hud: Hud
var sfx: Sfx
var trail: Trail
var swing_fx: SwingFx
const BALL_DRAWN := 1.5        # 球的模型比真的大幾倍
var ball_mesh: MeshInstance3D
var ball_shadow: MeshInstance3D
var cross_marker: MeshInstance3D
var pitch_path: PitchPath
var show_path := false           # 投完顯示球路和變化量
var path_live := false           # 這一球投完了、沒打到，球路可以亮出來
var cross_marker_time := 99.0
var zone_frame: Node3D
var bat_node: Node3D
var struck_out := false        # 剛被三振，打者垂頭喪氣
var squad: Squad
var fireworks: Fireworks
var victory: Victory
var stadium: FieldBuilder.Stadium
var batter_char: Character
var pitcher_char: Character
var vis_hands := Vector3.ZERO
var vis_dir := Vector3.UP
var _swing_from: Array[Vector3] = []   # 起動那一刻的 [雙手, 球棒方向]（打者本地座標），空的就是沒在揮棒
var _after_swing := 0.0                # 物理模型揮完之後過了幾秒（收棒還在繼續）
var _batter_last := {}                 # 揮完最後的姿勢，用來慢慢回到預備姿勢
var _recover := 1.0
var _bunt_ready := 0.0                 # 觸擊姿勢擺好了多少 0–1
var pitcher_anim_t := -1.0
var shake := 0.0
var rig := CameraRig.new()
var cam_shot: int = Shot.PLATE
var portrait := false
var touch_ui := false
var _layout_ready := false
var cam_follow := false
var clock := 0.0


func _ready() -> void:
	randomize()
	rng.randomize()
	records.load(RECORDS_PATH)
	prefs.load(SETTINGS_PATH)
	background_sound = bool(prefs.get_value("audio", "background", true))
	window_size = clampi(int(prefs.get_value("video", "window", WindowSize.DEFAULT)), 0, WindowSize.NAMES.size() - 1)
	WindowSize.apply(window_size)
	roster.load_from()
	_load_batting_prefs()
	if not "--autoplay" in OS.get_cmdline_user_args():
		innings = int(prefs.get_value("menu", "innings", innings))
		if not innings in Menu.INNINGS:
			innings = Menu.INNINGS[0]
		opponent = clampi(int(prefs.get_value("menu", "opponent", 0)), 0, OPPONENTS.size() - 1)
		park = clampi(int(prefs.get_value("menu", "park", 0)), 0, Parks.LIST.size())
		rival = clampi(int(prefs.get_value("menu", "rival", 0)), 0, _rival_open())
	for arg in OS.get_cmdline_user_args():
		if arg == "--autoplay":
			autoplay = true
		elif arg.begins_with("--shot="):
			shot_path = arg.trim_prefix("--shot=")
		elif arg.begins_with("--debug-cam="):
			var v := arg.trim_prefix("--debug-cam=").split(",")
			debug_cam = [Vector3(float(v[0]), float(v[1]), float(v[2])), Vector3(float(v[3]), float(v[4]), float(v[5])), float(v[6]) if v.size() > 6 else 40.0]
		elif arg.begins_with("--pitches="):  # 截圖和測試用：投球練習改投這幾種球，例如 KN,FF
			debug_pitches = Array(arg.trim_prefix("--pitches=").split(","))
		elif arg.begins_with("--view="):     # 截圖用：指定打擊視角
			bat_view = clampi(int(arg.trim_prefix("--view=")), 0, BatView.PRESETS.size() - 1)
		elif arg.begins_with("--stance="):   # 截圖用：指定打者站位
			var sv := arg.trim_prefix("--stance=").split(",")
			stance = Vector2(float(sv[0]), float(sv[1])).clamp(STANCE_MIN, STANCE_MAX)
		elif arg == "--role=pitch":
			kind = GameKind.PITCH_PRACTICE
		elif arg == "--role=bat":
			kind = GameKind.BAT_PRACTICE
		elif arg == "--steal":
			force_steal = true
		elif arg == "--bunt":
			force_bunt = true
		elif arg == "--hbp":   # 測試用：每一球都往打者身上投
			force_hbp = true
		elif arg == "--extras":
			bot_extras = true
		elif arg.begins_with("--bot="):
			for v in arg.trim_prefix("--bot=").split(","):
				bot.append(float(v))
		elif arg.begins_with("--style="):   # 0 抓時機、1 輔助瞄準、2 手動
			bat_style = int(arg.trim_prefix("--style="))
		elif arg.begins_with("--difficulty="):
			difficulty = int(arg.trim_prefix("--difficulty="))
		elif arg.begins_with("--moments="):
			moments_auto = arg.get_slice("=", 1)
		elif arg == "--team=auto":     # 測試用：現有的卡自動編隊；--team=open 是所有卡都能用
			roster.auto_build()
		elif arg == "--team=open":
			roster.all_open = true
			roster.auto_build()
		elif arg == "--derby":
			kind = GameKind.DERBY
		elif arg.begins_with("--tour="):   # 測試用：從第幾關開始闖關，後面可以接強化，例如 --tour=5,power,ghost
			var tv := arg.trim_prefix("--tour=").split(",")
			progress.path = "user://test_tour.cfg"
			tour = Tour.new(progress)
			tour.start(0, rng, Parks.LIST.size())
			tour.run["stage"] = int(tv[0])
			for id in tv.slice(1):
				tour.run["perks"][id] = int(tour.run["perks"].get(id, 0)) + 1
			session = TourSession.new(tour)
		elif arg.begins_with("--challenge="):   # 測試用：直接開始一個挑戰關卡
			session = Challenge.new(Challenge.Data.LIST[Challenge.Data.find(arg.get_slice("=", 1))])
		elif arg.begins_with("--rival="):
			rival = int(arg.trim_prefix("--rival="))
		elif arg.begins_with("--opponent="):
			opponent = int(arg.trim_prefix("--opponent="))
		elif arg.begins_with("--season"):   # 測試用：打一場球季比賽，--season=final 直接打總冠軍賽
			progress.path = "user://test_season.cfg"
			season = Season.new(progress)
			season.start(rng, ["judge", "ohtani", "soto", "witt"])
			if arg.ends_with("final"):
				season.run.merge({"phase": "final", "foe": 1, "day": Season.ROUNDS}, true)
			session = SeasonSession.new(season)
		elif arg.begins_with("--guest="):
			force_guest = arg.trim_prefix("--guest=")
		elif arg.begins_with("--park="):
			park = int(arg.trim_prefix("--park="))
		elif arg == "--special":       # 測試用：每一球都是必殺球
			force_special = true
		elif arg.begins_with("--ai-lift="):
			ai_undercut = float(arg.trim_prefix("--ai-lift="))
		elif arg.begins_with("--innings="):
			innings = int(arg.trim_prefix("--innings="))
		elif arg.begins_with("--seed="):
			rng.seed = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--force-hit="):
			var fv := arg.trim_prefix("--force-hit=").split(",")
			force_hit = Vector3(float(fv[0]), float(fv[1]), float(fv[2]))
		elif arg.begins_with("--bases="):
			for v in arg.trim_prefix("--bases=").split(","):
				force_bases.append(int(v))
		elif arg == "--bottom":
			force_bottom = true
		elif arg.begins_with("--shot-times="):
			shot_times.clear()
			for v in arg.trim_prefix("--shot-times=").split(","):
				shot_times.append(float(v))
	_reset_stats()
	FieldBuilder.build(self)
	stadium = get_meta("stadium")
	_build_camera()
	_build_ball()
	_build_zone()
	_build_squad()
	_build_bat()
	sfx = Sfx.new()
	add_child(sfx)
	sfx.set_background_enabled(background_sound)
	hud = Hud.new()
	add_child(hud)
	trail = Trail.new()
	add_child(trail)
	swing_fx = SwingFx.new()
	add_child(swing_fx)
	menu = Menu.new()
	add_child(menu)
	menu.start_requested.connect(_start_game)
	menu.resume_requested.connect(_resume)
	menu.restart_requested.connect(_restart)
	menu.main_menu_requested.connect(_open_main_menu)
	menu.setting_changed.connect(_on_setting_changed)
	if tour == null:
		progress.load_from()
	career = Career.new(progress)
	team_screen = TeamScreen.new()
	team_screen.setup(roster, career)
	add_child(team_screen)
	menu.team_requested.connect(team_screen.open)
	team_screen.opened.connect(func() -> void: menu.set_covered(true))
	team_screen.closed.connect(_on_team_closed)
	career_screen = CareerScreen.new()
	career_screen.setup(career, roster)
	add_child(career_screen)
	menu.career_requested.connect(career_screen.open)
	career_screen.opened.connect(menu.set_covered.bind(true))
	career_screen.closed.connect(_open_main_menu)
	dojo_screen = DojoScreen.new()
	dojo = Dojo.new(progress, career, roster)
	dojo_screen.setup(dojo)
	add_child(dojo_screen)
	menu.dojo_requested.connect(dojo_screen.open)
	dojo_screen.opened.connect(menu.set_covered.bind(true))
	dojo_screen.closed.connect(_open_main_menu)
	dojo_screen.visibility_changed.connect(func() -> void:
		sfx.set_crowd_enabled(not dojo_screen.visible))
	career_screen.scout_requested.connect(func() -> void:
		var ids := roster.offers("win", rng).slice(0, Roster.OFFERS_WIN)     # 廟公只管贏球，球探固定三張
		if ids.is_empty():
			return
		_after_card = func() -> void:
			career.pay(CareerScreen.SCOUT_COST)
			career_screen.open()
		career_screen.visible = false
		team_screen.show_reward(ids, "球探帶回來三張卡，挑一張"))
	challenge_screen = ChallengeScreen.new()
	challenge_screen.setup(progress, Menu.OPPONENT_NAMES)
	add_child(challenge_screen)
	challenge_screen.opened.connect(menu.set_covered.bind(true))
	challenge_screen.closed.connect(_open_main_menu)
	challenge_screen.play_requested.connect(func(def: Dictionary) -> void: _start_session(Challenge.new(def)))
	challenge_screen.card_requested.connect(_claim_star_card)
	if tour == null:
		tour = Tour.new(progress)
	tour_screen = TourScreen.new()
	tour_screen.setup(tour, OPPONENTS, rng)
	add_child(tour_screen)
	tour_screen.opened.connect(menu.set_covered.bind(true))
	tour_screen.closed.connect(_open_main_menu)
	tour_screen.play_requested.connect(func() -> void: _start_session(TourSession.new(tour)))
	tour_screen.card_requested.connect(func() -> void:
		_after_card = tour_screen.resume
		tour_screen.visible = false
		_show_big_reward("闖關獎勵"))
	if season == null:
		season = Season.new(progress)
	season_screen = SeasonScreen.new()
	season_screen.setup(season, OPPONENTS.map(func(o: Dictionary) -> String: return o["name"]) + [HOME_TEAM["name"]],
		OPPONENTS.map(func(o: Dictionary) -> Color: return o["color"]) + [HOME_TEAM["color"]])
	add_child(season_screen)
	season_screen.opened.connect(menu.set_covered.bind(true))
	season_screen.closed.connect(_open_main_menu)
	season_screen.start_requested.connect(func() -> void: season.start(rng, _season_guests()))
	season_screen.play_requested.connect(func() -> void: _start_session(SeasonSession.new(season)))
	season_screen.card_requested.connect(func() -> void:
		_after_card = season_screen.resume
		season_screen.visible = false
		_show_big_reward("冠軍獎勵"))
	legend_screen = LegendScreen.new()
	legend_screen.setup(roster, career)
	add_child(legend_screen)
	menu.legend_requested.connect(legend_screen.open)
	legend_screen.opened.connect(menu.set_covered.bind(true))
	legend_screen.closed.connect(func() -> void:
		menu.set_team(roster)
		_open_main_menu())
	album_screen = AlbumScreen.new()
	album_screen.setup(roster, career)
	add_child(album_screen)           # 在組隊畫面之後、養成頁之前加：蓋住前者，被後者蓋住
	team_screen.album_requested.connect(album_screen.open)
	album_screen.closed.connect(team_screen.refresh)
	growth_screen = GrowthScreen.new()
	growth_screen.setup(roster, career)
	add_child(growth_screen)          # 最後加：Esc 先由最上層的畫面處理
	team_screen.growth_requested.connect(growth_screen.open)
	album_screen.growth_requested.connect(growth_screen.open)
	growth_screen.changed.connect(team_screen.refresh)
	growth_screen.closed.connect(_show_story)
	import_screen = ImportScreen.new()
	import_screen.setup(roster)
	add_child(import_screen)
	team_screen.import_requested.connect(import_screen.open)
	import_screen.closed.connect(team_screen.refresh)
	model_screen = ModelScreen.new()
	add_child(model_screen)           # 在組隊畫面和養成頁之後加，蓋住它們
	team_screen.model_requested.connect(model_screen.open)
	growth_screen.model_requested.connect(model_screen.open)
	Device.patch_font("".join(roster.custom.map(func(c: Dictionary) -> String: return c["name"])))
	clubhouse_screen = ClubhouseScreen.new()
	clubhouse_screen.setup(roster, career)
	add_child(clubhouse_screen)
	team_screen.card_revealed.connect(func(rarity: String) -> void:
		sfx.play_whoosh()
		if rarity in ["SSR", "SR"]:        # 好卡：觀眾也跟著叫
			sfx.play_crack(1.0 if rarity == "SSR" else 0.5)
			sfx.cheer(1.0 if rarity == "SSR" else 0.5))
	team_screen.clubhouse_requested.connect(clubhouse_screen.open)
	clubhouse_screen.closed.connect(team_screen.refresh)
	staff_screen = StaffScreen.new()
	staff_screen.setup(roster, career)
	add_child(staff_screen)
	clubhouse_screen.staff_requested.connect(staff_screen.open)
	staff_screen.closed.connect(clubhouse_screen.refresh)
	pact_screen = PactScreen.new()
	pact_screen.setup(roster)
	add_child(pact_screen)
	team_screen.pact_requested.connect(pact_screen.open)
	pact_screen.closed.connect(team_screen.refresh)
	gift_screen = GiftScreen.new()
	gift_screen.setup(roster, career)
	add_child(gift_screen)
	gift_screen.opened.connect(menu.set_covered.bind(true))
	gift_screen.closed.connect(_on_team_closed)
	guide_screen = GuideScreen.new()
	add_child(guide_screen)
	guide_screen.closed.connect(_show_story)
	menu.set_team(roster)
	hud.reliever_chosen.connect(_bring_in)
	hud.pause_pressed.connect(func() -> void:
		if mode == Mode.PLAY:
			_pause())
	hud.pitch_selected.connect(_select_pitch)
	hud.steal_pressed.connect(_steal_or_send)
	hud.power_pressed.connect(_toggle_power)
	hud.set_bat_style(bat_style)
	hud.bat_buttons.focus_pressed.connect(_toggle_focus)
	hud.set_tactics(bool(prefs.get_value("hud", "tactics", false)))
	hud.tactics_toggled.connect(func(open: bool) -> void:
		prefs.set_value("hud", "tactics", open)
		prefs.save(SETTINGS_PATH))
	hud.bat_buttons.guess_picked.connect(_pick_guess)
	hud.bunt_pressed.connect(_toggle_bunt)
	hud.bullpen_pressed.connect(_player_change_pitcher)
	hud.pickoff_pressed.connect(_player_pickoff)
	tutorial_panel = TutorialPanel.new()
	add_child(tutorial_panel)
	tutorial_panel.accepted.connect(_begin_tutorial)
	tutorial_panel.declined.connect(_end_tutorial.bind(true))
	tutorial_panel.skipped.connect(_end_tutorial.bind(true))
	tutorial_panel.finished.connect(_end_tutorial.bind(true))
	menu.tutorial_requested.connect(_begin_tutorial)
	hud.special_pressed.connect(_toggle_special)
	touch_ui = DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args()
	get_tree().root.size_changed.connect(_apply_layout)
	for c in get_children():
		if c is OverlayScreen:
			c.visibility_changed.connect(_apply_layout)
		if c is OverlayScreen or c == team_screen:
			c.visibility_changed.connect(_update_3d)
	quality = Quality.new()
	quality.setup(prefs, touch_ui, shot_path == "" and DisplayServer.get_name() != "headless")
	quality.calm = func() -> bool: return mode != Mode.PLAY or state == State.WAIT
	quality.changed.connect(func() -> void: prefs.save(SETTINGS_PATH))
	add_child(quality)
	_apply_layout()
	_refresh_hud()
	_enter(State.WAIT)
	# 自動測試與除錯鏡頭直接進入打擊，其餘從標題選單開始
	if autoplay or not debug_cam.is_empty():
		_start_game()
	else:
		_open_main_menu()
	if "--screen=team" in OS.get_cmdline_user_args():
		team_screen.open()
		team_screen.show_card(roster.hitters()[0]["card"]["id"])
	if "--screen=dojo" in OS.get_cmdline_user_args():
		dojo_screen.open()
	if "--screen=growth" in OS.get_cmdline_user_args():
		team_screen.open()
		growth_screen.open(roster.hitters()[2]["card"]["id"])
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--legend="):    # 截圖和測試用：照名字依序按下草根傳奇畫面上的按鈕
			legend_screen.open()
			for step in arg.trim_prefix("--legend=").split(",", false):
				(legend_screen.find_child(step, true, false) as Button).pressed.emit()
	if "--screen=awaken" in OS.get_cmdline_user_args():
		growth_screen.open("lin_1b")
		growth_screen.show_awaken()
	if "--screen=bonds" in OS.get_cmdline_user_args():
		team_screen.open()
		team_screen.show_tab("boost")
	if "--screen=report" in OS.get_cmdline_user_args():   # 截圖用：假裝剛打完一場
		var fake := {}
		for h: Dictionary in roster.hitters():
			fake[h["card"]["id"]] = {"pa": 4, "hits": rng.randi() % 4, "hr": int(rng.randf() < 0.3), "xbh": rng.randi() % 2, "sb": int(rng.randf() < 0.2)}
		growth_screen.show_report(roster.growth.after_match(fake, {roster.slots["SP"]: {"pa": 13, "k": 7}}, [], roster.slots, true, rng))
	if "--screen=album" in OS.get_cmdline_user_args():
		album_screen.open()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--import="):    # 截圖和測試用：依序按按鈕，或給檔案：圖片:路徑、模型:路徑、名字:文字
			import_screen.open()
			for step in arg.trim_prefix("--import=").split(",", false):
				import_screen.demo(step)
	if "--screen=staff" in OS.get_cmdline_user_args():
		staff_screen.open()
	if "--screen=clubhouse" in OS.get_cmdline_user_args():
		clubhouse_screen.open()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--story="):     # 截圖用：--story=故事,主角,另一位,選第幾個（後兩個可省略）
			var part := arg.trim_prefix("--story=").split(",")
			roster.clubhouse.story = {"id": part[0], "a": part[1], "b": part[2] if part.size() > 2 else ""}
			clubhouse_screen.open()
			if part.size() > 3:
				(clubhouse_screen.find_child("Option" + part[3], true, false) as Button).pressed.emit()
	if "--screen=career" in OS.get_cmdline_user_args():
		career_screen.open()
	if "--screen=tour" in OS.get_cmdline_user_args():
		kind = GameKind.TOUR
		_refresh_hud()
		if "--pick" in OS.get_cmdline_user_args():   # 跟 --tour= 一起用：停在挑強化
			tour.run["offers"] = ["power", "ghost", "two"]
		tour_screen.open()
	if "--screen=season" in OS.get_cmdline_user_args():
		kind = GameKind.SEASON
		_refresh_hud()
		season_screen.open()
	if "--screen=challenge" in OS.get_cmdline_user_args():   # 截圖用：直接打開挑戰模式
		kind = GameKind.CHALLENGE
		_refresh_hud()
		challenge_screen.open()
	if "--pause-demo" in OS.get_cmdline_user_args():   # 截圖用：開局後自動暫停
		_pause_demo = true
		_start_game()


	_tell_page_ready.call_deferred()


## 網頁版：畫面真的畫出來以後，才請網頁收掉載入畫面（web/shell.html）。
func _tell_page_ready() -> void:
	if not OS.has_feature("web"):
		return
	for i in 3:
		await get_tree().process_frame
	JavaScriptBridge.eval("window.gameReady && window.gameReady()")


# ---------------------------------------------------------------- 版面

## 有沒有開著全螢幕頁面。電腦的螢幕夠大，只有修煉場需要放大。
func _page_open() -> bool:
	return dojo_screen.visible or touch_ui and get_children().any(func(c: Node) -> bool: return c is OverlayScreen and c.visible)


## 全螢幕頁面的底色幾乎不透明，後面的球場看不清楚，就不畫，頁面會順很多，也比較省電。
func _update_3d() -> void:
	get_viewport().disable_3d = get_children().any(func(c: Node) -> bool: return (c is OverlayScreen or c == team_screen) and c.visible)


## 視窗比寬還高（手機直拿）時改用直式介面：介面基準縮成 540×960 讓字變大，HUD 與選單重新排版。
func _apply_layout() -> void:
	var sz := get_window().size
	var p := sz.y > sz.x
	var ui := PORTRAIT_UI_SIZE if p else (PAGE_UI_SIZE if _page_open() else LANDSCAPE_UI_SIZE)
	if get_window().content_scale_size != ui:
		get_window().content_scale_size = ui
	if p == portrait and _layout_ready:
		return
	portrait = p
	_layout_ready = true
	hud.apply_layout(portrait, touch_ui)
	menu.apply_layout(portrait, touch_ui)
	team_screen.apply_layout(portrait)
	tutorial_panel.apply_layout(portrait)
	challenge_screen.apply_layout(portrait)
	tour_screen.apply_layout(portrait)
	season_screen.apply_layout(portrait)
	career_screen.apply_layout(portrait)
	dojo_screen.apply_layout(portrait)
	growth_screen.apply_layout(portrait)
	clubhouse_screen.apply_layout(portrait)
	import_screen.apply_layout(portrait)
	model_screen.apply_layout(portrait)
	album_screen.apply_layout(portrait)
	staff_screen.apply_layout(portrait)
	guide_screen.apply_layout(portrait)
	gift_screen.apply_layout(portrait)
	pact_screen.apply_layout(portrait)
	legend_screen.apply_layout(portrait)
	_refresh_hud()
	if state == State.WAIT and role == Role.PITCH:
		hud.set_pitch_info(_pitch_prompt(), Color.WHITE)


func _bat_cam_pos() -> Vector3:
	return BAT_CAM_POS_PORTRAIT if portrait else BAT_CAM_POS


func _bat_cam_look() -> Vector3:
	return BAT_CAM_LOOK_PORTRAIT if portrait else BAT_CAM_LOOK


func _bat_cam_fov() -> float:
	return BAT_CAM_FOV_PORTRAIT if portrait else BAT_CAM_FOV


func _pitch_cam_fov() -> float:
	return PITCH_CAM_FOV_PORTRAIT if portrait else PITCH_CAM_FOV


func _pitch_prompt() -> String:
	return "選球種、點畫面瞄準進壘點並開始投球" if touch_ui else "選球種、滑鼠瞄準進壘點，點一下開始投球"


# ---------------------------------------------------------------- 選單

func _start_game() -> void:
	if kind == GameKind.CHALLENGE:
		challenge_screen.open()
		return
	if kind == GameKind.TOUR:
		tour_screen.open()
		return
	if kind == GameKind.SEASON:
		season_screen.open()
		return
	if kind == GameKind.GAME and roster.problem() != "":
		team_screen.open("先把球隊組好才能比賽：" + roster.problem())
		return
	if _offer_tutorial():
		return
	mode = Mode.PLAY
	menu.hide_menu()
	hud.visible = true
	_new_game()
	_snap_camera()


## 第一次要打擊時先問要不要學。
func _offer_tutorial() -> bool:
	if tutorial_seen or tutorial or session or autoplay or _pause_demo or not debug_cam.is_empty() or kind == GameKind.PITCH_PRACTICE:
		return false
	_tutorial_next = kind
	tutorial_panel.ask()
	return true


func _begin_tutorial() -> void:
	tutorial_panel.close()
	_tutorial_next = kind
	kind = GameKind.BAT_PRACTICE
	tutorial = BattingTutorial.new()
	_start_game()


## 教學結束（學完或略過）。start：接著開始原本要玩的模式。
func _end_tutorial(start: bool) -> void:
	tutorial = null
	tutorial_panel.close()
	kind = _tutorial_next
	tutorial_seen = true
	_save_batting_prefs()
	_refresh_hud()    # 選單的模式要跟著換回來
	if start and kind in [GameKind.CHALLENGE, GameKind.TOUR, GameKind.SEASON]:
		_open_main_menu()    # 這幾種要先選關，回選單再進去
	elif start:
		_start_game()


## 開始一場特殊比賽。借用球員的位置之外還是用自己的球隊，所以球隊要先組好。
func _start_session(s: Session) -> void:
	if roster.problem() != "":
		_hide_mode_screens()
		team_screen.open("先把球隊組好才能開始：" + roster.problem())
		return
	session = s
	kind = GameKind.GAME
	_hide_mode_screens()
	_start_game()


func _hide_mode_screens() -> void:
	challenge_screen.visible = false
	tour_screen.visible = false
	season_screen.visible = false


## 四支對手後半季各補強一位不同的明星。
func _season_guests() -> Array:
	var out := []
	for _i in OPPONENTS.size():
		out.append(StarTeam.pick_guest(roster.owned, roster.slots.values() + out, rng))
	return out


## 球季的一場打完：記成績，球季結束就發獎勵。
func _season_over(done: SeasonSession) -> void:
	var lines := []
	for s in 9:
		lines.append([my_hitters[s]["card"]["id"], today.get(GameState.HOME * 9 + s, {})])
	var before: Dictionary = season.run.duplicate(true)
	var score := [game.score[GameState.AWAY], game.score[GameState.HOME]]
	var rep := season.report(score, lines, rng)
	var coins := roundi(WIN_COINS * roster.staff.mult("win_coins") if done.success else LOSS_COINS * roster.staff.mult("loss_coins"))
	if done.success:
		_career("win")
	var ended := {}
	if rep["over"]:
		coins += SEASON_COINS if rep["champion"] else SEASON_END_COINS
		_career("title", int(rep["champion"]))
		var stats: Dictionary = before["stats"]
		for l: Array in lines:
			var total: Dictionary = stats.get(l[0], {})
			for k: String in l[1]:
				total[k] = int(total.get(k, 0)) + int(l[1][k])
			stats[l[0]] = total
		var mvp: String = Season.leaders(stats)[0]["id"]
		ended = {"champion": rep["champion"], "winner": rep["winner"], "rank": int(rep["rank"]), "stats": stats, "mvp": mvp, "coins": coins,
			"trained": rep["champion"] and roster.train(mvp)}
		if ended["trained"]:
			roster.save()
	career.earn(coins)
	season_screen.show_result(done.result, rep, ended)


## 特殊比賽分出結果：記錄進度，換成那個模式的結果畫面。
func _session_over() -> void:
	mode = Mode.MENU
	Engine.time_scale = 1.0
	hud.visible = false
	_log("session over success %s counts %s" % [session.success, session.counts])
	if "--quit-on-over" in OS.get_cmdline_user_args():   # 量測難度用
		get_tree().quit()
	if session.success:
		sfx.cheer(1.0, 2.5)
		fireworks.launch(10, 4.0)
	else:
		sfx.groan()
	var done := session
	_leave_session()
	if done is Challenge:
		var gained := progress.add_stars(done.def["id"], done.stars())
		_career("stars", gained)
		career.earn(STAR_COINS * gained)
		challenge_screen.show_result(done, gained)
	elif done is TourSession:
		var before: Dictionary = tour.run.duplicate(true)
		if done.success:
			_career("win")
			_career("tour")
			if tour.is_boss():
				_career("clear")
			career.earn(roundi((BOSS_COINS if tour.is_boss() else STAGE_COINS) * roster.staff.mult("win_coins")))
		tour_screen.show_result(done.result, tour.report(done.result, rng), before)
	elif done is SeasonSession:
		_season_over(done)
	_grow(done.success, not done is Challenge)


## 記一筆生涯統計，剛好完成每日任務就跳提示。
func _career(stat: String, n := 1) -> void:
	for text in career.add(stat, n):
		hud.popup("任務完成：" + text, Color("86efac"))


## 離開特殊比賽，主選單的模式回到原本選的那一個。
func _leave_session() -> void:
	if session is Challenge:
		kind = GameKind.CHALLENGE
	elif session is TourSession:
		kind = GameKind.TOUR
	elif session is SeasonSession:
		kind = GameKind.SEASON
	session = null
	_refresh_hud()


var _after_card := Callable()    # 挑完獎勵卡之後要回到哪個畫面


func _claim_star_card() -> void:
	_after_card = func() -> void:
		progress.claim_milestone()
		challenge_screen.open()
	challenge_screen.visible = false
	_show_big_reward("星星獎勵")


## 重要的獎勵：挑一張強力球員卡，全部收藏完了就挑一份大禮。
func _show_big_reward(title: String) -> void:
	var ids := roster.offers("first", rng)
	if ids.is_empty():
		gift_screen.show_gifts(GiftScreen.Gifts.offers(roster, "first", rng), title + "：挑一份大禮")
	else:
		team_screen.show_reward(ids, title + "：挑一張球員卡")


func _on_team_closed() -> void:
	menu.set_team(roster)
	if _after_card.is_valid():
		var next := _after_card
		_after_card = Callable()
		next.call()
	else:
		menu.set_covered(false)


## 換上這場的球場。練習模式和全壘打大賽固定用標準球場，紀錄才能互相比較。
func _set_park() -> void:
	var i := 0
	if game:
		i = session.park() if session else (park if park < Parks.LIST.size() else rng.randi() % Parks.LIST.size())
	park_def = Parks.LIST[i]
	Parks.apply_physics(park_def, Parks.roll_wind(park_def, rng))
	hud.set_wind(BallPhysics.wind)
	if _look != i:
		_look = i
		Parks.apply_look(self, park_def)


## 特殊比賽加的倍率，沒有就是 default。
func _rule(key: String, default := 1.0) -> float:
	var v := float(session.rules.get(key, default)) if session else default
	if not skill.is_empty():
		v = v * float(skill.get("mul", {}).get(key, 1.0)) + float(skill.get("add", {}).get(key, 0.0))
	return v


## 開場字幕最後加上這場帶的功法。
func _skill_note() -> String:
	return "" if skill.is_empty() else "\n功法「%s」：%s" % [skill["name"], skill["desc"]]


func _new_game() -> void:
	_end_celebration()
	squad.clean_up()
	hud.hide_bullpen()
	batter_override = 0
	_reset_stats()
	# 功法只在一般比賽和球季有效，挑戰和闖關有自己的平衡
	skill = dojo.skill() if kind == GameKind.GAME and (session == null or session is SeasonSession) else {}
	var opp := session.opponent() if session else opponent
	teams_def = [OPPONENTS[opp], HOME_TEAM]
	if session:
		var star := session.team()
		if not star.is_empty():
			teams_def[0] = star
			opp = -1
		elif session.guest() != "":
			teams_def[0] = StarTeam.with_guest(teams_def[0], CPU_LINEUP, session.guest())
			opp = -1
		teams_def[0] = teams_def[0].merged({"mods": _times(teams_def[0]["mods"], session.cpu_mods())}, true)
	elif kind == GameKind.GAME:
		var id := _pick_guest()
		if id != "":
			teams_def[0] = StarTeam.with_guest(teams_def[0], CPU_LINEUP, id)
			opp = -1                 # 背號跟平常不一樣，下一場要重建
		if rival > 0:
			teams_def[0] = teams_def[0].merged({"mods": _times(teams_def[0]["mods"], _rival_mods(rival))}, true)
	if _built_opponent != opp or opp < 0:
		_built_opponent = opp
		squad.rebuild_team(0, teams_def[0])
	game = GameState.new(session.innings() if session else innings) if kind == GameKind.GAME else null
	_set_park()
	if session:
		session.setup(game)
	if game:
		_field_team()
	if game and not force_bases.is_empty():
		game.top = not force_bottom
		if force_bottom:
			game.line[GameState.HOME].append(0)
		for b in 3:
			game.bases[b] = b + 3 if force_bases[b] > 0 else -1
	cpu_pitcher_hand = 1 if rng.randf() < 0.7 else -1
	practice_slot = 0
	pitch_count = [0, 0]
	pitchers_used = [1, 1]
	_runs_seen = game.score[GameState.HOME] if game else 0
	special.reset(60.0 if session is Challenge else 30.0)
	special_type = ""
	box = {"bat": {}, "pitch": {}}
	today = {}
	pitch_lines = {}
	_make_wish()
	steal_from = -1
	pa_new = true
	recent_pitches.clear()
	player_recent.clear()
	power_swing = false
	extras = BattingExtras.new()
	if "--focus-full" in OS.get_cmdline_user_args():   # 截圖用
		extras.focus = 1.0
	bunting = false
	ai_bunt = false
	bunt_shown = false
	bunt_play = false
	derby_hr = 0
	derby_outs = 0
	derby_longest = 0.0
	derby_score = 0
	derby_combo = 0
	derby_pitches = 0
	derby_golden = false
	if derby_targets == null and kind == GameKind.DERBY:
		derby_targets = DerbyTargets.new()
		add_child(derby_targets)
		derby_targets.hit.connect(_on_derby_target)
	if derby_targets:
		derby_targets.visible = kind == GameKind.DERBY
		derby_targets.reset()
	half_break = false
	Engine.time_scale = 1.0
	slowmo = false
	_apply_sides()
	_enter(State.WAIT)
	_refresh_hud()
	if session:
		var intro := session.intro()
		hud.show_banner(intro[0], Color("fbbf24"), intro[1] + _skill_note(), true)
	elif game and teams_def[0].has("guest"):
		var star := CardRules.card(teams_def[0]["guest"])
		hud.show_banner("明星來襲！", Color("fbbf24"), "%s請來%s打第四棒%s%s" % [teams_def[0]["name"], star["name"],
			"" if roster.owned.has(star["id"]) else "，贏球就能挖角",
			"" if park_def == Parks.LIST[0] else "\n%s球場：%s" % [park_def["name"], park_def["desc"]]] + _skill_note(), true)
	elif game:
		hud.show_banner("PLAY BALL!", Color("fbbf24"), "%s（客・%s）vs %s（主）　%d 局制%s" % [teams_def[0]["name"], teams_def[0]["style"], teams_def[1]["name"], innings,
			"" if park_def == Parks.LIST[0] else "\n%s球場：%s" % [park_def["name"], park_def["desc"]]] + _skill_note(), true)
	elif kind == GameKind.DERBY:
		hud.show_banner("全壘打大賽", Color("fbbf24"), "熱氣球、飛碟都能打！黃金球 %d 分，%d 出局結束" % [DERBY_GOLD_POINTS, DERBY_OUTS], true)


## 這場對手有沒有請明星。第一場不請，讓新玩家先熟悉；測試用 --guest=id 指定。
func _pick_guest() -> String:
	if force_guest != "":
		return force_guest
	var played := 0
	for k: String in ["wins", "losses", "ties"]:
		played += int(records.get_value("game", k, 0))
	if autoplay or played == 0 or rng.randf() >= StarTeam.GUEST_CHANCE:
		return ""
	return StarTeam.pick_guest(roster.owned, roster.slots.values(), rng)


## 現在的打者是不是對手請來的明星。
func _facing_guest() -> bool:
	return game != null and role == Role.PITCH and teams_def[0].has("guest") and game.current_batter() == StarTeam.GUEST_SLOT


## 兩組倍率相乘；extra 沒有的 key 不變。
static func _times(mods: Dictionary, extra: Dictionary) -> Dictionary:
	var out := mods.duplicate()
	for k: String in extra:
		out[k] = float(out[k]) * float(extra[k])
	return out


## 把目前的陣容帶進這場比賽：能力、姓名、背號，投手從先發開始。
func _field_team() -> void:
	my_hitters = roster.hitters()
	my_pitchers = roster.pitchers()
	if session:
		var guests := session.guests(game)
		for k: Variant in guests:
			var c := CardRules.card(guests[k])
			if k is String:
				my_pitchers[0] = {"card": c, "slot": "SP", "stats": CardRules.stats_with(c["pit"], [0, 0, 0, 0, 0]), "traits": _own_traits(c), "guest": true}
			else:
				my_hitters[k] = {"card": c, "slot": my_hitters[k]["slot"], "stats": CardRules.stats_with(c["bat"], [0, 0, 0, 0, 0]), "traits": _own_traits(c), "guest": true}
	my_arm = 0
	arms_used = [0]
	sel_pitch = 0
	var home := HOME_TEAM.duplicate()
	home["names"] = my_hitters.map(func(h: Dictionary) -> String: return h["card"]["name"])
	home["numbers"] = my_hitters.map(func(h: Dictionary) -> int: return h["card"]["no"])
	teams_def[GameState.HOME] = home
	var field := [my_pitchers[0]["card"]["no"]]
	for s: String in CardRules.FIELD_SLOTS:
		field.append(_player_at(s)["card"]["no"])
	Look.cast = {}
	for p: Dictionary in my_hitters + my_pitchers:
		Look.cast[[HOME_TEAM["colors"]["word"], int(p["card"]["no"])]] = p["card"]
	squad.set_numbers(GameState.HOME, home["numbers"], field)


## 客串球員只帶天生的能力，不含玩家養成的部分。
static func _own_traits(c: Dictionary) -> Array:
	return [c["trait"]] if c.has("trait") else []


## 守 slot 這個位置的玩家球員（my_hitters 的一項）。
func _player_at(slot: String) -> Dictionary:
	for h: Dictionary in my_hitters:
		if h["slot"] == slot:
			return h
	return {}


## 依模式（與比賽的上下半局）決定玩家是投還是打，並換上對應的兩隊。
func _apply_sides() -> void:
	match kind:
		GameKind.GAME:
			role = Role.PITCH if game.top else Role.BAT
		GameKind.BAT_PRACTICE, GameKind.DERBY:
			role = Role.BAT
		_:
			role = Role.PITCH
	if role == Role.PITCH:
		_set_sides(GameState.HOME, GameState.AWAY)
	else:
		_set_sides(GameState.AWAY, GameState.HOME)
	hud.set_role(role == Role.PITCH)


## 目前打者在打線中的棒次。
func _batter_slot() -> int:
	return game.current_batter() if game else practice_slot


## 每個打席開始：決定左右打、左右投、守備站位與背號。
func _setup_plate_appearance() -> void:
	_cpu_bullpen()
	if game and mode == Mode.PLAY:
		var cue := _situation_cue()
		if cue != "" and cue != _last_cue:
			hud.popup(cue, Color("fbbf24"))
			if not game.top:
				sfx.charge()
		_last_cue = cue
		if balls + strikes == 0 and _facing_guest():
			hud.popup("明星打者 %s 上場！" % CardRules.card(teams_def[0]["guest"])["name"], Color("fde047"))
		if balls + strikes == 0:
			_log("up: team %d slot %d — %s" % [game.batting_team(), game.current_batter(), _today_text(game.batting_team(), game.current_batter())])
	var slot := _batter_slot()
	PlaySim.runner_speed = {}
	if game:
		for s in 9:
			PlaySim.runner_speed[s] = _hitter(game.batting_team(), s)["speed"]
	PlaySim.fielder_mods = _my_fielder_mods() if game and role == Role.PITCH else []
	if role == Role.PITCH:
		pitcher_hand = _side(pref_pitcher_hand, int(_my_pitcher()["card"]["hand"]) if game else 1)
		batter_side = int(_cpu_batter(slot)["side"]) if game else _side(pref_batter_side, 1)
	else:
		pitcher_hand = cpu_pitcher_hand if game else _side(pref_pitcher_hand, 1)
		var natural := int(my_hitters[slot]["card"]["side"]) if game else 1
		batter_side = _side(batter_override if game else 0, _side(pref_batter_side, natural if natural != 0 else -pitcher_hand))   # 左右開弓：站投手的反邊
	squad.set_alignment(batter_side)
	# 上一個打者跑回本壘得分後會被藏起來，同一個角色要再站上打擊區
	batter_char.visible = true
	batter_char.set_number(squad.number_of(squad.batting, slot))
	_animate_pitcher(0.0)


## 選單有指定左右就用指定的，沒有就用球員自己的。
static func _side(pref: int, natural: int) -> int:
	return pref if pref != 0 else natural


## 投手和八個守備位置的能力倍率，順序跟 PlaySim 的守備編號一樣。投手守備一律算平均。
func _my_fielder_mods() -> Array:
	var out := [CardRules.fielder_mults([0, 0, 0, CardRules.AVERAGE, CardRules.AVERAGE])]
	for s: String in CardRules.FIELD_SLOTS:
		out.append(CardRules.fielder_mults(_player_at(s)["stats"]))
	for m: Dictionary in out:
		m["range"] = float(m["range"]) * _rule("field_range")
		m["dive"] = float(m["dive"]) + _rule("field_dive", 0.0)
	return out


## 進入比賽時鏡頭直接就位（不從選單的環繞鏡頭慢慢飛過來）。
func _snap_camera() -> void:
	cam_shot = Shot.PLATE
	var v := _plate_view()
	rig.snap(v[0], v[1], v[2])
	_apply_rig()


## 投打對決的鏡頭：[位置, 看的點, 視角]。
func _plate_view() -> Array:
	if role == Role.PITCH:
		return [PITCH_CAM_POS * Vector3(float(pitcher_hand), 1.0, 1.0), PITCH_CAM_LOOK, _pitch_cam_fov()]
	var mirror := Vector3(float(batter_side), 1.0, 1.0)
	var v := BatView.view([_bat_cam_pos(), _bat_cam_look(), _bat_cam_fov()], Vector3(0.0, (ZONE_BOTTOM + ZONE_TOP) * 0.5, 0.0), bat_view, view_nudge)
	return [v[0] * mirror, v[1] * mirror, v[2]]


func _apply_rig() -> void:
	cam.position = rig.pos
	cam.look_at(rig.pos + rig.direction())
	cam.fov = rig.fov


## 闖關和球季落後時重來或離開，算輸掉這一場（不然命就沒有意義了）。
func _forfeit() -> bool:
	if not (session is TourSession or session is SeasonSession) or game == null or mode != Mode.PAUSED or game.result() >= 0:
		return false
	session.finish(game)
	_session_over()
	return true


func _restart() -> void:
	if _claim_offers() or _forfeit():
		return
	_new_game()
	_resume()
	_snap_camera()


func _resume() -> void:
	mode = Mode.PLAY
	tutorial_panel.visible = true
	menu.hide_menu()
	hud.visible = true


func _pause() -> void:
	mode = Mode.PAUSED
	tutorial_panel.visible = false
	hud.visible = false            # 球種清單和提示不要從選單後面透出來
	menu.show_pause("" if game == null else "%d 局%s　%s %d : %d %s" % [game.inning, "上" if game.top else "下", teams_def[0]["name"], game.score[0], game.score[1], teams_def[1]["name"]])
	menu.set_restart_text("重新開始（落後時算輸）" if session is TourSession or session is SeasonSession else "")


func _open_main_menu() -> void:
	if _claim_offers() or _forfeit():
		return
	hud.hide_bullpen()
	if tutorial:
		_end_tutorial(false)
	tutorial_panel.visible = true
	mode = Mode.MENU
	_end_celebration()
	if session:
		_leave_session()
	Engine.time_scale = 1.0
	slowmo = false
	steal_from = -1
	_enter(State.WAIT)
	hud.visible = false
	progress.save()
	menu.set_career(career.coins(), career.claimable())
	menu.show_title()


func _on_setting_changed(key: String, value: Variant) -> void:
	# 從暫停選單換左右打／左右投時，這一球作廢重投
	if key in ["batter_side", "pitcher_hand"] and (state == State.WINDUP or state == State.PITCH):
		_enter(State.WAIT)
	match key:
		"difficulty":
			_set_difficulty(int(value))
		"batter_side":
			pref_batter_side = int(value)
			_setup_plate_appearance()
		"pitcher_hand":
			pref_pitcher_hand = int(value)
			_setup_plate_appearance()
		"bat_style":
			_set_bat_style(int(value))
		"aids":
			_set_aids(int(value))
		"mode":
			kind = int(value)
		"innings":
			innings = int(value)
		"opponent":
			opponent = int(value)
		"rival":
			rival = int(value)
		"park":
			park = int(value)
		"background_sound":
			_set_background_sound(bool(value))
		"tempo":
			tempo = int(value)
		"view":
			bat_view = int(value)
		"path":
			show_path = bool(value)
		"window":
			window_size = int(value)
			WindowSize.apply(window_size)
			prefs.set_value("video", "window", window_size)
			prefs.save(SETTINGS_PATH)
	if key in SAVED_SETTINGS:
		prefs.set_value("menu", key, value)
		prefs.save(SETTINGS_PATH)
	_save_batting_prefs()
	_refresh_hud()


## 打擊的設定會記住。沒選過打擊方式的話，觸控螢幕預設「抓時機」（點一下就揮），滑鼠預設「輔助瞄準」。
func _load_batting_prefs() -> void:
	if "--autoplay" in OS.get_cmdline_user_args():
		bat_style = BattingAssist.Style.MANUAL
		return
	var touch := DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args()
	_set_difficulty(clampi(int(prefs.get_value("batting", "difficulty", difficulty)), 0, DIFFICULTIES.size() - 1))
	bat_style = clampi(int(prefs.get_value("batting", "style", BattingAssist.Style.TIMING if touch else BattingAssist.Style.LOCK)), 0, 2)
	show_ring = bool(prefs.get_value("batting", "ring", true))
	show_hint = bool(prefs.get_value("batting", "hint", show_hint)) and HINT_ALLOWED[difficulty]
	tutorial_seen = bool(prefs.get_value("batting", "tutorial_seen", false))
	coach.level = clampi(int(prefs.get_value("batting", "coach_level", BattingCoach.START)), 1, BattingCoach.LEVELS)
	batting.sync_ms = clampf(float(prefs.get_value("batting", "sync_ms", 0.0)), -BattingAssist.SYNC_MAX_MS, BattingAssist.SYNC_MAX_MS)
	tempo = clampi(int(prefs.get_value("batting", "tempo", 0)), 0, TEMPO_EXTRA.size() - 1)
	bat_view = clampi(int(prefs.get_value("batting", "view", 0)), 0, BatView.PRESETS.size() - 1)
	show_path = bool(prefs.get_value("batting", "path", false))
	view_nudge = BatView.clamp_nudge(prefs.get_value("batting", "view_nudge", Vector3.ZERO))


func _save_batting_prefs() -> void:
	if autoplay:
		return
	for kv: Array in [["difficulty", difficulty], ["style", bat_style], ["ring", show_ring], ["hint", show_hint], ["sync_ms", batting.sync_ms], ["coach_level", coach.level], ["tutorial_seen", tutorial_seen], ["tempo", tempo], ["view", bat_view], ["view_nudge", view_nudge], ["path", show_path]]:
		prefs.set_value("batting", kv[0], kv[1])
	prefs.save(SETTINGS_PATH)


func _set_bat_style(style: int) -> void:
	bat_style = style
	hud.set_bat_style(bat_style)


func _set_background_sound(on: bool) -> void:
	background_sound = on
	sfx.set_background_enabled(on)
	prefs.set_value("audio", "background", on)
	prefs.save(SETTINGS_PATH)


# ---------------------------------------------------------------- 建立場景

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 900.0
	add_child(cam)
	rig.snap(BAT_CAM_POS, BAT_CAM_LOOK, BAT_CAM_FOV)
	_apply_rig()


func _unshaded(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _build_ball() -> void:
	ball_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = BallPhysics.RADIUS * BALL_DRAWN   # 視覺上稍微放大，比較好追
	sm.height = sm.radius * 2.0
	ball_mesh.mesh = sm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/baseball.gdshader")
	ball_mesh.material_override = m
	add_child(ball_mesh)
	ball_mesh.visible = false

	ball_shadow = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.07
	c.bottom_radius = 0.07
	c.height = 0.002
	ball_shadow.mesh = c
	ball_shadow.material_override = _unshaded(Color(0, 0, 0, 0.45))
	ball_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball_shadow)
	ball_shadow.visible = false

	cross_marker = MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = BallPhysics.RADIUS
	cs.height = cs.radius * 2.0
	cross_marker.mesh = cs
	cross_marker.material_override = _unshaded(Color(1, 1, 1, 0.9))
	cross_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cross_marker)
	cross_marker.visible = false
	pitch_path = PitchPath.new()
	add_child(pitch_path)


func _build_zone() -> void:
	zone_frame = Node3D.new()
	add_child(zone_frame)
	var m := _unshaded(Color(1, 1, 1, 0.38))
	var w := PLATE_HALF * 2.0
	var h := ZONE_TOP - ZONE_BOTTOM
	var t := 0.008
	var parts := [
		[Vector3(w + t, t, t), Vector3(0, ZONE_TOP, 0)],
		[Vector3(w + t, t, t), Vector3(0, ZONE_BOTTOM, 0)],
		[Vector3(t, h, t), Vector3(-PLATE_HALF, (ZONE_TOP + ZONE_BOTTOM) * 0.5, 0)],
		[Vector3(t, h, t), Vector3(PLATE_HALF, (ZONE_TOP + ZONE_BOTTOM) * 0.5, 0)],
	]
	for p in parts:
		var b := BoxMesh.new()
		b.size = p[0]
		var mi := MeshInstance3D.new()
		mi.mesh = b
		mi.material_override = m
		mi.position = p[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		zone_frame.add_child(mi)


func _build_squad() -> void:
	squad = Squad.new()
	add_child(squad)
	fireworks = Fireworks.new()
	add_child(fireworks)
	victory = Victory.new()
	add_child(victory)
	fireworks.burst.connect(func(d: float) -> void: sfx.firework(d))
	squad.build(teams_def)
	for t in 2:
		var p: Character = squad.teams[t]["fielders"][PlaySim.P]
		p.position = Vector3(0, 0.25, RUBBER_Z)
		p.rotation.y = PI      # 面向本壘（+Z）
	_set_sides(GameState.AWAY, GameState.HOME)


## 換攻守：fielding 隊守備、batting 隊打擊。
func _set_sides(fielding_team: int, batting_team: int) -> void:
	squad.set_teams(fielding_team, batting_team)
	batter_char = squad.batter()
	pitcher_char = squad.pitcher()
	_reset_pitcher()


func _reset_pitcher() -> void:
	pitcher_char.position = Vector3(0, 0.25, RUBBER_Z)
	pitcher_char.rotation = Vector3(0, PI, 0)
	squad.react("")
	_animate_pitcher(-1.0)


func _build_bat() -> void:
	bat_node = BatMesh.build()
	add_child(bat_node)


func _release_point() -> Vector3:
	return Vector3(-0.55 * pitcher_hand, 1.80, RUBBER_Z + 1.85)



# ---------------------------------------------------------------- 主迴圈

func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.0001)
	_shot_clock += real_dt
	if stadium and sfx:
		stadium.set_excitement(sfx.cheer_level())
	_maybe_screenshot()
	if _pause_demo and mode == Mode.PLAY and _shot_clock > 0.8:
		_pause_demo = false
		_pause()
	if mode == Mode.PAUSED:
		return
	if not bot.is_empty() and state != State.PITCH:
		delta *= 8.0    # 量測難度時快轉投球以外的部分
	clock += delta
	if mode == Mode.MENU:
		if victory.active:
			victory.update(delta)
		else:
			_update_visuals(delta, real_dt)
		_update_camera(delta, real_dt)
		return
	state_time += delta
	_move_batter(real_dt)
	_nudge_view(real_dt)
	match state:
		State.WAIT:
			if autoplay and state_time >= 0.3 and state_time - delta < 0.3 and _can_call_steal() and (force_steal or randf() < 0.3):
				_call_steal()
			guess_settle = maxf(0.0, guess_settle - delta)
			if role == Role.BAT and state_time > _wait_time() and guess_settle <= 0.0 and not hud.cut_in.busy() and (tutorial == null or tutorial.ready(extras)):
				if not _cpu_pickoff():
					_enter(State.WINDUP)
		State.WINDUP:
			if role == Role.PITCH:
				_update_meter()
			if steal_from < 0 and role == Role.PITCH and state_time >= 0.05 and state_time - delta < 0.05:
				_cpu_steal()
			if state_time >= RELEASE_TIME:
				if role == Role.PITCH:
					_finalize_player_pitch()
				_release_pitch()
		State.IN_PLAY:
			_advance_play(delta)
		State.REPLAY:
			play_t += delta * 0.8
			if play_t >= replay_end:
				_end_replay()
		State.RESULT:
			if not play.is_empty():
				play_t += delta
			if kind == GameKind.DERBY and derby_outs >= DERBY_OUTS and state_time > 1.2:
				_derby_over()
			elif replay_pending and state_time > (3.0 if play["result"] == "hr" else 1.4):
				_start_replay()
			elif state_time > result_hold:
				if half_break:
					_change_half()
				else:
					_enter(State.WAIT)
	if pitcher_anim_t >= 0.0:
		pitcher_anim_t += delta
		_animate_pitcher(pitcher_anim_t)
	if role == Role.PITCH:
		_ai_batter()
		if autoplay:
			_autoplay_pitcher()
	elif autoplay:
		_autoplay()
	_simulate(delta)
	if not bot.is_empty() and state != State.WAIT and shot_path == "":
		return    # 量測難度時不畫，快好幾倍；兩球之間還是要更新守備位置
	_update_visuals(delta, real_dt)
	_update_camera(delta, real_dt)


func _maybe_screenshot() -> void:
	if shot_path != "" and _shot_index < shot_times.size() and _shot_clock >= shot_times[_shot_index]:
		var path := shot_path.replace("#", str(_shot_index))
		if OS.has_feature("web"):
			print("SHOT ", path)   # 網頁版由外部的瀏覽器自動化程式接手截圖
		else:
			get_viewport().get_texture().get_image().save_png(path)
			print("screenshot saved: ", path)
		_shot_index += 1
		if _shot_index >= shot_times.size() and "--shot-quit" in OS.get_cmdline_user_args():
			get_tree().quit()


func _simulate(delta: float) -> void:
	sim_accum += delta
	var steps := 0
	while sim_accum >= SIM_DT and steps < MAX_SIM_STEPS:
		sim_accum -= SIM_DT
		steps += 1
		_sim_step(SIM_DT)
	if steps >= MAX_SIM_STEPS:
		sim_accum = 0.0


func _sim_step(h: float) -> void:
	bat.advance(h)
	if not ball_active:
		return
	var prev := ball.pos
	if state == State.PITCH:
		BallPhysics.integrate(ball, h)
		BallPhysics.ground(ball)
		if force_hit != Vector3.ZERO and not made_contact and ball.pos.z > -0.4:
			_force_contact()
			return
		if bunting and not made_contact and not swung:
			var bc := _bunt_contact(prev, ball.pos)
			if not bc.is_empty():
				_on_bunt(bc)
				return
			var past := maxf(vis_hands.z, (vis_hands + vis_dir * BatModel.LENGTH).z) + 0.08
			if prev.z < past and ball.pos.z >= past and _bunt_offered(ball.pos):
				swung = true
				miss_note = "觸擊沒碰到球"
		if not made_contact and bat.can_hit():
			var forgive := float(DIFFICULTIES[difficulty]["ai_forgive" if role == Role.PITCH else "forgive"]) * _power_forgive()
			var c := Contact.check(bat, ball.pos, forgive)
			if not c.is_empty():
				_on_contact(c)
				return
		if kind != GameKind.DERBY:
			var touched := BatterBody.check(prev, ball.pos, batter_side, _stance())
			if not touched.is_empty():
				_on_body_hit(touched)
				return
		var hands_z := BatModel.contact_z_for(_stance())
		if not passed_hands and prev.z < hands_z and ball.pos.z >= hands_z:
			passed_hands = true
			_note_miss_timing()
		if not crossed_plate and prev.z < 0.0 and ball.pos.z >= 0.0:
			crossed_plate = true
			var f := -prev.z / (ball.pos.z - prev.z)
			crossing = prev.lerp(ball.pos, f)
			_show_cross_marker()
		if ball.pos.z >= CATCHER_Z:
			_on_catcher()
	elif not body_hit.is_empty():
		BallPhysics.integrate(ball, h)
		BallPhysics.ground(ball)


# ---------------------------------------------------------------- 投球

func _choose_pitch() -> void:
	if kind == GameKind.DERBY:
		pitch_key = "FF" if randf() < 0.8 else "CH"
		pitch_def = PitchLibrary.PITCHES[pitch_key]
		pitch_target = Vector2(randf_range(-0.14, 0.14), randf_range(0.6, 0.95))
		pitch_mph = float(pitch_def["mph"]) * 0.82 * randf_range(0.98, 1.02)
		derby_pitches += 1
		derby_bonus = 0
		derby_golden = derby_pitches % DERBY_GOLD_EVERY == 0
		if derby_golden:
			hud.popup("黃金球！轟出去算 %d 分" % DERBY_GOLD_POINTS, Color("fde047"))
		return
	if tutorial:
		var lesson := tutorial.pitch()
		pitch_key = lesson["key"]
		pitch_def = PitchLibrary.PITCHES[pitch_key]
		pitch_target = lesson["target"]
		pitch_mph = float(pitch_def["mph"]) * BattingTutorial.SPEED
		return
	var weights := MindGame.cpu_weights(balls, strikes, recent_pitches, wary)
	guess_odds = MindGame.family_odds(weights)
	pitch_key = MindGame.pick(weights, randf())
	recent_pitches.append(pitch_key)
	if recent_pitches.size() > 3:
		recent_pitches.pop_front()
	pitch_def = PitchLibrary.PITCHES[pitch_key]
	var zone_prob := 0.75 if _coaching() else 0.6    # 練習時多投好球
	if balls == 3:
		zone_prob = 0.85
	elif strikes == 2 and balls < 2:
		zone_prob = 0.42
	if randf() < zone_prob:
		pitch_target = Vector2(randf_range(-0.19, 0.19), randf_range(ZONE_BOTTOM + 0.05, ZONE_TOP - 0.05))
	else:
		match randi() % 4:
			0: pitch_target = Vector2(randf_range(0.27, 0.42), randf_range(0.45, 1.0))
			1: pitch_target = Vector2(randf_range(-0.42, -0.27), randf_range(0.45, 1.0))
			2: pitch_target = Vector2(randf_range(-0.25, 0.25), randf_range(0.20, 0.42))
			_: pitch_target = Vector2(randf_range(-0.25, 0.25), randf_range(1.12, 1.28))
	if pitch_key in ["CU", "CH"]:
		pitch_target.y -= 0.08
	var tired := _fatigue(GameState.AWAY) if game else 0.0
	var mods: Dictionary = teams_def[0]["mods"] if game else {"velo": 1.0, "control": 1.0}
	var miss := (0.035 + 0.05 * tired) * float(mods["control"]) * float(park_def.get("control", 1.0))
	pitch_target += Vector2(randfn(0.0, miss), randfn(0.0, miss))
	if force_hbp or (game and randf() < CPU_WILD_INSIDE * (1.0 + tired) * float(mods["control"])):
		pitch_target = _inside_miss()
	var pace := coach.speed() if _coaching() else float(DIFFICULTIES[difficulty]["speed"])
	pitch_mph = float(pitch_def["mph"]) * pace * float(mods["velo"]) * (1.0 - 0.05 * tired) * randf_range(0.985, 1.01)


## 失控的內角球：往打者身上跑，高度避開頭部。
func _inside_miss() -> Vector2:
	var x := BatModel.body_x_for(batter_side, _stance()) + batter_side * randf_range(0.0, 0.25)
	return Vector2(x, randf_range(0.45, 1.3))


## 投手疲勞：0 = 精神飽滿，1 = 完全沒力。能投幾球依比賽局數放大，玩家的投手再乘上球員卡的體力。
func _fatigue(team: int) -> float:
	var stamina := _stamina(team)
	return clampf((pitch_count[team] - 0.6 * stamina) / (0.6 * stamina), 0.0, 1.0)


func _stamina(team: int) -> float:
	var base := 12.0 * game.innings + 30.0
	return base * float(CardRules.pitcher_mults(_my_pitcher()["stats"])["stamina"]) if team == GameState.HOME else base


## 體力條：1 = 滿的，0.5 開始變累，0 = 完全沒力。
func _stamina_left(team: int) -> float:
	return clampf(1.0 - pitch_count[team] / (1.2 * _stamina(team)), 0.0, 1.0)


func _can_change_pitcher() -> bool:
	return game != null and role == Role.PITCH and mode == Mode.PLAY and state == State.WAIT and pitchers_used[GameState.HOME] <= BULLPEN and pitch_count[GameState.HOME] > 0


func _change_pitcher(team: int) -> void:
	pitch_count[team] = 0
	pitchers_used[team] += 1
	if team == GameState.HOME:
		var c: Dictionary = _my_pitcher()["card"]
		hud.popup("換投！%s 上場" % c["name"], Color("93c5fd"))
	else:
		hud.popup("%s換投！（第 %d 任投手）" % [teams_def[team]["name"], pitchers_used[team]], Color("93c5fd"))
	_log("pitching change %d" % team)
	_refresh_hud()


## 打開牛棚，讓玩家挑下一位投手（再按一次關掉）。
func _player_change_pitcher() -> void:
	if not _can_change_pitcher() or hud.bullpen_open():
		hud.hide_bullpen()
		return
	var items := []
	for i in my_pitchers.size():
		if not i in arms_used:
			items.append({"index": i, "card": my_pitchers[i]["card"], "stats": my_pitchers[i]["stats"], "traits": my_pitchers[i]["traits"]})
	hud.show_bullpen(items)


## 換上 my_pitchers 的第 i 位。
func _bring_in(i: int) -> void:
	hud.hide_bullpen()
	if not _can_change_pitcher() or i in arms_used:
		return
	my_arm = i
	arms_used.append(i)
	player_recent.clear()
	sel_pitch = 0
	pitcher_char.set_number(str(_my_pitcher()["card"]["no"]))
	_change_pitcher(GameState.HOME)
	_setup_plate_appearance()


## 電腦投手累了而且牛棚還有人就換投（在打席之間換）。
func _cpu_bullpen() -> void:
	if game and game.fielding_team() == GameState.AWAY and _fatigue(GameState.AWAY) > 0.25 and pitchers_used[GameState.AWAY] <= BULLPEN:
		_change_pitcher(GameState.AWAY)


func _release_pitch() -> void:
	if game:
		pitch_count[game.fielding_team()] += 1
		if session:
			session.tally("pitches")
		if role == Role.PITCH:
			box["pitch"]["pitches"] = int(box["pitch"].get("pitches", 0)) + 1
	var release := _release_point()
	var spin := PitchLibrary.spin_vector(pitch_def, pitcher_hand)
	var speed := pitch_mph / MPH
	var target := Vector3(pitch_target.x, pitch_target.y, 0.0)
	ball.pos = release
	ball.flutter = pitch_def.get("flutter", Vector3.ZERO)
	ball.vel = BallPhysics.solve_launch(release, target, speed, spin, ball.flutter)
	ball.spin = spin
	ball.on_ground = false
	ball_active = true
	predicted_cross = BallPhysics.simulate_to_plane(release, ball.vel, spin, _aim_plane_z(), BallPhysics.STEP, ball.flutter)["pos"]
	flight_time = BallPhysics.simulate_to_plane(release, ball.vel, spin, BatModel.contact_z_for(_stance()), BallPhysics.STEP, ball.flutter)["t"]
	pitch_path.clear()
	var info := "%s　%d mph" % [pitch_def["name"], roundi(pitch_mph)]
	path_live = false
	if show_path:
		pitch_path.show_pitch(BallPhysics.trace_to_plane(release, ball.vel, spin, 0.0, PATH_SPACING, ball.flutter), BallPhysics.trace_to_plane(release, ball.vel, Vector3.ZERO, 0.0, PATH_SPACING), pitch_def["color"])
		info += "　" + _break_text()
	if role == Role.PITCH:
		info += "　" + _meter_verdict()
		_plan_ai_swing(release)
		if not ai_plan.get("bunt", false) and bunting:
			bunting = false
	_pitch_info = info
	if role == Role.PITCH or bool(DIFFICULTIES[difficulty]["reveal"]):
		hud.set_pitch_info(info, pitch_def["color"])
	else:
		hud.set_pitch_info("", Color.WHITE)
	if role == Role.BAT:
		_release_extras()
	stats["pitches"] += 1
	trail.clear()
	trail.hide_bend = false
	trail.width = 0.04 if show_path else 0.025
	trail.color = Color(1.0, 1.0, 1.0, 0.75)
	(ball_mesh.material_override as ShaderMaterial).set_shader_parameter("golden", float(derby_golden and kind == GameKind.DERBY))
	if kind == GameKind.DERBY:
		if derby_golden:
			trail.color = Color(1.0, 0.8, 0.2, 0.9)
	if special_type != "":
		trail.color = Color(SpecialPitch.TYPES[special_type]["color"], 0.95)
		trail.width = 0.09
	bunt_shown = bunting and squad.corners_set()
	_enter(State.PITCH)


## 球出手：結算猜球，有預約專注就進入慢動作。
func _release_extras() -> void:
	if kind == GameKind.DERBY:
		extras.guess = BattingExtras.Guess.NONE
	if tutorial or kind == GameKind.DERBY:
		guess_odds = MindGame.family_odds(MindGame.cpu_weights(0, 0, []))
	var g := extras.release(pitch_key, guess_odds)
	if g != 0:
		hud.popup("猜中了！" if g > 0 else "猜錯了…", Color("d8b4fe") if g > 0 else Color("9ca3af"))
	if tutorial == null:
		MindGame.adapt(wary, extras.guess, BattingExtras.GROUPS[pitch_key])
	if extras.slowing:
		_set_time_scale(BattingExtras.SLOW)
	if bot_extras:
		_log("extras focus=%d guess=%d" % [int(extras.slowing), g])


func _can_guess() -> bool:
	return kind != GameKind.DERBY and (state == State.WAIT or state == State.RESULT or (state == State.WINDUP and state_time < 0.7))


func _next_guess() -> void:
	if role == Role.BAT and mode == Mode.PLAY and _can_guess():
		extras.next_guess()
		guess_settle = GUESS_SETTLE


func _pick_guess(which: int) -> void:
	if role == Role.BAT and mode == Mode.PLAY and _can_guess():
		extras.pick_guess(which)
		guess_settle = GUESS_SETTLE


## 現在給玩家看的各類球路機率；教學的球是排好的，不顯示。
func _shown_odds() -> PackedFloat32Array:
	if tutorial or kind == GameKind.DERBY:
		return PackedFloat32Array()
	return MindGame.family_odds(MindGame.cpu_weights(balls, strikes, recent_pitches, wary))


## 電腦打者決定這一球等什麼。
func _ai_sit_down() -> void:
	var who := "%s/%d" % [teams_def[0].get("name", "") if game else "practice", _batter_slot()]
	ai_sit_odds = MindGame.sit_odds(ai_sit, MindGame.families_of(_pitch_keys()), player_recent, ai_fooled_by, strikes, MindGame.stubborn(who))
	if bunting:
		ai_sit_odds = PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	ai_sit = MindGame.sit(ai_sit_odds, randf())


func _toggle_focus() -> void:
	if role != Role.BAT or mode != Mode.PLAY or state == State.PITCH:
		return
	if not extras.toggle_focus():
		hud.popup("專注力還沒滿", Color("e5e7eb"))


func _gain_focus(what: String) -> void:
	if role == Role.BAT and extras.gain(what):
		hud.popup("專注力滿了！", Color("93c5fd"))
	if role == Role.BAT and kind != GameKind.DERBY and what in ["hit", "hr", "k"] and extras.warm(what != "k"):
		hud.popup(BattingExtras.HEAT_NAMES[extras.heat] if what != "k" else "手感降溫", Color("fb923c") if what != "k" else Color("9ca3af"))


func _in_zone(p: Vector3) -> bool:
	var r := BallPhysics.RADIUS
	return absf(p.x) <= PLATE_HALF + r and p.y >= ZONE_BOTTOM - r and p.y <= ZONE_TOP + r


func _show_cross_marker() -> void:
	cross_marker.position = crossing
	var m: StandardMaterial3D = cross_marker.material_override
	m.albedo_color = Color(1.0, 0.85, 0.25, 0.95) if _in_zone(crossing) else Color(0.45, 0.75, 1.0, 0.95)
	cross_marker_time = 0.0
	cross_marker.visible = true


func _wait_time() -> float:
	var extra: float = TEMPO_EXTRA[tempo]
	if kind == GameKind.DERBY:
		return 0.7 + extra
	return (WAIT_TIME if balls + strikes == 0 else WAIT_TIME_NEXT_PITCH) + extra


## 這一球比完全不變化的球偏了多少，箭頭是畫面上的方向。
func _break_text() -> String:
	var d := pitch_path.shift() * 100.0
	# 打擊鏡頭朝投手看，畫面右 = 世界 +x；投球鏡頭反過來
	var right := d.x if role == Role.BAT else -d.x
	return "變化 %s%d %s%d cm" % ["→" if right > 0.0 else "←", roundi(absf(d.x)), "↑" if d.y > 0.0 else "↓", roundi(absf(d.y))]


## 球通過擊球平面時記錄揮棒時機，揮空時告訴玩家差在哪裡。
func _note_miss_timing() -> void:
	if made_contact or bunting:
		return
	if not swung:
		miss_note = ""
		return
	if bat.finished or bat.t < BatModel.BLEND_TIME:
		miss_note = "太早出棒" if bat.finished else "太晚出棒"
		_show_swing_timing(-INF if bat.finished else INF)
		return
	var bat_ms := bat.theta() / bat.angular_speed * 1000.0
	_show_swing_timing(bat_ms)
	var dy := (aim.y - ball.pos.y) * 100.0
	var parts: Array[String] = []
	if absf(bat_ms) > 25.0:
		parts.append("%s %d ms" % ["太晚" if bat_ms > 0 else "太早", absi(roundi(bat_ms))])
	if absf(dy) > 3.0 and not (role == Role.BAT and bat_style == BattingAssist.Style.TIMING):    # 抓時機不用自己瞄準
		parts.append("揮棒位置偏%s %d cm" % ["高" if dy > 0 else "低", absi(roundi(dy))])
	miss_note = "、".join(parts)


## 電腦打者這一球揮得早還是晚，給投手當線索；差不多準就不說。
func _ai_timing_note() -> String:
	return miss_note.get_slice("、", 0) if miss_note.begins_with("太") else ""


func _show_swing_timing(ms: float) -> void:
	if role == Role.BAT:
		hud.show_timing(ms, PERFECT_MS)


func _on_catcher() -> void:
	ball_active = false
	path_live = true
	sfx.play_mitt()
	if kind == GameKind.DERBY:
		_derby_pitch_done(swung, false)
		return
	_call_pitch()


## 球打到打者身體，馬上死球。沒揮棒而且不是好球就是觸身球，保送上一壘；
## 有揮棒或球在好球帶內算好球（OBR 5.05(b)(2)、5.09(a)(6)）。沒被迫進壘的盜壘跑者都要回原壘。
func _on_body_hit(touched: Dictionary) -> void:
	body_hit = touched
	if not crossed_plate:
		# 還沒到本壘板就打到人：用原本的軌跡推算會從哪裡進壘
		crossing = BallPhysics.simulate_to_plane(ball.pos, ball.vel, ball.spin, 0.0, BallPhysics.STEP, ball.flutter)["pos"]
	if not passed_hands:
		passed_hands = true
		_note_miss_timing()
	ball.pos = touched["pos"]
	ball.vel = BatterBody.deflect(ball.vel, touched["normal"])
	ball.spin = Vector3.ZERO
	ball.flutter = Vector3.ZERO
	sfx.play_body_hit()
	shake = 0.45
	var steal := {}
	if game and steal_from > 0:
		steal = {"from": steal_from, "start": steal_jump - state_time}
	steal_from = -1
	if swung or _in_zone(crossing):
		if not steal.is_empty():
			play = PlaySim.dead_ball_play(game.bases, steal)
			play_t = 0.0
		_call_pitch()
		return
	_chart_pitch(Vector2(crossing.x, crossing.y), "hbp")
	_tally("hbp")
	var sub := "打到%s，保送上一壘" % touched["part"]
	if game:
		var before: Array[int] = game.bases.duplicate()
		var runs := game.walk()
		play = PlaySim.hbp_play(before, game.current_batter(), steal)
		squad.allow_catch_up()
		play_t = 0.0
		if runs > 0:
			sub = "擠回一分！"
			_on_runs_scored(runs)
	_end_plate_appearance(false)
	result_hold = 2.8
	if role == Role.BAT:
		sfx.groan()
	hud.show_banner("觸身球", Color("fbbf24"), sub, false)
	_log("%s hbp %s cross (%.2f, %.2f) → %s" % [pitch_key, touched["part"], crossing.x, crossing.y, sub])
	_check_half()
	_refresh_hud()
	_enter(State.RESULT)


## 幾好球三振、幾壞球保送。闖關模式的強化可以改。
func _strikes_needed() -> int:
	return 3 + int(_rule("strikes_bat" if role == Role.BAT else "strikes_pit", 0.0))


func _balls_needed() -> int:
	return 4 + (int(_rule("balls_bat", 0.0)) if role == Role.BAT else 0)


## 沒打出去的球判好壞球：三振、保送、盜壘都在這裡結算。
func _call_pitch() -> void:
	var title := ""
	var color := Color.WHITE
	var sub := ""
	if swung:
		strikes += 1
		title = "揮棒落空"
		color = Color("f87171")
		sub = miss_note if role == Role.BAT else _ai_timing_note()
	elif (crossed_plate or not body_hit.is_empty()) and _in_zone(crossing):
		strikes += 1
		title = "好球"
		color = Color("f87171")
		if role == Role.PITCH and body_hit.is_empty():
			sub = "站著看這一球進來"
	else:
		balls += 1
		title = "壞球"
		color = Color("93c5fd")
	result_hold = SWING_MISS_HOLD if swung else TAKE_HOLD
	if title != "壞球":
		stats["strike_pitches"] += 1
		squad.umpires.signal_call("strike")
	if title != "壞球":
		_momentum("whiff" if swung else "strike")
	if swung and role == Role.BAT:
		_coach_swing(false, true)
	if strikes >= _strikes_needed():
		_gain_focus("k")
	elif title == "壞球":
		_gain_focus("ball")
	var pitch_t := state_time
	_chart_pitch(Vector2(crossing.x, crossing.y), "swing" if swung else ("strike" if title == "好球" else "ball"))
	if strikes >= _strikes_needed():
		struck_out = true
		squad.react("strikeout")
		squad.umpires.signal_call("strikeout")
		title = "三振！"
		_tally("k")
		_momentum("k")
		if _facing_guest():
			career.earn(GUEST_K_COINS)
			hud.popup("三振明星！球探幣 +%d" % GUEST_K_COINS, Color("fde047"))
		if session and role == Role.BAT:
			session.batting_result(false)
		if game:
			game.apply_play(1, 0, game.bases, false, false)
			sub = _outs_text()
			if steal_from > 0 and game.outs < 3:
				var outs_before := sub
				sub = _resolve_steal(pitch_t)
				if play["result"] == "cs":
					title = "三振雙殺！"
				else:
					sub = outs_before + "　" + sub
		_end_plate_appearance(true)
		result_hold = 2.0
		if role == Role.PITCH:
			sfx.cheer(0.6, 1.2)
			color = Color("fbbf24")
		else:
			sfx.groan()
	elif balls >= _balls_needed():
		title = "保送"
		color = Color("93c5fd")
		_tally("bb")
		if game:
			var steal_run := {}
			var forced := steal_from == 1 or (steal_from == 2 and game.bases[0] >= 0)
			if steal_from > 0 and not forced:
				# 保送時捕手不會傳：盜壘的跑者直接上到下一個壘
				var lead := PlaySim.LEAD if steal_from == 1 else PlaySim.STEAL3_LEAD
				steal_run = PlaySim._run(game.bases[steal_from - 1], steal_from, steal_from + 1, steal_jump - pitch_t, lead)
				game.bases[steal_from] = game.bases[steal_from - 1]
				game.bases[steal_from - 1] = -1
			steal_from = -1
			var before: Array[int] = game.bases.duplicate()
			var runs := game.walk()
			play = PlaySim.walk_play(before, game.current_batter())
			if not steal_run.is_empty():
				play["runners"].append(steal_run)
			play_t = 0.0
			if runs > 0:
				sub = "擠回一分！"
				_on_runs_scored(runs)
		_end_plate_appearance(false)
		result_hold = 2.4
	elif game and steal_from > 0:
		sub = _resolve_steal(pitch_t)
	if not body_hit.is_empty() and strikes > 0:    # 三振的話球數已經歸零，說明留給出局數
		sub = "球打到身體，%s仍算好球" % ("有揮棒" if swung else "在好球帶內")
	hud.show_banner(title, color, sub, false)
	_log("%s %s %.0f mph → %s %s" % [pitch_key, "swing" if swung else "take", pitch_mph, title, sub])
	_check_half()
	_refresh_hud()
	_enter(State.RESULT)


# ---------------------------------------------------------------- 打擊

func _try_swing() -> void:
	if swung or not (state == State.WINDUP or state == State.PITCH):
		return
	if role == Role.BAT and bat_style != BattingAssist.Style.MANUAL and state == State.WINDUP:
		return    # 有輔助的時候，球還沒投出來就誤按不算揮棒
	if tutorial and not tutorial.can_swing():
		return
	# 擺觸擊再揮棒（假觸擊真打）：內野已經前壓，強勁滾地球比較容易穿過
	bunting = false
	swung = true
	swing_time = clock
	bat.swing_scale = 1.0 if role == Role.PITCH else float(DIFFICULTIES[difficulty]["swing"])
	bat.power = float(_ai_rating()["power"]) * float(ai_plan.get("power", 1.0)) if role == Role.PITCH else (POWER_SPEED if power_swing else 1.0)
	var head_start := _assist_swing() if role == Role.BAT else 0.0
	bat.start(aim, batter_side, _stance())
	bat.t = head_start
	sfx.play_whoosh()


## 揮棒那一刻的輔助：量出玩家早了還是晚了，抓時機模式決定揮棒位置。回傳揮棒要偷跑幾秒（校正固定的時間差）。
func _assist_swing() -> float:
	if state != State.PITCH or ball.vel.z <= 0.0 or ball.pos.z >= 0.0:
		return 0.0
	var left := float(BallPhysics.simulate_to_plane(ball.pos, ball.vel, ball.spin, BatModel.contact_z_for(_stance()), BallPhysics.STEP, ball.flutter)["t"])
	var late := (_press_lead() - left) * 1000.0
	# 慢動作時同樣的反應時間在遊戲裡比較短，不拿來當樣本
	var fix := (batting.sync_ms if HINT_ALLOWED[difficulty] else 0.0) * Engine.time_scale
	swing_late = late - fix
	if not extras.slowing:
		batting.note_swing(late)
	if bat_style == BattingAssist.Style.TIMING:
		var d: Dictionary = DIFFICULTIES[difficulty]
		aim = BattingAssist.timing_aim(predicted_cross, late - fix, difficulty, _reach(), float(d["lift"]), float(d["square"]), _outside_zone(), randfn(0.0, 1.0))
	return fix / 1000.0


## 打擊練習由教練決定球速；自動對戰（量測難度）照難度走。
func _coaching() -> bool:
	return kind == GameKind.BAT_PRACTICE and not autoplay


func _coach_swing(good: bool, miss: bool) -> void:
	if not _coaching() or bunt_play:
		return
	var tip := BattingCoach.advice(swing_late, aim.y - predicted_cross.y, bat_style != BattingAssist.Style.TIMING, _outside_zone() > 0.0, good)
	if tip != "":
		hud.show_tip(tip)
	if tutorial:
		return
	var change := coach.note(good, miss)
	if change != 0:
		hud.popup("球速%s！　等級 %d" % ["加快" if change > 0 else "放慢", coach.level], Color("86efac") if change > 0 else Color("93c5fd"))
		_save_batting_prefs()


func _press_lead() -> float:
	return BattingAssist.press_lead(float(DIFFICULTIES[difficulty]["swing"]))


## 玩家碰得到球的範圍：球心離球棒中心最多差這麼高（公尺）。
func _reach() -> float:
	return (BallPhysics.RADIUS + BatModel.BARREL_RADIUS) * float(DIFFICULTIES[difficulty]["forgive"]) * _power_forgive()


func _outside_zone() -> float:
	return BattingAssist.outside(predicted_cross, Vector3(PLATE_HALF, ZONE_BOTTOM, ZONE_TOP))


## 時機圈和進壘點提示：1 = 時機圈，2 = 進壘點，3 = 都開。職業難度都不提供。
func _aids() -> int:
	return (int(show_ring) + 2 * int(show_hint)) if HINT_ALLOWED[difficulty] else 0


func _set_aids(v: int) -> void:
	if not HINT_ALLOWED[difficulty]:
		return    # 職業沒有提示，留著原本的選擇，換回來時還在
	show_ring = v & 1 != 0
	show_hint = v & 2 != 0


## 換難度時進壘點提示跟著回到該難度的預設：輕鬆開、標準關（都可以再自己切換），職業不提供。
func _set_difficulty(d: int) -> void:
	difficulty = d
	show_hint = d == 0


func _on_contact(c: Dictionary) -> void:
	if role == Role.BAT:
		var d: Dictionary = DIFFICULTIES[difficulty]
		c["rho"] = clampf(float(c["rho"]) * float(d["square"]) + float(d["lift"]), -1.0, 1.0)
	var res := Contact.resolve(bat, ball.vel, c)
	if role == Role.BAT:
		var perfect := absf(float(res["theta"]) / bat.angular_speed) * 1000.0 <= PERFECT_MS
		res["perfect"] = perfect
		if perfect and game:
			_career("perfect")
			if session:
				session.tally("perfect")
		var boost := PERFECT_BOOST_TRAIT if "perfect" in _my_traits() else PERFECT_BOOST
		res["vel"] = (res["vel"] as Vector3) * float(_my_hitter()["power"]) * (boost if perfect else 1.0) * BattingAssist.STYLE_POWER[bat_style] * extras.power * extras.heat_power()
		if rng.randf() < _rule("crit", 0.0):
			res["vel"] = (res["vel"] as Vector3) * 1.1
			hud.popup("爆擊！", Color("fb923c"))
	elif game:
		res["vel"] = (res["vel"] as Vector3) * float(_my_pitcher_mults()["ev"]) * float(SpecialPitch.TYPES.get(special_type, {}).get("ev", 1.0))
	_apply_contact(res)


func _apply_contact(res: Dictionary) -> void:
	made_contact = true
	var at_contact := Vector2(ball.pos.x, ball.pos.y)
	stats["strike_pitches"] += 1
	ball.vel = res["vel"]
	ball.spin = res["spin"]
	ball.flutter = Vector3.ZERO
	ball.on_ground = false
	ball_active = false
	hit = res
	var v: Vector3 = res["vel"]
	var ev := v.length()
	hit["ev"] = ev
	hit["la"] = rad_to_deg(asin(clampf(v.y / maxf(ev, 0.01), -1.0, 1.0)))
	hit["spray"] = rad_to_deg(atan2(v.x, -v.z))
	hit["timing_ms"] = float(res["theta"]) / bat.angular_speed * 1000.0
	hit["carry"] = float(BallPhysics.simulate_carry(ball.pos, ball.vel, ball.spin)["carry"])
	var bases: Array[int] = [-1, -1, -1]
	if game:
		bases = game.bases
	var steal := {}
	if steal_from > 0:
		steal = {"from": steal_from, "start": steal_jump - state_time}
		steal_from = -1
	var human := not autoplay or moments_auto != ""
	play_force = {"send": false} if game != null and role == Role.BAT and human else {}
	moment_used = {}
	var rng_state := rng.state
	var p0 := ball.pos
	var v0 := ball.vel
	var s0 := ball.spin
	var bases0: Array[int] = bases.duplicate()
	var slot := _batter_slot()
	var outs0 := game.outs if game else 0
	var fielders0 := squad.positions()
	_resimulate = func() -> Dictionary:
		rng.state = rng_state
		return PlaySim.simulate(p0, v0, s0, bases0, slot, outs0, batter_side, rng, steal, bunt_play, bunt_shown, fielders0, play_force)
	play = _resimulate.call()
	squad.allow_catch_up()
	play_t = 0.0
	_events = {}
	var q: float = res["quality"]
	if not bunt_play:
		swing_fx.burst(ball.pos, q, bool(res.get("perfect", false)))
	if bunt_play:
		sfx.play_mitt()
	else:
		sfx.play_crack(q)
	if q > 0.3:
		_hitstop(0.035 + 0.075 * q)
	shake = 0.25 + 0.75 * q
	if q > 0.8 and ev > 42.0:
		hud.flash(0.25)
	slowmo_used = false
	trail.clear()
	trail.hide_bend = true
	trail.width = 0.07
	trail.color = BattingExtras.HEAT_COLORS[extras.heat if role == Role.BAT else 0]
	trail.width *= 1.0 + 0.3 * (extras.heat if role == Role.BAT else 0)
	_enter(State.IN_PLAY)
	if hit.get("perfect", false):
		hud.popup("完美時機！", Color("fde047"))
		hud.flash(0.3)
		shake = 1.0
		trail.color = Color(1.0, 0.82, 0.2, 1.0)
		trail.width = 0.11
	if not bunt_play:
		_show_swing_timing(hit["timing_ms"])
	_update_hit_panel()
	_chart_pitch(at_contact, "foul" if play["result"] == "foul" else "play")
	_log(("bunt " if bunt_play else "") + ("perfect " if hit.get("perfect", false) else "") + "contact %s ev %.1f mph la %.1f spray %.1f q %.2f timing %+.0f ms → %s %s" % [pitch_key, ev * MPH, hit["la"], hit["spray"], q, hit["timing_ms"], play["result"], play["desc"]])
	if autoplay:
		var th := ""
		for t in play["throws"]:
			th += " [%d→%d %.2f-%.2f]" % [int(t["by"]) + 1, int(t["to_fielder"]) + 1, t["t0"], t["t1"]]
		var rs := ""
		for r in play["runners"]:
			rs += " {%d→%d %.2f-%.2f%s}" % [r["from"], r["to"], r["start"], r["arrive"], " out" if r["out"] else ""]
		_log("  fielder %d at %.2f s, end %.2f |%s |%s" % [int(play["fielder"]) + 1, play["field_time"], play["end_time"], th, rs])


func _force_contact() -> void:
	var la := deg_to_rad(force_hit.y)
	var sp := deg_to_rad(force_hit.z)
	var dir := Vector3(sin(sp) * cos(la), sin(la), -cos(sp) * cos(la))
	ball.vel = dir * force_hit.x / MPH
	ball.spin = Vector3(dir.z, 0.0, -dir.x).normalized() * (-220.0 if force_hit.y > 0.0 else 120.0)
	ball.flutter = Vector3.ZERO
	swung = true
	bat.start(Vector3(0, 0.8, 0), batter_side, _stance())
	bat.t = BatModel.BLEND_TIME + BatModel.THETA_START / bat.angular_speed
	var res := {"vel": ball.vel, "spin": ball.spin, "quality": 0.9, "restitution": 0.5, "s": 0.66, "rho": 0.2, "theta": 0.0,
		"perfect": "--perfect" in OS.get_cmdline_user_args()}
	_apply_contact(res)


func _hitstop(duration: float) -> void:
	hitstop = true
	Engine.time_scale = 0.03
	get_tree().create_timer(duration, true, false, true).timeout.connect(func() -> void:
		hitstop = false
		Engine.time_scale = 0.35 if slowmo else 1.0)


func _set_time_scale(v: float) -> void:
	if not hitstop:
		Engine.time_scale = v


func _end_slowmo() -> void:
	slowmo = false
	_set_time_scale(1.0)


## 播放 play：全壘打放慢動作、跑者出局與得分的即時提示，播完就結算。
func _advance_play(delta: float) -> void:
	play_t += delta * play_speed
	if play["result"] == "hr":
		var hr_t := float(play["path"]["hr_index"]) * PlaySim.DT
		if not slowmo_used and play_t > hr_t - 0.9:
			slowmo = true
			slowmo_used = true
			_set_time_scale(0.35)
		if play_t >= hr_t and not _events.has("hr"):
			_events["hr"] = true
			_on_home_run()
	_update_moments()
	_play_events()
	# 全壘打大賽不等沒飛出去的球落地，節奏快一點
	var end := float(play["end_time"])
	if kind == GameKind.DERBY and play["result"] != "hr":
		end = minf(end, 1.6)
	if play_t >= end:
		_finish_play()


## 守備方還沒按、也還沒過時的關鍵時刻：{"key": "catch" / "throw", "t", "fielder", "window"}，沒有就是空字典。
func _pending_moment() -> Dictionary:
	if role != Role.PITCH or state != State.IN_PLAY or play.is_empty():
		return {}
	for key: String in ["catch", "throw"]:
		var m: Dictionary = play.get(key + "_moment", {})
		var window: float = MOMENT_WINDOW[key][difficulty]
		if not m.is_empty() and not moment_used.has(key) and play_t < float(m["t"]) + window:
			return {"key": key, "t": m["t"], "fielder": m["fielder"], "window": window}
	return {}


func _moment_showing(m: Dictionary) -> bool:
	return not m.is_empty() and play_t >= float(m["t"]) - MOMENT_LEAD


## 玩家在關鍵時刻按下去。抓到時機就保證接到／傳得又快又準，沒抓到就保證失手；回傳這一下有沒有被當成關鍵時刻的操作。
func _moment_press() -> bool:
	var m := _pending_moment()
	if not _moment_showing(m):
		return false
	var key: String = m["key"]
	var good := absf(play_t - float(m["t"])) <= float(m["window"])
	moment_used[key] = true
	play_force[key] = good
	play = _resimulate.call()
	squad.allow_catch_up()
	if key == "catch":
		hud.popup("美技！" if good else "沒撲到…", Color("86efac") if good else Color("f87171"))
	else:
		hud.popup("強肩！" if good else "傳偏了…", Color("86efac") if good else Color("f87171"))
	_log("  moment %s %s at %.2f (t %.2f ± %.2f) → %s %s" % [key, "good" if good else "bad", play_t, m["t"], m["window"], play["result"], play["desc"]])
	return true


## 打擊方：外野安打時領先的跑者還來得及決定要不要多衝一個壘。
func _send_option() -> Dictionary:
	if role != Role.BAT or state != State.IN_PLAY or play.is_empty() or moment_used.has("send"):
		return {}
	var o: Dictionary = play.get("send_option", {})
	if o.is_empty() or play_t > float(o["deadline"]):
		return {}
	return o


## 多衝一個壘的按鈕文字。職業難度不提示風險，要自己看球判斷。
func _send_label(o: Dictionary) -> String:
	if o.is_empty():
		return ""
	var text := "衝%s" % BASE_NAMES[int(o["to"])]
	if difficulty >= 2:
		return text
	var gap: float = o["gap"]
	return text + ("・有機會" if gap > -0.05 else ("・冒險" if gap > -0.25 else "・很冒險"))


func _send_runner() -> void:
	var o := _send_option()
	if o.is_empty():
		return
	moment_used["send"] = true
	play_force["send"] = true
	play = _resimulate.call()
	squad.allow_catch_up()
	hud.popup("衝%s！" % BASE_NAMES[int(o["to"])], Color("fde68a"))
	_log("  moment send %d→%d → %s %s" % [o["from"], o["to"], play["result"], play.get("sub", "")])


func _steal_or_send() -> void:
	if _send_option().is_empty():
		_call_steal()
	else:
		_send_runner()


func _update_moments() -> void:
	var m := _pending_moment()
	if _moment_showing(m) or not _send_option().is_empty():
		play_speed = 1.0
	var slow: bool = not m.is_empty() and m["key"] == "catch" and play_t > float(m["t"]) - DIVE_SLOW_TIME and play_t < float(m["t"])
	if slow != moment_slow:
		moment_slow = slow
		_set_time_scale(DIVE_SLOW_SCALE if slow else 1.0)
	if moments_auto == "":
		return
	if not _send_option().is_empty() and moments_auto == "good":
		_send_runner()
	elif not m.is_empty() and play_t >= float(m["t"]) - (0.0 if moments_auto == "good" else 0.5):
		_moment_press()


## 跑者被觸殺／封殺、跑回本壘的瞬間跳出提示。被第三個出局取消的分數不提示。
func _play_events() -> void:
	var scored := 0
	var allowed: int = play["runs"]
	var order: Array = play["runners"].duplicate()
	order.sort_custom(func(x, y): return float(x["arrive"]) < float(y["arrive"]))
	for r in order:
		var key := "r%d_%d" % [r["from"], r["id"]]
		if r["out"] and play_t >= float(r["out_time"]) and not _events.has(key + "out"):
			_events[key + "out"] = true
			hud.popup("出局！", Color("f87171"))
			sfx.play_mitt()
		if r["scored"] and not r["out"]:
			scored += 1
			if scored <= allowed and play_t >= float(r["arrive"]) and not _events.has(key + "run"):
				_events[key + "run"] = true
				hud.popup("得分！", Color("86efac"))
				if (role == Role.BAT) and play["result"] != "hr":
					sfx.cheer(0.45, 0.8)


func _on_home_run() -> void:
	stadium.scoreboard.flash("HOME RUN", Color("fbbf24") if role == Role.BAT else Color("f87171"))
	squad.react("homer")
	squad.umpires.signal_call("homer", 1)
	squad.umpires.signal_call("homer", 3)
	if role == Role.BAT:
		sfx.cheer(1.0, 2.5)
		fireworks.launch(8, 3.0)
	else:
		sfx.groan()
	hud.flash(0.35)
	get_tree().create_timer(0.5, true, false, true).timeout.connect(_end_slowmo)


func _on_runs_scored(runs: int) -> void:
	if runs <= 0:
		return
	if role == Role.BAT:
		sfx.cheer(0.7, 1.5)
	else:
		sfx.groan()


func _outs_text() -> String:
	if game == null:
		return ""
	return "三出局，攻守交換" if game.outs >= 3 else "%d 出局" % game.outs


func _finish_play() -> void:
	_end_slowmo()
	_gain_focus("hr" if play["result"] == "hr" else ("foul" if play["result"] == "foul" else ("hit" if play["hit"] else "out")))
	if kind == GameKind.DERBY:
		_derby_pitch_done(true, play["result"] == "hr")
		return
	_coach_swing(play["result"] != "foul" and float(hit["ev"]) > BattingCoach.GOOD_EV, false)
	var r: String = play["result"]
	var title: String = play["desc"]
	var sub: String = play.get("sub", "")
	var color := Color.WHITE
	var big := false
	if r == "foul" and bunt_play and strikes >= _strikes_needed() - 1:
		title = "觸擊界外，三振！"
		color = Color("fbbf24") if role == Role.PITCH else Color("f87171")
		strikes = 3
		_tally("k")
		if game:
			game.apply_play(1, 0, game.bases, false, false)
			sub = _outs_text()
		_end_plate_appearance(true)
		result_hold = 2.0
	elif r == "foul":
		title = "界外球"
		squad.umpires.signal_call("foul")
		color = Color("fde68a")
		if strikes < _strikes_needed() - 1:
			strikes += 1
		result_hold = FOUL_HOLD
	else:
		var is_hit: bool = play["hit"]
		var runs: int = play["runs"]
		var sac := false
		if bunt_play and r == "out" and (game == null or game.outs + int(play["outs"]) < 3):
			for rr in play["runners"]:
				if int(rr["from"]) > 0 and int(rr["to"]) > int(rr["from"]) and not rr["out"]:
					sac = true
			if sac:
				title = "犧牲觸擊成功"
				if role == Role.BAT:
					sfx.cheer(0.3, 0.8)
		elif bunt_play and is_hit:
			title = "觸擊安打！"
		if r == "hr":
			color = Color("fbbf24")
			big = true
			_tally("hr")
		elif is_hit:
			color = Color("86efac")
		elif r == "error":
			color = Color("fca5a5")
		else:
			color = Color("e5e7eb")
		if is_hit:
			_tally("hits")
			if role == Role.BAT and r != "hr":
				sfx.cheer(0.55, 1.0)
		_momentum("hr" if r == "hr" else ("hits" if is_hit else ("dp" if r == "dp" else "out")))
		if session and role == Role.BAT:
			session.batting_result(is_hit)
			if r == "hr" and _rule("hr_bonus", 0.0) > 0.0:
				runs += int(_rule("hr_bonus", 0.0))
				sub = "加分全壘打 +%d！" % int(_rule("hr_bonus", 0.0))
		if game:
			runs = _walkoff_cap(runs, r == "hr")
			game.apply_play(play["outs"], runs, play["bases_after"], is_hit, play["error"])
			if role == Role.BAT:
				_career("xbh", int(r in ["double", "triple", "hr"]))
				if r in ["double", "triple", "hr"]:
					_note(game.current_batter(), "xbh")
				if r == "hr":
					_career("far", roundi(float(hit["carry"]) * FT))
					_career("grand", int(int(play["runs"]) == 4))
			else:
				_career("dp", int(r == "dp"))
			if session:
				for t: Array in [["errors", play["error"]], ["dp", r == "dp"], ["xbh", r in ["double", "triple", "hr"]], ["bunts", bunt_play and (sac or is_hit)]]:
					if t[1]:
						session.tally(t[0])
			var extra: Array[String] = []
			if sub != "":
				extra.append(sub)
			if runs > 0 and r != "hr":
				extra.append("跑回 %d 分" % runs)
				_on_runs_scored(runs)
			if int(play["outs"]) > 0:
				extra.append(_outs_text())
			sub = "　".join(extra)
		stats["ev_sum"] += float(hit["ev"]) * MPH
		stats["ev_n"] += 1
		_end_plate_appearance(r != "sac_fly" and not sac)
		result_hold = 3.0 if r == "hr" else 2.4
	hud.show_banner(title, color, sub, big)
	_update_hit_panel()
	replay_pending = _is_highlight(play)
	_log("result: %s %s%s" % [title, sub, " (replay)" if replay_pending else ""])
	_check_half()
	_refresh_hud()
	_enter(State.RESULT)


## 打席開始時的局面提示，沒有特別的局面就回傳空字串。
func _situation_cue() -> String:
	var on := 0
	for b in game.bases:
		if b >= 0:
			on += 1
	var last := game.inning >= game.innings
	var lead := game.score[GameState.HOME] - game.score[GameState.AWAY]
	if not game.top and last and lead <= 0 and on + 1 > -lead:
		return "再見機會！"
	if game.top and last and lead > 0 and lead <= on + 1:
		return "追平分站上打擊區，守住！"
	if game.top and last and lead > 0 and game.outs == 0 and on == 0:
		return "關門時刻：再拿 3 個出局就贏了"
	if on == 3:
		return "滿壘！"
	if game.bases[1] >= 0 or game.bases[2] >= 0:
		return "得點圈有人" if not game.top else ""
	return ""


## 再見得分（OBR 5.08(b)）：最後一局下半超前的那一分進來比賽就結束，全壘打例外、全部算。
func _walkoff_cap(runs: int, homer: bool) -> int:
	if homer or game.top or game.inning < game.innings:
		return runs
	var need := game.score[GameState.AWAY] - game.score[GameState.HOME] + 1
	return mini(runs, need) if need > 0 else runs


## 全壘打大賽的每一球：有揮棒沒打成全壘打就是出局，沒揮棒不算。
func _derby_pitch_done(swing: bool, homer: bool) -> void:
	var title := "好球！" if not swing else "出局"
	var color := Color("e5e7eb")
	var sub := ""
	var big := false
	if derby_bonus > 0:
		derby_score += derby_bonus
	if homer:
		derby_hr += 1
		derby_combo += 1
		var points := DERBY_GOLD_POINTS if derby_golden else 1
		if derby_combo >= DERBY_COMBO:
			points += 1
		derby_score += points
		var ft := float(hit["carry"]) * FT
		derby_longest = maxf(derby_longest, ft)
		title = "全壘打！"
		color = Color("fbbf24")
		big = true
		sub = "%d ft　+%d 分" % [roundi(ft), points + derby_bonus]
		if derby_combo >= 2:
			sub += "　%d 連轟！" % derby_combo
		_tally("hr")
	elif swing:
		derby_outs += 1
		derby_combo = 0
		color = Color("f87171")
		if made_contact:
			sub = "%s（%d ft）" % [play["desc"], roundi(float(hit["carry"]) * FT)] if play["result"] != "foul" else "界外球"
		else:
			sub = "揮棒落空"
	else:
		title = "沒有揮棒"
		sub = "不算出局"
	result_hold = 2.2 if homer else (1.1 if swing else 0.8)
	if swing and made_contact:
		stats["ev_sum"] += float(hit["ev"]) * MPH
		stats["ev_n"] += 1
	hud.show_banner(title, color, sub, big)
	_refresh_hud()
	if derby_outs >= DERBY_OUTS:
		result_hold = 99.0
	_enter(State.RESULT)


func _on_derby_target(points: int, title: String, at: Vector3) -> void:
	derby_bonus += points
	if autoplay:
		print("[%6.1f] target +%d" % [clock, points])
	hud.popup("%s +%d" % [title, points], Color("fde047"))
	hud.flash(0.25)
	fireworks.pop(at)
	sfx.cheer(1.0, 1.5)


func _derby_over() -> void:
	mode = Mode.MENU
	var best := int(records.get_value("derby", "best", 0))
	var longest := float(records.get_value("derby", "longest", 0.0))
	var best_score := int(records.get_value("derby", "score", 0))
	var new_best := derby_score > best_score
	records.set_value("derby", "score", maxi(best_score, derby_score))
	_career("derby", derby_hr)
	career.earn(derby_score * DERBY_COINS)
	records.set_value("derby", "best", maxi(best, derby_hr))
	records.set_value("derby", "longest", maxf(longest, derby_longest))
	records.save(RECORDS_PATH)
	var sub := "%d 支全壘打　最遠 %d ft\n最佳紀錄 %d 分　球探幣 +%d" % [derby_hr, roundi(derby_longest), maxi(best_score, derby_score), derby_score * DERBY_COINS]
	if new_best:
		sfx.cheer(1.0, 2.5)
	hud.visible = false
	menu.show_game_over("%d 分" % derby_score, sub, {}, 1 if new_best else 0, "全壘打大賽　新紀錄！" if new_best else "全壘打大賽結束")


## 值得重播的 play：全壘打、三壘安打、飛撲接殺、雙殺、在本壘被觸殺、再見安打。
func _is_highlight(p: Dictionary) -> bool:
	var r: String = p["result"]
	if r in ["hr", "triple", "dp"]:
		return true
	if p.get("dive", false) and r in ["out", "sac_fly"]:
		return true
	for runner in p["runners"]:
		if runner["out"] and int(runner["to"]) == 4:
			return true
	return game != null and game.walkoff()


func _start_replay() -> void:
	replay_pending = false
	_enter(State.REPLAY)
	play_t = 0.25
	_events = {"hr": true}
	trail.clear()
	var r: String = play["result"]
	replay_end = float(play["end_time"])
	replay_near_home = false
	var samples: PackedVector3Array = play["path"]["samples"]
	if r == "hr":
		var hr_i: int = play["path"]["hr_index"]
		var land := samples[mini(hr_i, samples.size() - 1)]
		var out := Vector3(land.x, 0.0, land.z).normalized()
		var side := out.cross(Vector3.UP)
		replay_land = land
		replay_cam = land + out * 16.0 + side * 10.0 + Vector3(0, 9.0, 0)
		replay_end = float(hr_i) * PlaySim.DT + 1.2
	else:
		var focus: Vector3 = play["field_pos"]
		focus.y = 0.0
		var to_home := (Vector3.ZERO - focus).normalized()
		var side := to_home.cross(Vector3.UP)
		# 從野手的外野側往本壘拍：球迎面飛來、傳球往前離開，都在鏡頭前方，不會從頭上越過去。
		# 靠近全壘打牆時鏡頭不退進牆裡，改成升高。
		var back := clampf(FieldBuilder.outer_wall_radius(rad_to_deg(atan2(focus.x, -focus.z))) - focus.length() - 1.5, 2.0, 9.0)
		replay_cam = focus - to_home * back + side * 5.0 + Vector3(0, 2.2 + (9.0 - back) * 0.5, 0)
		replay_near_home = focus.length() < REPLAY_NEAR_HOME
		var last_throw := float(play["field_time"]) + 1.0
		for th in play["throws"]:
			last_throw = maxf(last_throw, float(th["t1"]) + 0.6)
		replay_end = minf(float(play["end_time"]), last_throw)
	cam_shot = Shot.REPLAY
	var start := squad.ball_pos(play, play_t)
	if replay_near_home:
		_snap_play(start)
	else:
		rig.snap(replay_cam, start, 38.0)
	hud.set_replay(true)


func _end_replay() -> void:
	hud.set_replay(false)
	play_t = float(play["end_time"])
	result_hold = 0.6
	_enter(State.RESULT)
	cam_follow = false   # 重播完直接回到投打對決的鏡頭，不再追球
	_snap_camera()


# ---------------------------------------------------------------- 盜壘

## 可以盜壘的跑者所在的壘（下一個壘是空的才行，有兩個就跑前面那個），沒有回傳 -1。
func _steal_candidate() -> int:
	if game == null or game.outs >= 3:
		return -1
	if game.bases[1] >= 0 and game.bases[2] < 0:
		return 2
	if game.bases[0] >= 0 and game.bases[1] < 0:
		return 1
	return -1


func _can_call_steal() -> bool:
	if role != Role.BAT or steal_from >= 0 or _steal_candidate() < 0 or mode != Mode.PLAY:
		return false
	return state == State.WAIT or (state == State.RESULT and not half_break) or (state == State.WINDUP and state_time < 0.15)


## 玩家擊球判定寬度的倍率：強力揮棒比較難碰到球，接觸型的打者比較容易。
func _power_forgive() -> float:
	if role != Role.BAT:
		return 1.0
	return extras.reach * (POWER_FORGIVE if power_swing else 1.0) * float(_my_hitter()["contact"]) * (1.0 + float(DIFFICULTIES[difficulty]["assist"]) * assist)


func _can_bunt() -> bool:
	return role == Role.BAT and mode == Mode.PLAY and kind != GameKind.DERBY and not swung and not made_contact \
		and (state == State.WAIT or state == State.RESULT or state == State.WINDUP or (state == State.PITCH and not crossed_plate))


## 擺出／收回觸擊。投手出手後才擺出來（偷點）內野來不及前壓。
func _toggle_bunt() -> void:
	if not _can_bunt():
		return
	bunting = not bunting
	if state != State.PITCH:
		squad.set_alignment(batter_side, bunting)
	hud.popup("觸擊" if bunting else "收回觸擊", Color("a5f3fc") if bunting else Color("e5e7eb"))
	_refresh_hud()


## 電腦打者要不要觸擊：無人出局、一壘有人、比分接近時犧牲觸擊（棒次後段更常），速度型球隊偶爾偷點。
func _ai_wants_bunt() -> bool:
	if force_bunt:
		return true
	if game == null or game.outs >= 2:
		return false
	var diff := absi(game.score[GameState.AWAY] - game.score[GameState.HOME])
	var late := game.inning >= maxi(2, game.innings - 3)
	var weak := _batter_slot() >= 6
	if game.outs == 0 and game.bases[0] >= 0 and game.bases[2] < 0 and diff <= 2 and late:
		return rng.randf() < (0.55 if weak else 0.15)
	return rng.randf() < 0.025 * float(teams_def[0]["mods"]["steal"])


## 觸擊時球棒的位置：橫在本壘板前方，高度跟著瞄準點，左右瞄準決定點的方向（度，正 = 一壘側）。
## 瞄準的高度是本壘板平面上的；球在下墜，換算到球棒所在的 BUNT_Z 會高一點。
func _bunt_target() -> Vector2:
	var slope := ball.vel.y / ball.vel.z if ball_active and ball.vel.z > 1.0 else -0.12
	var lift := slope * BUNT_Z
	if role == Role.PITCH:
		return Vector2(float(ai_plan.get("bunt_dir", 0.0)), float(ai_plan.get("bunt_y", 2.0)) + lift)
	return Vector2(clampf(aim.x / 0.25, -1.0, 1.0) * 28.0, aim.y + lift)


func _bunt_bat() -> Array[Vector3]:
	var tg := _bunt_target()
	var s := deg_to_rad(tg.x)
	var dir := (Vector3(cos(s), 0.0, sin(s)) * float(batter_side) + Vector3(0, 0.12, 0)).normalized()
	var center := Vector3(0.0, clampf(tg.y, 0.3, 2.0), BUNT_Z)
	return [center - dir * 0.45, dir]


## 球在這一步（prev → cur）有沒有碰到觸擊的球棒（用畫面上的球棒位置）。沒碰到回傳空字典。
func _bunt_contact(prev: Vector3, cur: Vector3) -> Dictionary:
	var a := vis_hands
	var b := vis_hands + vis_dir * BatModel.LENGTH
	var d1 := cur - prev
	var d2 := b - a
	var r := prev - a
	var aa := d1.dot(d1)
	var ee := d2.dot(d2)
	var ff := d2.dot(r)
	var c := d1.dot(r)
	var bb := d1.dot(d2)
	var den := aa * ee - bb * bb
	var sb := clampf((bb * ff - c * ee) / den, 0.0, 1.0) if den > 1e-9 else 0.0
	var tb := (bb * sb + ff) / ee
	if tb < 0.0 or tb > 1.0:
		tb = clampf(tb, 0.0, 1.0)
		sb = clampf((tb * bb - c) / aa, 0.0, 1.0)
	var pa := prev + d1 * sb
	var pb := a + d2 * tb
	var off := pa - pb
	var s_len := tb * BatModel.LENGTH
	var rr := BallPhysics.RADIUS + BatModel.radius_at(s_len)
	if off.length() > rr or s_len < 0.25:
		return {}
	return {"s": s_len, "rho": clampf(off.y / rr, -1.0, 1.0), "pos": pa}


## 球經過球棒時離棒子夠近（有出棒去點）：沒碰到就算揮空；離很遠代表收棒不點。
func _bunt_offered(p: Vector3) -> bool:
	var tb := clampf((p - vis_hands).dot(vis_dir), 0.0, BatModel.LENGTH)
	return (p - (vis_hands + vis_dir * tb)).length() < 0.16 and tb > 0.05 and tb < BatModel.LENGTH - 0.02


## 觸擊出去的球：rho > 0（棒子碰到球的下半部）往上彈，越偏離球心越強、越不好控制。
func _on_bunt(c: Dictionary) -> void:
	var rho: float = c["rho"]
	var speed_in := ball.vel.length()
	var dead := 0.2 if float(c["s"]) > 0.45 else 0.16
	var speed := speed_in * dead * (1.0 + 0.9 * absf(rho)) * randf_range(0.9, 1.1)
	var la := -6.0 + rho * 42.0 + randfn(0.0, 4.0)
	var sp := _bunt_target().x + randfn(0.0, 5.0 + 14.0 * absf(rho))
	if randf() < (0.08 + 0.6 * absf(rho)) * (BUNT_TRAIT_FOUL if role == Role.BAT and "bunt" in _my_traits() else 1.0):
		sp = signf(sp if sp != 0.0 else 1.0) * randf_range(48.0, 110.0)   # 沒點正：彈向界外
	if rho > 0.8:
		la = randf_range(50.0, 75.0)    # 擦到球底：小飛球
	var l := deg_to_rad(la)
	var s := deg_to_rad(sp)
	var dir := Vector3(sin(s) * cos(l), sin(l), -cos(s) * cos(l))
	ball.pos = c["pos"]
	bunt_play = true
	swung = true
	var res := {"vel": dir * speed, "spin": Vector3(dir.z, 0.0, -dir.x).normalized() * (-150.0 if la > 0.0 else 80.0),
		"quality": 0.15, "restitution": dead, "s": c["s"], "rho": rho, "theta": 0.0}
	_apply_contact(res)


func _toggle_power() -> void:
	if role != Role.BAT or mode != Mode.PLAY:
		return
	power_swing = not power_swing
	hud.popup("強力揮棒：開" if power_swing else "強力揮棒：關", Color("fb923c") if power_swing else Color("e5e7eb"))


## 玩家喊盜壘：下一球投出去時跑者起跑。
func _call_steal() -> void:
	if not _can_call_steal():
		return
	steal_from = _steal_candidate()
	steal_jump = PlaySim.steal_jump(rng)
	if "steal" in my_hitters[game.bases[steal_from - 1]]["traits"]:
		steal_jump -= STEAL_TRAIT_JUMP
	hud.popup("盜%s！" % ("二壘" if steal_from == 1 else "三壘"), Color("fbbf24"))
	_refresh_hud()


## 電腦打擊時偶爾會盜壘：兩出局前、一壘跑者比較常跑。
func _cpu_steal() -> void:
	var b := _steal_candidate()
	if b < 0 or game.outs >= 2 or (balls == 3 and strikes == 2):
		return
	var legs := pow(float(_hitter(GameState.AWAY, game.bases[b - 1])["speed"]), CPU_STEAL_SPEED_POWER)
	if "catcher" in _player_at("C")["traits"]:
		legs *= CATCHER_TRAIT_STEAL
	if rng.randf() < (0.11 if b == 1 else 0.035) * float(teams_def[0]["mods"]["steal"]) * legs * pow(0.5, pickoffs_pa):
		steal_from = b
		steal_jump = PlaySim.steal_jump(rng) + 0.1 * mini(pickoffs_pa, 2)
		hud.popup("跑者起跑了！", Color("fbbf24"))


func _can_pickoff() -> bool:
	return game != null and role == Role.PITCH and mode == Mode.PLAY and state == State.WAIT and not half_break \
		and (game.bases[0] >= 0 or game.bases[1] >= 0)


func _player_pickoff() -> void:
	if _can_pickoff():
		_pickoff(1 if game.bases[0] >= 0 else 2, 0.08)


## 你喊了盜壘時，電腦比較會牽制，跑者也比較容易被抓到重心在外。回傳 true 代表這次改成牽制、不投球。
func _cpu_pickoff() -> bool:
	if game == null or kind != GameKind.GAME or mode != Mode.PLAY or pickoffs_pa >= 3:
		return false
	var base := steal_from if steal_from > 0 else _steal_candidate()
	if base < 1 or base > 2:
		return false
	if rng.randf() >= (0.3 if steal_from > 0 else 0.05):
		return false
	_pickoff(base, 0.35 if steal_from > 0 else 0.08)
	return true


## 牽制 base 壘（1 或 2）的跑者，不算一球、打席繼續。牽制過後原本喊的盜壘取消。
func _pickoff(base: int, lean_chance: float) -> void:
	hud.hide_bullpen()
	steal_from = -1
	var p := PlaySim.pickoff_play(game.bases, base, batter_side, rng, lean_chance, squad.positions())
	game.apply_play(p["outs"], 0, p["bases_after"], false, p["error"])
	play = p
	squad.allow_catch_up()
	play_t = 0.0
	made_contact = false
	pickoffs_pa += 1
	result_hold = float(p["end_time"]) + 0.2
	var color := Color("e5e7eb")
	var sub := ""
	if p["result"] == "pickoff_out":
		sub = _outs_text()
	if p["result"] != "pickoff_safe":
		# 觀眾是主隊（你）的球迷
		var good: bool = (p["result"] == "pickoff_out") == (role == Role.PITCH)
		color = Color("fbbf24") if good else Color("fca5a5")
		if good:
			sfx.cheer(0.6, 1.0)
		else:
			sfx.groan()
	hud.show_banner(p["desc"], color, sub, false)
	_log("pickoff %s" % p["desc"])
	_check_half()
	_refresh_hud()
	_enter(State.RESULT)


## 球進到捕手手套時處理盜壘，回傳要加在結果下面的說明。t 是出手到接球經過的時間。
func _resolve_steal(t: float) -> String:
	var wild := crossing.y < 0.3 or absf(crossing.x) > 0.5
	var runner: int = game.bases[steal_from - 1]
	var p := PlaySim.steal_play(game.bases, steal_from, steal_jump - t, batter_side, ball.pos, wild, rng)
	game.apply_play(p["outs"], 0, p["bases_after"], false, false)
	play = p
	squad.allow_catch_up()
	play_t = 0.0
	steal_from = -1
	result_hold = maxf(result_hold, float(p["end_time"]) + 0.2)
	_log("steal %s" % p["desc"])
	if p["result"] == "sb":
		if role == Role.BAT:
			_career("sb")
			_note(runner, "sb")
		if session:
			session.tally("sb")
		if role == Role.BAT:
			sfx.cheer(0.4, 0.8)
		return "盜壘成功！"
	if role == Role.PITCH:
		sfx.cheer(0.5, 1.0)
	return "盜壘失敗　" + _outs_text()


func _chart_pitch(pos: Vector2, kind_name: String) -> void:
	# 投球時鏡頭在投手後面，左右跟捕手視角相反，畫成跟畫面一致
	if role == Role.PITCH:
		pos.x = -pos.x
	pa_pitches.append({"pos": pos, "kind": kind_name})
	hud.set_pitch_chart(pa_pitches, PLATE_HALF, Vector2(ZONE_BOTTOM, ZONE_TOP))


func _end_plate_appearance(at_bat: bool) -> void:
	batter_override = 0
	pa_new = true
	bunting = false
	ai_bunt = false
	_tally("pa")
	if at_bat:
		_tally("ab")
	if not bot.is_empty() and role == Role.BAT:
		_log("botstats pa %d ab %d hits %d hr %d k %d bb %d assist %.2f" % [stats["pa"], stats["ab"], stats["hits"], stats["hr"], stats["k"], stats["bb"], assist])
	balls = 0
	strikes = 0
	if game:
		game.next_batter()
	else:
		practice_slot = (practice_slot + 1) % 9


## 三出局（或再見）之後，等結果顯示完再換局。
func _check_half() -> void:
	if session:
		session.update(game)
	if game and role == Role.BAT:
		_career("runs", game.score[GameState.HOME] - _runs_seen)
		_runs_seen = game.score[GameState.HOME]
	if game and (game.half_over() or (session and session.finished)):
		half_break = true
		result_hold = maxf(result_hold, 2.8)


func _change_half() -> void:
	hud.hide_bullpen()
	half_break = false
	steal_from = -1
	bunting = false
	ai_bunt = false
	bunt_shown = false
	bunt_play = false
	pa_new = true
	balls = 0
	strikes = 0
	if session and session.finished:
		_session_over()
		return
	var walkoff := game.walkoff()
	if not game.end_half():
		_game_over(walkoff)
		return
	if session:
		session.start_half(game)
	_apply_sides()
	_enter(State.WAIT)
	_snap_camera()
	_refresh_hud()
	var half := "%d 局%s" % [game.inning, "上" if game.top else "下"]
	hud.show_banner(half, Color.WHITE, ("換你投球，守住比分！" if game.top else "換你打擊！") + "　%s %d : %d %s" % [teams_def[0]["short"], game.score[0], game.score[1], teams_def[1]["short"]], true)
	hud.show_line_score(_line_score_data(), 3.2)


static func _rival_mods(level: int) -> Dictionary:
	var out := {}
	for k: String in RIVAL_UP:
		out[k] = 1.0 + float(RIVAL_UP[k]) * level
	return out


## 已經解鎖到第幾級強敵。
func _rival_open() -> int:
	return clampi(int(records.get_value("game", "rival_open", 0)), 0, RIVAL_MAX)


func _game_over(walkoff: bool) -> void:
	if session:
		session.finish(game)
		_session_over()
		return
	_log("pitch counts %s used %s" % [pitch_count, pitchers_used])
	_log("game over %d:%d walkoff %s" % [game.score[0], game.score[1], walkoff])
	mode = Mode.MENU
	Engine.time_scale = 1.0
	var res := game.result()
	var title := "你贏了！" if res > 0 else ("你輸了" if res < 0 else "和局")
	var sub := "%s %d : %d %s" % [teams_def[0]["name"], game.score[0], game.score[1], teams_def[1]["name"]]
	if walkoff:
		title = "再見勝利！"
	if res > 0:
		sfx.cheer(1.0, 3.0)
		fireworks.launch(14, 6.0)
		_celebrate()
	elif res < 0:
		sfx.groan()
	var key := "wins" if res > 0 else ("losses" if res < 0 else "ties")
	records.set_value("game", key, int(records.get_value("game", key, 0)) + 1)
	var vs := "vs_%d" % opponent
	records.set_value(vs, key, int(records.get_value(vs, key, 0)) + 1)
	var kicker := "比賽結束"
	var first_win := res > 0 and not bool(records.get_value(vs, "beaten", false))
	if first_win:
		records.set_value(vs, "beaten", true)
		var beaten := _beaten().count(true)
		if beaten == OPPONENTS.size():
			title = "冠軍！"
			kicker = "四隊全部擊敗"
			fireworks.launch(24, 9.0)
		else:
			kicker = "首次擊敗%s　冠軍之路 %d / %d" % [teams_def[0]["name"], beaten, OPPONENTS.size()]
	if res > 0 and rival == _rival_open() and rival < RIVAL_MAX:
		records.set_value("game", "rival_open", rival + 1)
		menu.set_rival_max(rival + 1)
		if not first_win:
			kicker = "解鎖強敵 Lv %d：更難，獎勵也更多" % (rival + 1)
	records.save(RECORDS_PATH)
	var coins := roundi((WIN_COINS if res > 0 else LOSS_COINS) * (2 if game.innings >= 6 else 1) * (1.0 + RIVAL_COINS * rival) * roster.staff.mult("win_coins" if res > 0 else "loss_coins")) + (roster.clubhouse.win_coins() if res > 0 else 0)
	career.earn(coins)
	_career("win", int(res > 0))
	progress.save()
	hud.visible = false
	menu.show_game_over(title, sub + "\n" + _box_text() + "\n球探幣 +%d" % coins, _line_score_data(), res, kicker)
	if victory.active and not autoplay:
		# 先讓大家衝進場慶祝，再把成績單蓋上來
		menu.visible = false
		get_tree().create_timer(Victory.SHOW_TIME, true, false, true).timeout.connect(_show_result)
	if not autoplay:
		_offers = roster.offers("first" if first_win else ("win" if res > 0 else "other"), rng)
		var star: String = teams_def[0].get("guest", "")
		var recruit := res > 0 and star != "" and not roster.owned.has(star)
		if recruit:                  # 贏了就能挖角：明星一定在可以挑的卡裡
			_offers.erase(star)
			_offers.push_front(star)
			_offers.resize(mini(_offers.size(), roster.offers_win()))
		_offers_title = "挖角成功！%s願意加入，挑一張" % CardRules.card(star)["name"] if recruit else "首次擊敗%s！挑一張強力球員卡" % teams_def[0]["name"] if first_win else ("贏球獎勵：挑一張球員卡" if res > 0 else "球探報告：挑一張球員卡")
	_grow(res > 0, true, 1.0 + RIVAL_GROWTH * rival)
	if not autoplay:                 # 禮物看的是成長之後的狀態，所以排在後面
		if _offers.is_empty():
			_gifts = GiftScreen.Gifts.offers(roster, "first" if first_win else ("win" if res > 0 else "other"), rng)
			_offers_title = "首次擊敗%s！挑一份大禮" % teams_def[0]["name"] if first_win else ("贏球禮物：挑一份" if res > 0 else "安慰獎：挑一份")
		menu.set_reward_pending(true, _offers.is_empty())


## 贏球：場上只留慶祝的球員，投打對決的東西全部收起來。
func _celebrate() -> void:
	victory.start(squad, GameState.HOME, squad.fielding == GameState.HOME)
	stadium.scoreboard.flash("WHALES WIN", Color("fbbf24"), 14.0)
	trail.clear()
	for n: Node3D in [bat_node, ball_mesh, ball_shadow, cross_marker, zone_frame]:
		n.visible = false
	cam.cull_mask = 0xFFFFF


func _show_result() -> void:
	if victory.active and not menu.visible:
		menu.visible = true
		(menu.find_child("Again", true, false) as Button).grab_focus()
		_show_growth()


## 收掉慶祝，場上恢復成投打對決的樣子。
func _end_celebration() -> void:
	if victory.active:
		victory.stop()
		bat_node.visible = true
		_apply_sides()


## 還有賽後的卡沒挑就先去挑，回傳 true 代表已經打開挑卡畫面（挑完會回到比賽結束畫面）。
func _claim_offers() -> bool:
	if not _gifts.is_empty():
		var gifts := _gifts
		_gifts = []
		menu.set_reward_pending(false)
		gift_screen.show_gifts(gifts, _offers_title)
		return true
	if _offers.is_empty():
		return false
	var ids := _offers
	_offers = []
	menu.set_reward_pending(false)
	team_screen.show_reward(ids, _offers_title)
	return true


func _tally(key: String) -> void:
	stats[key] += 1
	if role == Role.BAT and key == "k":
		assist = minf(1.0, assist + ASSIST_PER_STRIKEOUT)
	elif role == Role.BAT and key == "hits":
		assist = maxf(0.0, assist - ASSIST_PER_HIT)
	if session:
		session.tally(key)
	if game:
		if role == Role.BAT and key in ["hits", "hr"] or role == Role.PITCH and key == "k":
			_career(key)
		var who := game.batting_team() * 9 + game.current_batter()
		var line: Dictionary = today.get(who, {})
		line[key] = int(line.get(key, 0)) + 1
		today[who] = line
		if role == Role.BAT and key in ["hr", "k"]:
			_quote.call_deferred(my_hitters[game.current_batter()]["card"], key)     # 等結果的大字先出來
		elif role == Role.PITCH and key == "k":
			_quote.call_deferred(_my_pitcher()["card"], "whiff")
		if role == Role.PITCH:
			var arm: Dictionary = pitch_lines.get(my_arm, {})
			arm[key] = int(arm.get(key, 0)) + 1
			pitch_lines[my_arm] = arm
		_check_wish.call_deferred()
		var side: Dictionary = box["pitch" if role == Role.PITCH else "bat"]
		side[key] = int(side.get(key, 0)) + 1


var _wish := {}                  # 這場的賽前約定（Wishes.pick），沒有就是空的


## 比賽開始時決定誰來許願。只有完整的比賽，而且休息室開放之後才有。
func _make_wish() -> void:
	_wish = {}
	if game == null or autoplay or session is Challenge or not roster.unlocked("clubhouse"):
		return
	var own := func(who: Dictionary) -> bool: return not who.get("guest", false)
	var starter: String = my_pitchers[0]["card"]["id"] if own.call(my_pitchers[0]) else ""
	_wish = Wishes.pick(my_hitters.filter(own).map(func(h: Dictionary) -> String: return h["card"]["id"]), starter, rng)


## 許願的人的本場紀錄。
func _wish_line() -> Dictionary:
	if _wish["key"] == "pit":
		return pitch_lines.get(0, {})
	for s in 9:
		if my_hitters[s]["card"]["id"] == _wish["id"]:
			return today.get(GameState.HOME * 9 + s, {})
	return {}


## 剛好做到約定：當場說一句話。
func _check_wish() -> void:
	if _wish.is_empty() or _wish["done"] or not Wishes.reached(_wish, _wish_line()):
		return
	_wish["done"] = true
	var card := CardRules.card(_wish["id"])
	hud.popup("約定達成！", Color("fbbf24"))
	hud.show_quote(roster, card, Wishes.thanks(_wish))


## 在自己第 slot 棒的本場紀錄多記一筆（賽後成長用）。
func _note(slot: int, key: String) -> void:
	var who := GameState.HOME * 9 + slot
	var line: Dictionary = today.get(who, {})
	line[key] = int(line.get(key, 0)) + 1
	today[who] = line
	_check_wish.call_deferred()


var _growth_report := {}         # 還沒給玩家看的成長報告


## 賽後成長：上場的人依表現拿修煉點，調子和羈絆也會變。full：完整的一場（挑戰關卡只給修煉點）。
func _grow(won: bool, full: bool, bonus := 1.0) -> void:
	var bat := {}
	var pit := {}
	for s in 9:
		var id: String = my_hitters[s]["card"]["id"]
		if not my_hitters[s].get("guest", false) and (full or today.has(GameState.HOME * 9 + s)):
			bat[id] = today.get(GameState.HOME * 9 + s, {})
	for i: int in pitch_lines:
		if not my_pitchers[i].get("guest", false):
			pit[my_pitchers[i]["card"]["id"]] = pitch_lines[i]
	var bench := roster.owned.keys().filter(func(id: String) -> bool: return not bat.has(id) and not pit.has(id))
	var report := roster.growth.after_match(bat, pit, bench, roster.slots, won, rng, full, bonus * Roster.Album.practice_mult(roster))
	_log("growth %s" % [report])
	if autoplay:
		return
	if not _wish.is_empty():
		_check_wish()          # 最後一球才做到的，延後的檢查可能還沒跑
		report["wish"] = Wishes.settle(roster, _wish)
		_wish = {}
	if full:
		_opened = roster.finish_match(won, rng)
		_story_due = true
	var said := roster.staff.comment(won, rng)
	if not said.is_empty():
		report["coach"] = said
	roster.save()
	_growth_report = report
	if not victory.active:        # 贏球要先慶祝，等成績單出來再一起看
		_show_growth()


func _show_growth() -> void:
	if not _growth_report.is_empty():
		var report := _growth_report
		_growth_report = {}
		growth_screen.show_report(report)
		if not growth_screen.visible:      # 沒有報告可看，直接說故事
			_show_story()


var _story_due := false          # 剛打完比賽，看完成長報告就說故事
var _opened := {}                # 這場剛開放的系統，說故事之前先介紹


func _show_story() -> void:
	if not _story_due:
		return
	if not _opened.is_empty():
		var step := _opened
		_opened = {}
		guide_screen.show_step(step)       # 關掉之後會再回到這裡
	else:
		_story_due = false
		clubhouse_screen.open_story()


func _today_text(team: int, slot: int) -> String:
	var line: Dictionary = today.get(team * 9 + slot, {})
	var wish := ""
	if team == GameState.HOME and not _wish.is_empty() and _wish["key"] == "bat" and _wish["id"] == my_hitters[slot]["card"]["id"]:
		wish = "　♥ 約定%s" % ("達成" if _wish["done"] else "：" + str(_wish["goal"]["name"]))
	if int(line.get("pa", 0)) == 0:
		return "本場首打席" + wish
	var parts: Array[String] = ["本場 %d 打數 %d 安打" % [int(line.get("ab", 0)), int(line.get("hits", 0))]]
	if int(line.get("hr", 0)) > 0:
		parts.append("%d 轟" % int(line["hr"]))
	if int(line.get("bb", 0)) > 0:
		parts.append("%d 保送" % int(line["bb"]))
	if int(line.get("hbp", 0)) > 0:
		parts.append("%d 觸身球" % int(line["hbp"]))
	if int(line.get("k", 0)) > 0:
		parts.append("%d 三振" % int(line["k"]))
	return "、".join(parts) + wish


## 比賽結束畫面上的個人成績。
## 比分和失分在上面、逐局表裡都有了，這裡只寫打了幾支、三振幾個。
func _box_text() -> String:
	var b: Dictionary = box["bat"]
	var p: Dictionary = box["pitch"]
	var bat := "打擊　%d 打數 %d 安打" % [int(b.get("ab", 0)), int(b.get("hits", 0))]
	for kv: Array in [["hr", "全壘打"], ["bb", "保送"], ["hbp", "觸身球"]]:
		if int(b.get(kv[0], 0)) > 0:
			bat += "・%d %s" % [int(b[kv[0]]), kv[1]]
	return bat + "\n投球　%d 三振・被 %d 安打" % [int(p.get("k", 0)), int(p.get("hits", 0))]


func _beaten() -> Array:
	var out := []
	for i in OPPONENTS.size():
		out.append(bool(records.get_value("vs_%d" % i, "beaten", false)))
	return out


func _records_text() -> String:
	var w := int(records.get_value("game", "wins", 0))
	var l := int(records.get_value("game", "losses", 0))
	var t := int(records.get_value("game", "ties", 0))
	var parts: Array[String] = []
	var beaten := _beaten().count(true)
	if beaten == OPPONENTS.size():
		parts.append("★ 冠軍")
	elif beaten > 0:
		parts.append("冠軍之路 %d / %d" % [beaten, OPPONENTS.size()])
	if w + l + t > 0:
		parts.append("比賽戰績 %d 勝 %d 敗%s" % [w, l, (" %d 和" % t) if t > 0 else ""])
	var vs := "vs_%d" % opponent
	var vw := int(records.get_value(vs, "wins", 0))
	var vl := int(records.get_value(vs, "losses", 0))
	if vw + vl > 0:
		parts.append("對%s %d 勝 %d 敗" % [OPPONENTS[opponent]["name"], vw, vl])
	var best := int(records.get_value("derby", "best", 0))
	var score := int(records.get_value("derby", "score", 0))
	if score > 0:
		parts.append("全壘打大賽最佳 %d 分（最遠 %d ft）" % [score, roundi(float(records.get_value("derby", "longest", 0.0)))])
	elif best > 0:
		parts.append("全壘打大賽最佳 %d 支（最遠 %d ft）" % [best, roundi(float(records.get_value("derby", "longest", 0.0)))])
	return "　".join(parts)


func _line_score_data() -> Dictionary:
	return {
		"names": [teams_def[0]["name"], teams_def[1]["name"]],
		"colors": [teams_def[0]["color"], teams_def[1]["color"]],
		"line": game.line,
		"score": game.score,
		"hits": game.hits,
		"errors": game.errors,
		"innings": maxi(game.innings, game.inning),
		"final": game.game_over,
	}


func _update_hit_panel() -> void:
	if hit.is_empty():
		return
	var ev: float = hit["ev"]
	var la: float = hit["la"]
	var spray: float = hit["spray"]
	var field := "中外野"
	if spray < -15.0:
		field = "左外野"
	elif spray > 15.0:
		field = "右外野"
	var timing_ms: float = hit["timing_ms"]
	var timing := "準時"
	if timing_ms > 18.0:
		timing = "偏晚 %d ms" % roundi(timing_ms)
	elif timing_ms < -18.0:
		timing = "偏早 %d ms" % roundi(-timing_ms)
	var s: float = hit["s"]
	var spot := "甜蜜點"
	if s < 0.55:
		spot = "棒身內側（被塞到）"
	elif s > 0.74:
		spot = "棒頭"
	var rho: float = hit["rho"]
	var vert := "球心略下（理想）"
	if rho < 0.0:
		vert = "球的上半部"
	elif rho > 0.5:
		vert = "球的下緣"
	hud.show_hit_info({"speed": "%.1f mph" % (ev * MPH), "angle": "%d°" % roundi(la), "field": field, "distance": "%d ft" % roundi(float(hit["carry"]) * FT),
		"timing": timing, "spot": spot, "where": vert}, kind == GameKind.DERBY)


# ---------------------------------------------------------------- 狀態

func _enter(s: int) -> void:
	if (s == State.RESULT or s == State.IN_PLAY) and _pitch_info != "":
		hud.set_pitch_info(_pitch_info, pitch_def["color"])
		_pitch_info = ""
	if extras.slowing and s != State.PITCH:
		_set_time_scale(1.0)
	if s != State.PITCH:
		extras.end_pitch()
		ball.flutter = Vector3.ZERO      # 打出去或彈開的球不再飄
	if s == State.RESULT and tutorial and state != State.WAIT:
		tutorial.pitch_done(swung, made_contact)
	state = s
	state_time = 0.0
	match s:
		State.WAIT:
			_end_slowmo()
			if pa_new:
				pa_new = false
				extras.guess = BattingExtras.Guess.NONE
				extras.armed = false
				wary.clear()
				ai_fooled_by = BattingExtras.Guess.NONE
				ai_sit = -1
				_save_batting_prefs()
				pickoffs_pa = 0
				pa_pitches = []
				last_cross = Vector2.INF
				last_pitch_mph = 0.0
				batter_zones = PitchPlan.zones("%s/%d" % [teams_def[0].get("name", "") if game else "practice", _batter_slot()]) if role == Role.PITCH else PackedInt32Array()
				hud.set_pitch_chart(pa_pitches, PLATE_HALF, Vector2(ZONE_BOTTOM, ZONE_TOP))
				_refresh_hud()
			if tutorial:
				tutorial.prepare(extras)
				balls = 0
				strikes = 0
				_refresh_hud()
			play = {}
			replay_pending = false
			hud.set_replay(false)
			play_speed = 1.0
			moment_slow = false
			ball_active = false
			made_contact = false
			body_hit = {}
			struck_out = false
			swung = false
			passed_hands = false
			crossed_plate = false
			miss_note = ""
			hit = {}
			bat.reset()
			cam_follow = false
			trail.clear()
			hud.hide_hit_info()
			hud.set_pitch_info("", Color.WHITE)
			pitcher_anim_t = -1.0
			_reset_pitcher()
			_setup_plate_appearance()
			_announce_traits.call_deferred()     # 等換局的大字先出來，才知道要不要讓
			meter_value = 0.0
			meter_locked = -1.0
			ai_plan = {}
			special_type = ""
			bunt_play = false
			bunt_shown = false
			if role == Role.PITCH:
				if game and pa_pitches.is_empty() and balls + strikes == 0:
					ai_bunt = _ai_wants_bunt()
				bunting = ai_bunt and strikes < 2
			squad.set_alignment(batter_side, bunting)
			guess_settle = GUESS_REVIEW if role == Role.BAT and extras.guess != BattingExtras.Guess.NONE else 0.0
			if role == Role.PITCH:
				hud.set_pitch_info(_pitch_prompt(), Color.WHITE)
				_ai_sit_down()
				_refresh_hud()
		State.WINDUP:
			path_live = false
			hud.pitch_seen()
			if role == Role.PITCH:
				hud.hide_bullpen()
				pitch_key = _pitch_keys()[sel_pitch]
				pitch_def = _my_pitch(pitch_key)
				hud.set_pitch_info("時機條跑到綠色區時再點一下出手！", Color.WHITE)
			else:
				_choose_pitch()
			pitcher_anim_t = 0.0
		State.IN_PLAY:
			cam_follow = true


func _reset_stats() -> void:
	assist = 0.0
	stats = {"pa": 0, "ab": 0, "hits": 0, "hr": 0, "k": 0, "bb": 0, "hbp": 0, "ev_sum": 0.0, "ev_n": 0, "pitches": 0, "strike_pitches": 0}
	last_pitch_mph = 0.0
	balls = 0
	strikes = 0


func _refresh_hud() -> void:
	if hud == null:
		return
	stadium.scoreboard.show_state(balls, strikes, mini(game.outs, 2) if game else 0, _line_score_data() if game else {})
	hud.set_count(balls, strikes)
	hud.set_stats(stats, role == Role.PITCH)
	if kind == GameKind.DERBY:
		hud.set_derby(derby_score, derby_hr, derby_outs, DERBY_OUTS, derby_longest, int(records.get_value("derby", "score", 0)))
	hud.set_role(role == Role.PITCH)
	hud.set_game_mode(game != null)
	hud.set_goal(session.goal_text() if session else "")
	if game:
		var bt := game.batting_team()
		var slot := game.current_batter()
		var occupied: Array[bool] = [game.bases[0] >= 0, game.bases[1] >= 0, game.bases[2] >= 0]
		# 第一次上場還沒有成績可看，少一行
		var today_line := _today_text(bt, slot) + "\n"
		if today_line == "本場首打席\n":
			today_line = ""
		hud.set_scoreboard({
			"short": [teams_def[0]["short"], teams_def[1]["short"]],
			"colors": [teams_def[0]["color"], teams_def[1]["color"]],
			"score": game.score, "inning": game.inning, "top": game.top, "batting": bt,
			"bases": occupied, "balls": balls, "strikes": strikes, "outs": mini(game.outs, 2),
			"max_balls": _balls_needed() - 1, "max_strikes": _strikes_needed() - 1,
		}, "第 %d 棒　#%s %s　%s\n%s\n%s%s　用球數 %d%s" % [slot + 1, squad.number_of(bt, slot), teams_def[bt]["names"][slot], "右打" if batter_side > 0 else "左打",
			_ratings_text(bt, slot), today_line, _pitcher_text(1 - bt), pitch_count[1 - bt], "　累了" if _fatigue(1 - bt) > 0.3 else ""])
		hud.set_stamina(_stamina_left(1 - bt))
	if menu:
		menu.set_records(_records_text())
		menu.set_beaten(_beaten())
		menu.set_rival_max(_rival_open())
		menu.sync({"mode": kind, "innings": innings, "opponent": opponent, "rival": rival, "park": park, "difficulty": difficulty, "batter_side": pref_batter_side, "pitcher_hand": pref_pitcher_hand, "aids": _aids(), "bat_style": bat_style, "background_sound": background_sound, "window": window_size, "tempo": tempo, "view": bat_view, "path": show_path})
	if role == Role.PITCH:
		var who := "投球模式" if game == null else "比賽　%d 局%s　你在守備" % [game.inning, "上" if game.top else "下"]
		hud.set_settings("%s　難度：%s\n你是%s　對 %s打者" % [who, DIFFICULTIES[difficulty]["name"], "右投" if pitcher_hand > 0 else "左投", "右打" if batter_side > 0 else "左打"])
		var items: Array = []
		for k: String in _pitch_keys():
			var item := _my_pitch(k)
			var seen_mph := 0.0 if pa_new else last_pitch_mph    # 下一位打者沒看過上一球
			item["note"] = PitchPlan.pitch_note(player_recent, k, AI_MEMORY, float(item["mph"]), seen_mph)
			item["gap"] = float(item["mph"]) - seen_mph
			item["sit"] = -1 if ai_sit_odds.is_empty() or ai_sit_odds[0] >= 1.0 else roundi(ai_sit_odds[BattingExtras.GROUPS[k]] * 100.0)
			items.append(item)
		hud.set_pitch_menu(items, sel_pitch)
	else:
		hud.set_settings("難度：%s　%s　對 %s\n站位：%s\n打擊方式：%s" % [DIFFICULTIES[difficulty]["name"] + ("　球速等級 %d / %d" % [coach.level, BattingCoach.LEVELS] if _coaching() else ""), "右打" if batter_side > 0 else "左打", "右投" if pitcher_hand > 0 else "左投", _stance_text(), BattingAssist.STYLE_NAMES[bat_style] + ("　手感 %d / %d" % [extras.heat, BattingExtras.HEAT_MAX] if extras.heat > 0 else "")])


# ---------------------------------------------------------------- 輸入

func _fast_forward() -> void:
	if play_speed != 1.0 or play_t <= 0.8 or play["result"] == "hr" or not _pending_moment().is_empty() or not _send_option().is_empty():
		return
	play_speed = 3.0
	hud.popup("▶▶ 快轉", Color("e5e7eb"))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if mode == Mode.PLAY:
			_pause()
		elif mode == Mode.PAUSED:
			_resume()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		_set_background_sound(not background_sound)
		if mode == Mode.PLAY:
			hud.popup("背景音效：%s" % ("開" if background_sound else "關"), Color("e5e7eb"))
		_refresh_hud()
		return
	if mode != Mode.PLAY:
		return
	var tap: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE)
	if state == State.REPLAY:
		if tap:
			_end_replay()
		return
	if state == State.IN_PLAY and made_contact:
		if tap and _moment_press():
			return
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_G and not _send_option().is_empty():
			_send_runner()
			return
	if state == State.IN_PLAY and made_contact and tap:
		var now := Time.get_ticks_msec()
		var double := now - _last_play_tap_ms <= FAST_FORWARD_DOUBLE_TAP_MS
		_last_play_tap_ms = now
		if double:
			_fast_forward()
			return
	if state == State.IN_PLAY and made_contact and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		_fast_forward()
		return
	if role == Role.PITCH:
		_pitch_input(event)
		return
	if event is InputEventMouseMotion:
		mouse_pos = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# 觸控：按住拖曳是瞄準，手指放開才揮棒（點一下就是在放開的瞬間揮）。滑鼠本來就能先移動瞄準，按下去就揮。
		mouse_pos = event.position
		_update_aim()
		# 抓時機模式不用拖曳，手指一碰到就揮。
		var on_press := not touch_ui or bat_style == BattingAssist.Style.TIMING
		if event.pressed == on_press and not bunting:
			_try_swing()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_G and _can_call_steal():
		_call_steal()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Q:
		_toggle_power()
	elif (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E) \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		_toggle_bunt()
	elif event is InputEventKey and event.pressed and not event.echo:
		var between := state == State.WAIT or state == State.RESULT
		match event.keycode:
			KEY_SPACE:
				_try_swing()
			KEY_1, KEY_2, KEY_3:
				_set_difficulty(event.keycode - KEY_1)
			KEY_B:
				if between:
					if game:
						batter_override = -batter_side
					else:
						pref_batter_side = -batter_side
					_setup_plate_appearance()
			KEY_P:
				if between and game == null:
					pref_pitcher_hand = -pitcher_hand
					_setup_plate_appearance()
			KEY_H:
				if HINT_ALLOWED[difficulty]:
					_set_aids((_aids() + 1) % 4)
					hud.popup(["提示：關", "時機圈", "進壘點", "時機圈＋進壘點"][_aids()], Color("fde68a"))
				else:
					hud.popup("職業難度沒有時機圈和進壘點提示", Color("9ca3af"))
			KEY_F:
				_toggle_focus()
			KEY_V:
				_next_guess()
			KEY_T:
				_set_bat_style((bat_style + 1) % 3)
				hud.popup("打擊方式：" + BattingAssist.STYLE_NAMES[bat_style], Color("a5f3fc"))
			KEY_Z:
				show_zone = not show_zone
			KEY_R:
				if game == null:
					_reset_stats()
			KEY_X:
				if between:
					stance = Vector2.ZERO
					_hold_pitcher()
			KEY_Y:
				view_nudge = Vector3.ZERO
				_hold_pitcher()
				hud.popup("打擊視角已還原", Color("e5e7eb"))
		if event.keycode in [KEY_1, KEY_2, KEY_3, KEY_H, KEY_T]:
			_save_batting_prefs()
		_refresh_hud()


# ---------------------------------------------------------------- 站位

## 目前生效的打者站位。投球模式的 AI 打者固定站在預設位置。
func _stance() -> Vector2:
	return stance if role == Role.BAT else Vector2.ZERO


## 瞄準框所在的平面（z）：跟著擊球點前後移動，站在預設位置時是本壘板平面。
func _aim_plane_z() -> float:
	return _stance().y


func _hold_pitcher() -> void:
	if state == State.WAIT:
		guess_settle = maxf(guess_settle, ADJUST_SETTLE)


## 打擊時按住 I K（高低）、J L（左右）、U O（近遠）微調視角。
func _nudge_view(dt: float) -> void:
	if role != Role.BAT or cam_follow or mode != Mode.PLAY:
		return
	var move := Vector3.ZERO
	for k: Array in [[KEY_I, Vector3.UP], [KEY_K, Vector3.DOWN], [KEY_J, Vector3.LEFT], [KEY_L, Vector3.RIGHT], [KEY_U, Vector3.FORWARD], [KEY_O, Vector3.BACK]]:
		if Input.is_physical_key_pressed(k[0]):
			move += k[1]
	# 畫面右 = 世界 +x；左打時 _plate_view 會把鏡頭左右鏡射，這裡先反過來
	move.x *= float(batter_side)
	if move != Vector3.ZERO:
		_hold_pitcher()
	view_nudge = BatView.clamp_nudge(view_nudge + move * BatView.NUDGE_SPEED * dt)


## 兩球之間按住 WASD / 方向鍵在打擊區內移動。投手開始投球動作後就不能再動。
func _move_batter(dt: float) -> void:
	if role != Role.BAT or not (state == State.WAIT or state == State.RESULT) or cam_follow:
		return
	var screen := Vector2.ZERO   # x = 畫面右，y = 往投手方向
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		screen.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		screen.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		screen.y += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		screen.y -= 1.0
	if screen == Vector2.ZERO:
		return
	# 鏡頭在打者後方看向投手，畫面右 = 世界 +x。右打者往 +x 是靠近本壘板（站位 x 變小）。
	var step := screen.normalized() * STANCE_SPEED * dt
	var next := stance + Vector2(-float(batter_side) * step.x, -step.y)
	next = next.clamp(STANCE_MIN, STANCE_MAX)
	if next != stance:
		stance = next
		_hold_pitcher()
		_refresh_hud()


func _stance_text() -> String:
	var parts: Array[String] = []
	var cx := roundi(stance.x * 100.0)
	var cy := roundi(stance.y * 100.0)
	if cx != 0:
		parts.append("%s本壘板 %d cm" % ["靠近" if cx < 0 else "遠離", absi(cx)])
	if cy != 0:
		parts.append("往%s %d cm" % ["前" if cy < 0 else "後", absi(cy)])
	return "預設" if parts.is_empty() else "、".join(parts)


func _update_aim() -> void:
	if role == Role.PITCH:
		return
	if bat.active or bat.finished or cam_follow:
		return    # 揮棒後瞄準點鎖定
	if mouse_pos.x >= 0.0:
		_point_aim()
	_guide_aim()


## 準星加上打擊輔助。觸擊時左右決定方向，所以只幫忙對高度。
func _guide_aim() -> void:
	aim = raw_aim
	var timing := bat_style == BattingAssist.Style.TIMING
	if timing and not bunting:
		aim = Vector3(0.0, (ZONE_BOTTOM + ZONE_TOP) * 0.5, _aim_plane_z())
	if state != State.PITCH or not ball_active:
		return
	var progress := state_time / maxf(flight_time - _press_lead(), 0.05)
	aim = BattingAssist.guide(bat_style, aim, predicted_cross, progress, difficulty, _outside_zone())
	if bunting:
		aim.x = raw_aim.x


func _point_aim() -> void:
	var at := mouse_pos
	if touch_ui:
		at.y -= get_viewport().get_visible_rect().size.y * TOUCH_AIM_LIFT
	var o := cam.project_ray_origin(at)
	var d := cam.project_ray_normal(at)
	if absf(d.z) < 0.0001:
		return
	var pz := _aim_plane_z()
	var t := (pz - o.z) / d.z
	var p := o + d * t
	raw_aim = Vector3(clampf(p.x, -0.65, 0.65), clampf(p.y, 0.25, 1.45), pz)


func _autoplay() -> void:
	if bot_extras and state == State.WINDUP:
		if not extras.armed:
			extras.toggle_focus()
		if extras.guess == BattingExtras.Guess.NONE:
			extras.guess = BattingExtras.GROUPS[PitchLibrary.random_key()]
	if force_bunt and not bunting and strikes < 2 and (state == State.WAIT or state == State.WINDUP):
		_toggle_bunt()
	if state != State.PITCH or swung or not ball_active:
		return
	if bunting:
		if absf(predicted_cross.x) < 0.4 and predicted_cross.y > 0.4 and predicted_cross.y < 1.15:
			aim = Vector3(randf_range(-0.3, 0.3), predicted_cross.y + randfn(0.0, 0.03), _aim_plane_z())
		else:
			aim = Vector3(0.0, 1.9, _aim_plane_z())
		return
	if ball.vel.z <= 0.0:
		return
	var time_to := (BatModel.contact_z_for(_stance()) - ball.pos.z) / ball.vel.z
	var sc := float(DIFFICULTIES[difficulty]["swing"])
	var need := BatModel.BLEND_TIME + (BatModel.TIME_TO_CONTACT - BatModel.BLEND_TIME) / sc
	if bot.is_empty():
		if time_to <= need + randf_range(-0.03, 0.03):
			aim = Vector3(predicted_cross.x + randfn(0.0, 0.05), predicted_cross.y + randfn(0.0, 0.03), _aim_plane_z())
			if absf(predicted_cross.x) < 0.45 and predicted_cross.y > 0.35 and predicted_cross.y < 1.25:
				_try_swing()
		return
	if _bot_pitch != stats["pitches"]:
		_bot_pitch = stats["pitches"]
		_bot_take = false
		_bot_late = randfn(bot[4] if bot.size() > 4 else 0.0, bot[0]) / 1000.0 * Engine.time_scale
		_bot_seen = Vector2(predicted_cross.x + randfn(0.0, bot[2] / 100.0), predicted_cross.y + randfn(0.0, bot[2] / 100.0))
	if not _bot_take and time_to <= need - _bot_late:
		var d: Dictionary = DIFFICULTIES[difficulty]
		var ideal_under := (0.2 - float(d["lift"])) / float(d["square"]) * (BallPhysics.RADIUS + BatModel.BARREL_RADIUS) * float(d["forgive"])
		raw_aim = Vector3(predicted_cross.x + randfn(0.0, bot[1] / 100.0), predicted_cross.y - ideal_under * bot[3] + randfn(0.0, bot[1] / 100.0), _aim_plane_z())
		_guide_aim()
		var reach := 0.06 if strikes == 2 else 0.0    # 兩好球之後護好球帶
		if absf(_bot_seen.x) < PLATE_HALF + 0.04 + reach and _bot_seen.y > ZONE_BOTTOM - 0.04 - reach and _bot_seen.y < ZONE_TOP + 0.04 + reach:
			_try_swing()
		else:
			_bot_take = true


func _log(msg: String) -> void:
	if autoplay:
		print("[%6.1f] %s" % [_shot_clock, msg])


# ---------------------------------------------------------------- 投球模式

func _pitch_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_pos = event.position
		_update_pitch_aim()
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				mouse_pos = event.position
				_update_pitch_aim()
				_pitch_button()
			MOUSE_BUTTON_WHEEL_UP:
				_select_pitch(sel_pitch - 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_select_pitch(sel_pitch + 1)
	elif event is InputEventKey and event.pressed and not event.echo:
		var between := state == State.WAIT or state == State.RESULT
		match event.keycode:
			KEY_C:
				_player_change_pitcher()
			KEY_F:
				_player_pickoff()
			KEY_V:
				_toggle_special()
			KEY_SPACE:
				_pitch_button()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				if event.keycode - KEY_1 < _pitch_keys().size():
					_select_pitch(event.keycode - KEY_1)
			KEY_Q:
				_select_pitch(sel_pitch - 1)
			KEY_E:
				_select_pitch(sel_pitch + 1)
			KEY_B:
				if between and game == null:
					pref_batter_side = -batter_side
					_setup_plate_appearance()
			KEY_P:
				if between and game == null:    # 比賽中投手的左右手看球員卡
					pref_pitcher_hand = -pitcher_hand
					_setup_plate_appearance()
			KEY_Z:
				show_zone = not show_zone
			KEY_R:
				_reset_stats()
		_refresh_hud()


func _select_pitch(i: int) -> void:
	if state == State.WINDUP or state == State.PITCH:
		return    # 已經開始投了，不能換球種
	sel_pitch = wrapi(i, 0, _pitch_keys().size())
	_refresh_hud()


## 一個按鍵兩段操作：第一下開始投球動作，第二下在時機條上決定出手點。
func _pitch_button() -> void:
	if state == State.WAIT and state_time > 0.25:
		_enter(State.WINDUP)
	elif state == State.WINDUP and meter_locked < 0.0:
		meter_locked = meter_value
		sfx.play_whoosh()


## 上一球的結果還在畫面上、鏡頭仍是投手視角時，可以先選球種和瞄準下一球。
func _can_set_up_pitch() -> bool:
	return state == State.RESULT and not half_break and not made_contact and not play.get("throw_play", false)


func _update_pitch_aim() -> void:
	if not (state == State.WAIT or _can_set_up_pitch()) or mouse_pos.x < 0.0:
		return    # 開始投球動作之後瞄準點就固定了
	var o := cam.project_ray_origin(mouse_pos)
	var d := cam.project_ray_normal(mouse_pos)
	if absf(d.z) < 0.0001:
		return
	var p := o + d * (-o.z / d.z)
	pitch_aim = Vector2(clampf(p.x, -0.6, 0.6), clampf(p.y, 0.15, 1.45))


func _update_meter() -> void:
	meter_value = state_time / METER_TIME
	if meter_locked < 0.0 and meter_value >= 1.0:
		meter_locked = 1.0    # 沒按就自動出手：時機最差


func _meter_quality(v: float) -> float:
	return clampf(1.0 - absf(v - METER_SWEET) / (0.24 * _rule("meter")), 0.0, 1.0)


func _meter_verdict() -> String:
	if meter_quality >= 0.88:
		return "完美！"
	if meter_quality >= 0.6:
		return "不錯"
	var side := "太早偏高" if meter_locked < METER_SWEET else "太晚偏低"
	if meter_quality >= 0.3:
		return "有點失投（%s）" % side
	return "失投！（%s）" % side


## 依出手時機決定球速與控球誤差，然後交給一般的投球流程。
func _finalize_player_pitch() -> void:
	if meter_locked < 0.0:
		meter_locked = meter_value
	meter_quality = _meter_quality(meter_locked)
	var q := meter_quality
	var tired := _fatigue(GameState.HOME) if game else 0.0
	pitch_mph = float(pitch_def["mph"]) * (0.92 + 0.08 * q) * (1.0 - 0.05 * tired) * randf_range(0.995, 1.005)   # mph 已含球速能力
	var wildness := float(_my_pitcher_mults()["miss"]) * float(park_def.get("control", 1.0)) if game else 1.0
	var sd := PitchControl.spread(q, tired, pitch_key == "FF", pitch_aim, _zone()) * wildness
	var pull := PitchControl.pull(meter_locked, METER_SWEET, q) * wildness
	if game:
		if q >= 0.88:
			_momentum("perfect")
		if force_special:
			special.value = SpecialPitch.FULL
			special.armed = true
		if special.spend():
			special_type = _my_special()
			_career("special")
			var sp: Dictionary = SpecialPitch.TYPES[special_type]
			pitch_mph += float(sp["mph"])
			hud.popup(sp["name"] + "！", sp["color"])
			hud.flash(0.2)
			sfx.play_whoosh()
	pitch_target = _inside_miss() if force_hbp else pitch_aim + Vector2(randfn(0.0, sd), pull + randfn(0.0, sd))


## 場上投手會的必殺球。
func _my_special() -> String:
	return SpecialPitch.type_of(_my_pitcher()["card"]["pit"])


## 投球時的表現累積氣勢（key 見 SpecialPitch.GAINS）。
func _momentum(key: String) -> void:
	if game == null or role != Role.PITCH:
		return
	var was := special.full()
	special.gain(key, _rule("momentum"))
	if special.full() and not was:
		hud.popup("氣勢集滿！可以投必殺球", Color("fde047"))


func _can_special() -> bool:
	return game != null and role == Role.PITCH and mode == Mode.PLAY and special.full() and (state == State.WAIT or _can_set_up_pitch())


func _toggle_special() -> void:
	if _can_special():
		special.toggle()


## AI 打者在出手瞬間「看」這一球：決定要不要揮、揮的時機和位置。
## 它以為每一球都是速球的軌跡和上一球的速度，所以變化球的位移和速差會騙到它。
## 某一隊某一棒的能力倍率：{"power", "contact", "speed"}。電腦隊已經乘上球隊風格，玩家的含球隊加成、不含特殊能力。
func _hitter(team: int, slot: int) -> Dictionary:
	if team == GameState.HOME:
		var m := CardRules.hitter_mults(my_hitters[slot]["stats"])
		m["speed"] = float(m["speed"]) * _rule("run_speed")
		return m
	var base := _cpu_batter(slot)
	var mods: Dictionary = teams_def[0]["mods"]
	return {"power": float(base["power"]) * float(mods["power"]), "contact": float(base["contact"]) * float(mods["contact"]),
		"speed": float(base["speed"]) * float(mods["speed"])}


## 電腦打線的第 slot 棒（明星隊有自己的打線）。
func _cpu_batter(slot: int) -> Dictionary:
	return teams_def[0].get("lineup", CPU_LINEUP)[slot]


## 玩家這一棒的能力，含目前局面觸發的特殊能力（練習模式與全壘打大賽是平均值，每一球條件都一樣）。
func _my_hitter() -> Dictionary:
	if game == null:
		return {"power": 1.0, "contact": 1.0, "speed": 1.0}
	var m := CardRules.hitter_mults(CardRules.stats_with(my_hitters[_batter_slot()]["stats"], _hitter_boost()))
	if session:
		var b := session.hitter_boost(game)
		m["power"] = float(m["power"]) * float(b["power"]) * _rule("bat_power")
		m["contact"] = float(m["contact"]) * float(b["contact"]) * _rule("bat_contact")
	return m


## 打席中的玩家打者的特殊能力（天生的和覺醒的）。
func _my_traits() -> Array:
	return my_hitters[_batter_slot()]["traits"] if game else []


func _hitter_boost() -> Array:
	return CardRules.boosts("bat", _my_traits(), _hitter_ctx())


## 打者特殊能力看的局面。
func _hitter_ctx() -> Dictionary:
	return {"risp": game.bases[1] >= 0 or game.bases[2] >= 0, "balls": balls, "strikes": strikes,
		"behind": game.score[GameState.HOME] < game.score[GameState.AWAY], "loaded": game.runners_on() == 3,
		"first_inning": game.inning == 1, "last": game.inning >= game.innings}


## 場上的玩家投手（my_pitchers 的一項）。
func _my_pitcher() -> Dictionary:
	return my_pitchers[my_arm]


func _pitcher_boost() -> Array:
	return CardRules.boosts("pit", _my_pitcher()["traits"], _pitcher_ctx())


var _announced := {}             # 這個打席（投手是這個半局）已經播過特寫的能力


## 特殊能力剛好在這一球開始前觸發，就播特寫。同一個能力，打者每個打席、投手每個半局只播一次。
func _announce_traits() -> void:
	if game == null or half_break or autoplay:
		return
	var bat := role == Role.BAT
	var who: Dictionary = my_hitters[_batter_slot()] if bat else _my_pitcher()
	var key := "bat" if bat else "pit"
	var ctx := _hitter_ctx() if bat else _pitcher_ctx()
	var turn := "%s %d %s %s" % [key, game.inning, who["card"]["id"], stats["pa"] if bat else 0]
	if _announced.get("turn", "") != turn:
		_announced = {"turn": turn}
	if not _wish.is_empty() and not _wish["told"] and _wish["key"] == key and _wish["id"] == who["card"]["id"]:
		_wish["told"] = true
		hud.show_quote(roster, who["card"], Wishes.ask(_wish))
		return
	for t: String in who["traits"]:
		if not _announced.has(t) and CardRules.boosts(key, [t], ctx).any(func(v: int) -> bool: return v > 0):
			_announced[t] = true
			hud.show_trait(roster, who["card"], t)
			sfx.play_whoosh()
			return
	if bat and not _announced.has("clutch") and ctx["last"] and (game.bases[1] >= 0 or game.bases[2] >= 0) and game.score[GameState.HOME] <= game.score[GameState.AWAY]:
		_announced["clutch"] = true
		_quote(who["card"], "clutch")


## 球員開口說話（不一定每次都說）。
func _quote(card: Dictionary, event: String) -> void:
	if autoplay:
		return
	var text := Quotes.pick(card["id"], event, roster.growth.loyal.has(card["id"]), rng)
	if text != "":
		hud.show_quote(roster, card, text)


## 投手特殊能力看的局面。
func _pitcher_ctx() -> Dictionary:
	return {"on": game.runners_on() > 0, "strikes": strikes,
		"last": game.inning >= game.innings, "pitches": pitch_count[GameState.HOME],
		"balls": balls, "risp": game.bases[1] >= 0 or game.bases[2] >= 0, "ahead": game.score[GameState.HOME] > game.score[GameState.AWAY]}


func _my_pitcher_mults() -> Dictionary:
	var m := CardRules.pitcher_mults(CardRules.stats_with(_my_pitcher()["stats"], _pitcher_boost()))
	for k: String in ["velo", "miss", "spin", "ev"]:
		m[k] = float(m[k]) * _rule("pitch_" + k)
	return m


## 玩家現在能投的球種（PitchLibrary.PITCHES 的 key）。
func _pitch_keys() -> Array:
	return _my_pitcher()["card"]["pitches"] if game else (PITCH_KEYS if debug_pitches.is_empty() else debug_pitches)


## 玩家投手的這個球種：套上球速和變化的能力。蝴蝶球每一球飄的方向都不一樣。
func _my_pitch(key: String) -> Dictionary:
	var def: Dictionary = PitchLibrary.PITCHES[key].duplicate()
	if game:
		var m := _my_pitcher_mults()
		def["mph"] *= m["velo"]
		def["rpm"] *= m["spin"]
	if key == "KN":
		var a := randf() * TAU
		def["arm"] = cos(a)
		def["rise"] = sin(a)
		def["flutter"] = Vector3(KNUCKLE_FLUTTER, randf() * TAU, randf() * TAU)
	return def


## 電腦打者對這位投手的球速預期：球種普遍偏慢的投手（蝴蝶球）打者會等慢一點的球。
func _usual_mph() -> float:
	var sum := 0.0
	for k: String in _pitch_keys():
		sum += float(_my_pitch(k)["mph"])
	return AI_EXPECT_MPH + sum / _pitch_keys().size() - STANDARD_AVG_MPH


## 電腦打者有多看穿這一球（0–1），並把這一球記下來：最近幾球裡同一種球投越多，越騙不到人。
func _ai_read() -> float:
	var read := PitchPlan.read(player_recent, pitch_key, AI_MEMORY)
	player_recent.append(pitch_key)
	if player_recent.size() > AI_MEMORY:
		player_recent.pop_front()
	return read


func _zone() -> Vector3:
	return Vector3(PLATE_HALF, ZONE_BOTTOM, ZONE_TOP)


func _pitcher_text(team: int) -> String:
	if team != GameState.HOME:
		return "%s投手" % teams_def[team]["short"]
	var c: Dictionary = _my_pitcher()["card"]
	return "投手 #%d %s%s" % [c["no"], c["name"], _trait_text(_my_pitcher(), "pit")]


## 調子和特殊能力的名字；目前局面有觸發的能力加上記號。key：bat 或 pit。
func _trait_text(who: Dictionary, key: String) -> String:
	var text := ""
	var mood := roster.growth.mood(who["card"]["id"])
	if mood != 0 and not who.get("guest", false):
		text += "　" + Roster.Growth.MOODS[mood + 2]
	var ctx := _hitter_ctx() if key == "bat" else _pitcher_ctx()
	for t: String in who["traits"]:
		var on: bool = CardRules.boosts(key, [t], ctx).any(func(v: int) -> bool: return v > 0)
		text += "　%s%s" % ["★" if on else "", CardRules.Data.TRAITS[t]["name"]]
	return text


func _ratings_text(team: int, slot: int) -> String:
	if team == GameState.HOME:
		var st: Array = my_hitters[slot]["stats"]
		var text := "力量 %s　接觸 %s　腳程 %s" % [CardRules.grade(st[0]), CardRules.grade(st[1]), CardRules.grade(st[2])]
		return text + _trait_text(my_hitters[slot], "bat")
	var h := _hitter(team, slot)
	return "力量 %s　接觸 %s　腳程 %s" % [CardRules.grade(CardRules.rating_from_mult(h["power"])), CardRules.grade(CardRules.rating_from_mult(h["contact"])),
		CardRules.grade(CardRules.rating_from_mult(h["speed"], CardRules.SPEED_PER_POINT))]


## 目前 AI 打者的能力（練習模式是平均值）。
func _ai_rating() -> Dictionary:
	if game == null:
		return {"eye": 1.0, "contact": 1.0, "power": 1.0}
	var base := _cpu_batter(_batter_slot())
	var mods: Dictionary = teams_def[0]["mods"]
	return {"side": base["side"], "eye": float(base["eye"]) * float(mods["eye"]),
		"contact": float(base["contact"]) * float(mods["contact"]), "power": float(base["power"]) * float(mods["power"])}


func _plan_ai_swing(release: Vector3) -> void:
	var d: Dictionary = DIFFICULTIES[difficulty]
	var rt := _ai_rating()
	var cross := predicted_cross
	var ff_spin := PitchLibrary.spin_vector(PitchLibrary.PITCHES["FF"], pitcher_hand)
	var looks_like: Vector3 = BallPhysics.simulate_to_plane(release, ball.vel, ff_spin, 0.0)["pos"]
	var r := BallPhysics.RADIUS
	var out_x := maxf(0.0, absf(cross.x) - PLATE_HALF - r)
	var out_y := maxf(0.0, maxf(ZONE_BOTTOM - r - cross.y, cross.y - ZONE_TOP - r))
	var out := Vector2(out_x, out_y).length()
	var heat := PitchPlan.heat_at(batter_zones, Vector2(cross.x, cross.y), _zone())
	var heat_miss: float = PitchPlan.HEAT_MISS.get(heat, 1.0)
	var thrown: int = BattingExtras.GROUPS[pitch_key]
	var sat_right := ai_sit == thrown
	var sat_wrong := ai_sit != BattingExtras.Guess.NONE and not sat_right
	ai_fooled_by = thrown if sat_wrong else BattingExtras.Guess.NONE
	var p := 0.0
	if out == 0.0:
		var heart := absf(cross.x) < 0.13 and absf(cross.y - 0.78) < 0.17
		p = 0.82 if heart else 0.64
		if strikes == 2:
			p = 0.92
		elif balls == 3:
			p -= 0.2
		elif balls == 0 and strikes == 0:
			p -= 0.12
		p += float(PitchPlan.HEAT_SWING.get(heat, 0.0)) + (MindGame.SIT_RIGHT_SWING if sat_right else 0.0)
		if sat_wrong and strikes < 2:
			p -= MindGame.SIT_WRONG_TAKE
	else:
		var chase := float(d["ai_chase"]) / float(rt["eye"])
		p = maxf(0.26 * exp(-out / 0.09) * chase, AI_EDGE_SWING * exp(-out / (AI_EDGE_BLUR * sqrt(chase))))
		if pitch_key != "FF" and _in_zone(looks_like):
			p += 0.2 * chase    # 看起來像好球，最後才跑出去
		if strikes == 2:
			p *= 1.5
		if balls == 3:
			p *= 0.5
	var magic: Dictionary = SpecialPitch.TYPES.get(special_type, {"timing": 1.0, "aim": 1.0, "chase": 0.0})
	var swing := randf() < clampf(p + float(magic["chase"]), 0.0, 0.97)
	# 時機：用上一球的速度去「等」這一球，速差越大越容易太早或太晚
	var usual := minf(AI_EXPECT_MPH, _usual_mph())
	var expect_mph := usual if last_pitch_mph <= 0.0 else lerpf(usual, last_pitch_mph, 0.6)
	var read := _ai_read()
	if sat_right:
		read = maxf(read, MindGame.SIT_RIGHT_READ)
	expect_mph = lerpf(expect_mph, pitch_mph, read)
	var flight: float = BallPhysics.simulate_to_plane(release, ball.vel, ball.spin, BatModel.HANDS_Z)["t"]
	var fooled_s := (flight - flight * pitch_mph / expect_mph) * 0.55
	var arm := _my_pitcher_mults() if game else {"late": 1.0, "fool": 1.0}
	var early := fooled_s + MindGame.off_timing(ai_sit, thrown) + randfn(0.0, float(d["ai_timing"]) / float(rt["contact"]) * float(arm["late"]) * float(magic["timing"]) * sqrt(heat_miss) * (MindGame.SIT_WRONG_TIMING if sat_wrong else 1.0))
	# 位置：把變化球看成速球的軌跡，差多少就被騙多少
	var fool := randf_range(0.2, 1.0) * float(d["ai_fool"]) * (1.0 - read)
	var guess := cross.lerp(looks_like, fool)
	var noise := float(d["ai_aim"]) / float(rt["contact"]) * float(arm["fool"]) * float(magic["aim"])
	noise *= heat_miss * lerpf(PitchPlan.location_miss(last_cross, Vector2(cross.x, cross.y)), 1.0, read) * (MindGame.SIT_WRONG_AIM if sat_wrong else 1.0)
	last_cross = Vector2(cross.x, cross.y)
	var undercut := ai_undercut
	if game and "sinker" in _my_pitcher()["traits"]:
		undercut -= SINKER_TRAIT_AIM
	ai_plan = {
		"swing": swing,
		"early": early,
		"aim": Vector3(guess.x + randfn(0.0, noise), guess.y - undercut + randfn(0.0, noise * 0.7), 0.0),
		"power": float(PitchPlan.HEAT_POWER.get(heat, 1.0)) * (MindGame.SIT_RIGHT_POWER if sat_right else 1.0),
	}
	if sat_right or sat_wrong:
		hud.popup("他等的就是這一球！" if sat_right else "騙到他了！", Color("fca5a5") if sat_right else Color("86efac"))
	last_pitch_mph = pitch_mph
	if ai_bunt and strikes < 2:
		# 看起來是壞球就收棒（不碰）
		var pull := out > 0.1 or (pitch_key != "FF" and not _in_zone(looks_like) and out > 0.04)
		var bunt_noise := 0.045 / float(rt["contact"])
		ai_plan = {"swing": false, "bunt": true, "early": 0.0, "aim": Vector3.ZERO,
			"bunt_y": 2.0 if pull else guess.y + randfn(0.0, bunt_noise),
			"bunt_dir": randf_range(12.0, 30.0) * (1.0 if randf() < 0.5 else -1.0)}
	if special_type != "":
		_log("special %s" % special_type)
	_log("ai %s cross (%.2f, %.2f) out %.2f p %.2f swing %s early %+.0f ms q %.2f heat %d noise %.3f sit %s" % [pitch_key, cross.x, cross.y, out, p, swing, early * 1000.0, meter_quality, heat, noise, "right" if sat_right else ("wrong" if sat_wrong else "none")] + " on %d" % ai_sit + " odds %s" % str(Array(ai_sit_odds).map(func(o: float) -> int: return roundi(o * 100.0))))


func _ai_batter() -> void:
	if ai_plan.is_empty() or not ai_plan["swing"] or state != State.PITCH or swung or not ball_active:
		return
	if ball.vel.z <= 0.0:
		return
	var time_to := (BatModel.HANDS_Z - ball.pos.z) / ball.vel.z
	var need := BatModel.TIME_TO_CONTACT
	if time_to <= need + float(ai_plan["early"]):
		aim = ai_plan["aim"]
		_try_swing()


## 自動測試：隨機選球種、瞄準、抓時機。
func _autoplay_pitcher() -> void:
	if _can_change_pitcher() and _fatigue(GameState.HOME) > 0.3:
		_bring_in(range(my_pitchers.size()).filter(func(i: int) -> bool: return not i in arms_used)[0])
	if state == State.WAIT and state_time >= 0.3 and state_time - get_process_delta_time() < 0.3 and _can_pickoff() and randf() < 0.2:
		_player_pickoff()
	elif state == State.WAIT and state_time > 0.6:
		sel_pitch = randi() % _pitch_keys().size()
		if randf() < 0.65:
			pitch_aim = Vector2(randf_range(-0.2, 0.2), randf_range(0.5, 1.05))
		else:
			pitch_aim = Vector2(randf_range(-0.38, 0.38), randf_range(0.3, 1.25))
		_auto_press = METER_SWEET + randfn(0.0, 0.08)
		if special.full() and not special.armed:
			special.toggle()
		_refresh_hud()
		_enter(State.WINDUP)
	elif state == State.WINDUP and meter_locked < 0.0 and meter_value >= _auto_press:
		meter_locked = meter_value


func _update_pitch_overlay(r) -> void:
	r.hint_visible = false
	r.zone_visible = show_zone and not cam_follow
	var z0 := cam.unproject_position(Vector3(-PLATE_HALF, ZONE_TOP, 0.0))
	var z1 := cam.unproject_position(Vector3(PLATE_HALF, ZONE_BOTTOM, 0.0))
	r.zone_rect = Rect2(z0, z1 - z0).abs()
	r.reticle_visible = state == State.WAIT or state == State.WINDUP or _can_set_up_pitch()
	r.locked = state == State.WINDUP
	var c := Vector3(pitch_aim.x, pitch_aim.y, 0.0)
	var reach := PitchControl.spread(1.0, 0.0, pitch_key == "FF", pitch_aim, _zone()) * AIM_RING_SPREADS
	var a := cam.unproject_position(c + Vector3(-reach, reach, 0))
	var b := cam.unproject_position(c + Vector3(reach, -reach, 0))
	r.rect = Rect2(a, b - a).abs()
	r.zone_heat = batter_zones
	r.zone_flipped = z0.x > z1.x
	hud.set_chart_heat(batter_zones, r.zone_flipped)
	r.aim_note = PitchPlan.location_note(last_cross, pitch_aim) if r.reticle_visible and not r.locked and not pa_new else 0
	r.queue_redraw()
	hud.set_pitcher_side(float(pitcher_hand))
	hud.set_meter(state == State.WINDUP, meter_value, meter_locked, METER_SWEET)
	hud.set_pitch_menu_visible(state == State.WAIT or state == State.WINDUP or _can_set_up_pitch())


# ---------------------------------------------------------------- 畫面更新

func _update_visuals(delta: float, real_dt: float) -> void:
	_update_aim()
	_update_squad(delta)
	# 球
	var show_ball: bool = ball_active or state == State.IN_PLAY or state == State.REPLAY or (state == State.RESULT and (made_contact or play.get("throw_play", false)))
	ball_mesh.visible = show_ball
	ball_shadow.visible = show_ball
	if state == State.WINDUP:
		# 出手前球握在投手手上
		ball_mesh.visible = true
		ball_mesh.position = _pitcher_ball_hand()
		ball_mesh.scale = Vector3.ONE * _ball_size(ball_mesh.position)
	if show_ball:
		ball_mesh.position = ball.pos
		if ball.spin.length() > 1.0:   # 轉速放慢成眼睛看得到的樣子
			ball_mesh.rotate(ball.spin.normalized(), minf(ball.spin.length() * 0.12, 30.0) * delta)
		if special_type != "" and state == State.PITCH:
			var k := inverse_lerp(_release_point().z, 0.0, ball.pos.z)
			ball_mesh.position += SpecialPitch.wobble(special_type, k)
			ball_mesh.visible = not SpecialPitch.hidden(special_type, k)
		# 球離鏡頭很遠時放大，維持最小的可見尺寸；鏡頭拉近時就不用放那麼大
		ball_mesh.scale = Vector3.ONE * _ball_size(ball.pos)
		ball_shadow.position = Vector3(ball.pos.x, 0.03, ball.pos.z)
		var hgt := ball.pos.y
		ball_shadow.scale = Vector3.ONE * (1.0 + hgt * 0.03)
		var sm: StandardMaterial3D = ball_shadow.material_override
		sm.albedo_color.a = clampf(0.5 - hgt * 0.012, 0.08, 0.5)
		# 軌跡只畫擊出去的那一段，被野手接到之後就收掉
		if made_contact and not play.is_empty() and int(play["fielder"]) >= 0 and play_t >= float(play["field_time"]):
			trail.clear()
		elif body_hit.is_empty():
			trail.add_point(ball_mesh.position)
			if not ball_mesh.visible:
				trail.clear()
	trail.rebuild(cam, delta)
	# 本壘板上的通過點標記
	if cross_marker.visible:
		cross_marker_time += real_dt
		var m: StandardMaterial3D = cross_marker.material_override
		m.albedo_color.a = clampf(1.6 - cross_marker_time, 0.0, 0.95)
		if cross_marker_time > 1.6:
			cross_marker.visible = false
	zone_frame.visible = show_zone and not cam_follow and role == Role.BAT and cam_shot != Shot.MENU
	pitch_path.update(cam, path_live and show_path and mode == Mode.PLAY and cam_shot == Shot.PLATE and (state == State.RESULT or state == State.WAIT), real_dt)
	# 打者與球棒
	_update_batter()
	swing_fx.update(real_dt, bat.active and bat.can_hit() and not _batter_running(), vis_hands, vis_hands + vis_dir * BatModel.LENGTH)
	# 瞄準框
	var at_plate := role == Role.BAT and mode == Mode.PLAY and not cam_follow and not made_contact
	hud.teaching = tutorial != null
	hud.set_power(at_plate, power_swing)
	hud.set_bunt(at_plate and kind != GameKind.DERBY, bunting)
	hud.bat_buttons.sync(at_plate, _can_guess() and (hud.tactics_open() or hud.teaching or extras.guess > 0), extras, real_dt, _shown_odds() if at_plate else PackedFloat32Array())
	if tutorial and mode == Mode.PLAY:
		tutorial_panel.show_step(tutorial, touch_ui, bat_style != BattingAssist.Style.TIMING)
	hud.set_help_visible(tutorial == null)
	hud.sync_chart()
	hud.set_pickoff(_can_pickoff())
	if game and role == Role.PITCH:
		var sp: Dictionary = SpecialPitch.TYPES[_my_special()]
		hud.set_special(true, special.value / SpecialPitch.FULL, _can_special(), special.armed, sp["name"], sp["color"])
	else:
		hud.set_special(false)
	hud.set_bullpen(_can_change_pitcher(), BULLPEN + 1 - pitchers_used[GameState.HOME])
	var send := _send_option()
	hud.set_steal(_can_call_steal(), steal_from > 0 and role == Role.BAT, _send_label(send))
	var moment := _pending_moment()
	if _moment_showing(moment):
		var at := squad.fielder(int(moment["fielder"])).global_position + Vector3(0, 1.0, 0)
		var left := float(moment["t"]) - play_t
		hud.set_moment(true, cam.unproject_position(at), left / MOMENT_LEAD, absf(left) <= float(moment["window"]), "接！" if moment["key"] == "catch" else "傳！")
	else:
		hud.set_moment(false)
	var r := hud.reticle
	r.zone_visible = false
	if role == Role.PITCH:
		_update_pitch_overlay(r)
		if state == State.IN_PLAY:
			_update_hit_panel()
		return
	hud.set_chart_heat(PackedInt32Array(), false)
	r.reticle_visible = not cam_follow
	r.locked = bat.active or bat.finished
	var half_h := _reach()
	var a := cam.unproject_position(aim + Vector3(-0.11, half_h, 0))
	var b := cam.unproject_position(aim + Vector3(0.11, -half_h, 0))
	r.rect = Rect2(a, b - a).abs()
	r.hint_visible = show_hint and state == State.PITCH and not cam_follow
	r.hint_pos = cam.unproject_position(predicted_cross)
	r.hint_strike = _outside_zone() <= 0.0
	r.ring_visible = ((show_ring and HINT_ALLOWED[difficulty]) or tutorial != null) and state == State.PITCH and not swung and not bunting
	if r.ring_visible:
		var window := flight_time - _press_lead()
		r.ring_left = (window - state_time) / maxf(window, 0.05)
		r.ring_ready = absf(window - state_time) < RING_READY
	r.queue_redraw()
	if state == State.IN_PLAY:
		_update_hit_panel()


## 野手與跑者：播放 play 的時候照 play 擺，其他時候待機。
func _update_squad(delta: float) -> void:
	if not play.is_empty() and (state == State.IN_PLAY or state == State.RESULT or state == State.REPLAY):
		squad.animate_play(play, play_t, delta, play_speed)
		if made_contact or play.get("throw_play", false):
			ball.pos = squad.ball_pos(play, play_t)
			if kind == GameKind.DERBY and derby_targets and state == State.IN_PLAY:
				if _derby_prev.distance_to(ball.pos) < 30.0:    # 剛擊出的第一格還是上一球的位置
					derby_targets.check(_derby_prev, ball.pos)
				_derby_prev = ball.pos
		return
	var crouch := 0.25
	if pitcher_anim_t > 0.0:
		crouch = lerpf(0.25, 1.0, smoothstep(0.5, 0.95, pitcher_anim_t))
	var glove := Vector3(0.0, 0.75, CATCHER_Z)
	if role == Role.PITCH and state == State.WAIT:
		glove = Vector3(pitch_aim.x, pitch_aim.y, CATCHER_Z)
	elif state == State.WINDUP and role == Role.PITCH:
		glove = Vector3(pitch_aim.x, pitch_aim.y, CATCHER_Z)
	elif state == State.PITCH or state == State.RESULT:
		glove = Vector3(predicted_cross.x, predicted_cross.y, CATCHER_Z)
	if pitcher_anim_t < 0.0:
		_animate_pitcher(-1.0)
	var empty: Array[int] = [-1, -1, -1]
	squad.idle(clock, crouch, glove, game.bases if game else empty)
	if game and steal_from > 0 and (state == State.WINDUP or state == State.PITCH):
		var t := state_time - RELEASE_TIME if state == State.WINDUP else state_time
		var lead := PlaySim.LEAD if steal_from == 1 else PlaySim.STEAL3_LEAD
		squad.run_runner(PlaySim._run(game.bases[steal_from - 1], steal_from, steal_from + 1, steal_jump, lead), t, delta)


## 打者丟下球棒開始跑（之後交給 squad 擺）。
func _batter_running() -> bool:
	if play.is_empty() or not (made_contact or play.get("walk", false)):
		return false
	return play["result"] != "foul" and play_t >= _batter_start()


## 打者丟下球棒起跑的時間（play_t），沒有要跑就是 INF。
func _batter_start() -> float:
	for r in play["runners"]:
		if r["from"] == 0:
			return float(r["start"])
	return INF


func _update_batter() -> void:
	var side := float(batter_side)
	var st := _stance()
	var body_x := BatModel.body_x_for(batter_side, st)
	var dz := st.y
	if _batter_running():
		bat_node.global_transform = BatMesh.tossed(vis_hands, vis_dir, Vector3(body_x * 0.55, 0.035, 0.5 + dz), Vector3(-side * 0.92, 0.0, 0.38).normalized(), play_t - _batter_start(), play["result"] == "hr")
		return
	batter_char.position = Vector3(body_x, 0.0, 0.05 + dz)
	batter_char.rotation.y = -side * PI * 0.5
	batter_char.set_flap_side(batter_side > 0)

	# 預備動作跟著投手的抬腿
	var load := 0.0
	var relax := 0.0
	if pitcher_anim_t >= 0.0:
		load = smoothstep(0.3, 0.8, pitcher_anim_t)
		relax = smoothstep(1.4, 1.9, pitcher_anim_t)
	var swinging := bat.active or bat.finished
	var gloom := smoothstep(0.55, 1.1, state_time) if struck_out and state == State.RESULT else 0.0
	var bunt_pose := bunting and not swinging and not made_contact
	var delta := get_process_delta_time()
	var to_local := batter_char.global_transform.affine_inverse()

	# 球棒的位置（本地座標）：揮棒照 BatterMotion，其他時候慢慢移到該在的地方
	var hold: Array[Vector3] = [to_local * vis_hands, (to_local.basis * vis_dir).normalized()]
	var ph: Array[float] = [0.0, 0.0]
	if swinging:
		if _swing_from.is_empty():
			_swing_from = hold
			_after_swing = 0.0
		if bat.finished:
			_after_swing += delta
		ph = BatterMotion.phase(bat, _after_swing)
		hold = BatterMotion.swing(bat, _after_swing, _swing_from, to_local)
	else:
		if not _swing_from.is_empty():
			_swing_from = []
			_recover = 0.0
		_recover = minf(1.0, _recover + delta / BatterMotion.RECOVER_TIME)
		var goal := BatterMotion.ready(side, load * (1.0 - relax), clock * 2.6)
		if bunt_pose:
			var bb := _bunt_bat()
			goal = [to_local * bb[0], (to_local.basis * bb[1]).normalized()]
		var k := 1.0 - exp(-(14.0 if bunt_pose else 9.0) * delta)
		hold = [hold[0].lerp(goal[0], k), BatterMotion.turn(hold[1], goal[1], k)]
	if gloom > 0.0:   # 三振之後把球棒垂下來
		var low := Vector3(side * 0.10, 0.86, -0.34)
		var low_dir := Vector3(side * 0.22, -0.95, -0.2).normalized()
		hold = [hold[0].lerp(low, gloom), BatterMotion.turn(hold[1], low_dir, gloom)]
	vis_hands = batter_char.to_global(hold[0])
	vis_dir = (batter_char.global_basis * hold[1]).normalized()
	bat_node.global_transform = BatMesh.aim(vis_hands, vis_dir)

	var pose := BatterMotion.pose(side, load, ph, hold, clock, batter_char.style(), relax)
	if swinging:
		_batter_last = pose
	elif _recover < 1.0:
		pose = Poses.blend(_batter_last, pose, smoothstep(0.0, 1.0, _recover))
	_bunt_ready = move_toward(_bunt_ready, float(bunt_pose), delta / 0.25)
	var squared := smoothstep(0.0, 1.0, _bunt_ready)
	if squared > 0.0:
		BatterMotion.square(pose, side, squared)
	BatterMotion.grip(pose, side, hold, lerpf(BatterMotion.SPLIT, BatterMotion.BUNT_HAND, squared))
	if state == State.RESULT and not body_hit.is_empty():
		Poses.flinch(pose, side, smoothstep(0.0, 0.12, state_time) * (1.0 - smoothstep(0.35, 0.8, state_time)))
	Poses.dejected(pose, side, gloom)
	# 打出去之後站著欣賞自己的球
	var admire: bool = made_contact and not play.is_empty() and play_t > 0.35 and play["result"] != "foul"
	batter_char.watch = ball.pos if admire else null
	batter_char.set_mood(Character.Mood.SAD if gloom > 0.3 else (Character.Mood.HAPPY if admire and play["result"] == "hr" else Character.Mood.FOCUS))
	batter_char.apply_pose(pose)


func _animate_pitcher(t: float) -> void:
	if pitcher_char == null:
		return
	var rel := pitcher_char.to_local(_release_point())
	pitcher_char.watch = null
	if t < 0.0:
		pitcher_char.apply_pose(Poses.pitcher_set(clock, float(pitcher_hand), rel, 1.0 - smoothstep(0.3, 0.65, state_time)))
		return
	var pose := Poses.pitcher(t, float(pitcher_hand), rel, float(pitcher_char.style()["windup"]))
	pitcher_char.apply_pose(squad.pitcher_reaction(pose, get_process_delta_time()))


## 球的顯示大小：近看是真實大小，手才握得住；離鏡頭很遠時放大，才看得到。
func _ball_size(at: Vector3) -> float:
	return maxf(1.0 / BALL_DRAWN, cam.global_position.distance_to(at) * 0.045 * Trail.zoom(cam))


func _pitcher_ball_hand() -> Vector3:
	return pitcher_char.ball_pos["r" if pitcher_hand > 0 else "l"]



## 固定（不追球）的鏡頭：[位置, 看的點, 視角, 移動速度]。
func _shot_view(shot: int) -> Array:
	match shot:
		Shot.MENU when victory.active:
			return victory.shot()
		Shot.MENU:
			# 選單背景：幾個慢慢推的定鏡輪流，主角放在左邊選單和右邊模式按鈕中間
			var u := fmod(clock, MENU_SHOT_TIME) / MENU_SHOT_TIME - 0.5
			var bx := batter_char.position.x
			var sx := signf(bx)
			match _menu_cut():
				0:
					# 左右打都從正面拍
					return [Vector3(bx - sx * 2.3 + u * 0.7, 1.15, -3.3), Vector3(bx + (0.7 if sx < 0.0 else 0.45), 1.12, 0.1), 38.0, 1.5]
				1:
					return [Vector3(-2.6 + u * 0.6, 1.45, RUBBER_Z + 4.6), Vector3(-0.75, 1.35, RUBBER_Z), 36.0, 1.5]
				2:
					return [Vector3(-7.5, 2.4 + u * 0.8, 9.5), Vector3(-2.4 + sx * 0.2, 1.4, RUBBER_Z), 38.0, 1.5]
			var a := clock * 0.05
			return [Vector3(sin(a) * 38.0, 11.0 + sin(clock * 0.11) * 2.0, -22.0 + cos(a) * 38.0), Vector3(0.0, 1.0, -12.0), 50.0, 1.5]
		Shot.THROW:
			var bp := PlaySim.base_pos(int(play["runners"][0]["to"]))
			var from: Vector3 = play["throws"][0]["from"] if not play["throws"].is_empty() else Vector3.ZERO
			return [Vector3(bp.x * 0.15, 7.5, 10.0), Vector3(from.x, 0.0, from.z).lerp(bp, 0.6) + Vector3(0, 1.0, 0), 40.0, 3.0]
		Shot.REPLAY:
			if play["result"] == "hr":
				# 從牆後看台往回看：畫面同時框住球跟落點，球飛進來的過程都看得到
				var look: Vector3 = ball.pos.lerp(replay_land, 0.45)
				var span := ball.pos.distance_to(replay_land) * 0.35 + 8.0
				return [replay_cam, look, clampf(rad_to_deg(2.0 * atan(span / maxf(replay_cam.distance_to(look), 1.0))), 14.0, 70.0), 6.0]
			return [replay_cam, ball.pos, clampf(rad_to_deg(2.0 * atan(9.0 / maxf(replay_cam.distance_to(ball.pos), 1.0))), 10.0, 50.0), 6.0]
		Shot.HR_WIDE:
			# 全壘打之後：拉成本壘後方的大遠景，看外野上空的煙火
			return [Vector3(0.0, 12.0, 22.0), Vector3(0.0, 30.0, -120.0), 55.0, 1.2]
	return _plate_view() + [3.0]


## 選單背景現在輪到第幾個鏡頭。直式畫面被選單蓋滿，特寫只會露出半個人，所以固定用繞場的遠景。
func _menu_cut() -> int:
	return 3 if portrait else int(clock / MENU_SHOT_TIME) % 4


## 現在該用哪一種鏡頭。
func _current_shot() -> int:
	if mode == Mode.MENU:
		return Shot.MENU
	if state == State.RESULT and play.get("throw_play", false):
		return Shot.THROW
	if state == State.REPLAY:
		return Shot.REPLAY
	if not cam_follow or (role == Role.PITCH and state == State.IN_PLAY and play_t < PITCH_CONTACT_HOLD):
		return Shot.PLATE
	if made_contact and not play.is_empty() and play["result"] == "hr" and _events.has("hr"):
		return Shot.HR_WIDE
	return Shot.FOLLOW


## 球打出去之後的鏡頭：框住球、處理球的人和要傳的壘包。沒有守備可看的時候（界外球）只追球。
func _follow_play(delta: float) -> void:
	var spots := PlayFrame.points(play, play_t)
	if spots.is_empty():
		rig.follow(ball.pos, delta)
	else:
		rig.frame(PlayFrame.stand(play), ball.pos, spots, _aspect(), delta)


func _snap_play(at: Vector3) -> void:
	var spots := PlayFrame.points(play, play_t)
	if spots.is_empty():
		rig.snap_follow(at)
	else:
		rig.snap_frame(PlayFrame.stand(play), at, spots, _aspect())


func _aspect() -> float:
	var screen := get_viewport().get_visible_rect().size
	return screen.x / screen.y


func _update_camera(delta: float, real_dt: float) -> void:
	var shot := _current_shot()
	var changed := shot != cam_shot
	var menu_cut := shot == Shot.MENU and (changed or (fmod(clock, MENU_SHOT_TIME) < delta and not victory.active))
	var from_follow := cam_shot == Shot.FOLLOW or cam_shot == Shot.HR_WIDE
	cam_shot = shot
	if shot == Shot.FOLLOW or (shot == Shot.REPLAY and replay_near_home):
		# 從投手視角（面向本壘）換過來要轉半圈，直接切
		if changed and rig.should_cut(CameraRig.follow_pos(ball.pos), ball.pos):
			_snap_play(ball.pos)
		else:
			_follow_play(delta)
	else:
		var v := _shot_view(shot)
		# 追完球回到投打對決也直接切：鏡頭可能還在外野，拉回來會掃過整個球場
		if menu_cut or changed and ((shot == Shot.PLATE and from_follow) or rig.should_cut(v[0], v[1])):
			rig.snap(v[0], v[1], v[2])
		else:
			rig.move_to(v[0], v[1], v[2], v[3], delta)
	_apply_rig()
	Parks.follow(self, cam)
	hud.turn_wind(role == Role.PITCH and shot == Shot.PLATE)
	# 打擊視角不畫捕手（會擋住好球帶）
	var hide_catcher := mode != Mode.MENU and role == Role.BAT and (not cam_follow or play_t < 0.6)
	cam.cull_mask = 0xFFFFF & ~(1 << (Squad.BEHIND_PLATE_LAYER - 1)) if hide_catcher else 0xFFFFF
	if not debug_cam.is_empty():
		cam.position = debug_cam[0]
		cam.look_at(debug_cam[1])
		cam.fov = debug_cam[2]
	# 擊球震動（用真實時間衰減，hit-stop 期間也會震）
	shake = maxf(0.0, shake - real_dt * 2.5)
	var amp := shake * shake * 0.06
	cam.h_offset = randf_range(-1.0, 1.0) * amp
	cam.v_offset = randf_range(-1.0, 1.0) * amp
