class_name Live2DRegistry
## Registry for native Live2D Cubism 5 (.moc3) models and 2.5D story character rigs.
## Supports dynamic discovery of user/custom models from:
##   - user://live2d/<id>/*.model3.json
##   - res://assets/live2d/custom/<id>/*.model3.json

const CUBISM_MODELS := {}

const STORY_CAST := {
	"remilia": {
		"id": "remilia",
		"name": "REMILIA",
		"title": "리듬게임 스트리머",
		"accent_color": Color(0.85, 0.18, 0.34),
		"rig_texture": "res://assets/live2d/rigs/remilia.png",
		"reactions": {
			"head": [
				"잠깐만요. 지금 채팅 읽고 있어요.",
				"이거 누르면 소리 나요?",
				"아, 마이크 켜져 있었네."
			],
			"body": [
				"한 판만 더 하고 끌게요.",
				"지금 건 레믹스예요.",
				"연타요? 그건 제가 좋아하죠."
			],
			"greet": [
				"오셨어요? 지금 막 큐 돌렸어요.",
				"키 소리 너무 크면 말씀해 주세요."
			],
		},
	},
	"lion": {
		"id": "lion",
		"name": "사돌이",
		"title": "사돌 마을의 파트너 사자",
		"accent_color": Color(0.94, 0.72, 0.24),
		"rig_texture": "res://assets/live2d/rigs/lion.png",
		"reactions": {
			"head": [
				"거기, 귀 뒤에. 아, 그래. 거기.",
				"야, 너 손 되게 따뜻하다.",
				"벌써 끝이야? 이쪽 갈기도 좀 해 줘."
			],
			"body": [
				"다음 무대도 우리 둘이 쓸어 버리자고.",
				"어라? 나 방금 발로도 박자 맞췄어.",
				"배고프다… 끝나고 가래떡 먹으러 갈래?"
			],
			"greet": [
				"왔냐? 나 지금 꼬리로 박자 세고 있었어.",
				"난 준비됐어. 네가 넷 세면 들어간다?"
			],
		},
	},
	"cub": {
		"id": "cub",
		"name": "아기 사자",
		"title": "사돌 마을의 귀여운 응원단장",
		"accent_color": Color(1.0, 0.82, 0.40),
		"rig_texture": "res://assets/live2d/rigs/cub.png",
		"reactions": {
			"head": [
				"으응, 거기 좋아!",
				"나도 크면 형처럼 칠 수 있겠지?",
				"히히, 간지러워!"
			],
			"body": [
				"쿵 할 때마다 뛰는 거야. 봐 봐!",
				"나 여기서 응원할게! 잘해!",
				"우와! 방금 그거 한 번만 더 해 봐!"
			],
			"greet": [
				"어흥… 나랑 놀아 줄래?",
				"오늘도 옆에서 봐도 돼?"
			],
		},
	},
	"luna": {
		"id": "luna",
		"name": "루나",
		"title": "은빛 머리의 라이벌 리듬 게이머",
		"accent_color": Color(0.88, 0.28, 0.40),
		"rig_texture": "res://assets/live2d/rigs/luna.png",
		"reactions": {
			"head": [
				"잠깐, 갑자기 머리 만지지 마!",
				"…뭐, 응원은 고마워.",
				"나 지금 박자 세고 있었는데. 일부러 그랬지?"
			],
			"body": [
				"내 풀콤 기록 봤어? 어디, 한번 깨 봐.",
				"다음 곡은 내가 이길 거야. 두고 봐.",
				"너 언제 그렇게 늘었어? …제법인데?"
			],
			"greet": [
				"왔네? 오늘은 진짜 한 판만 하는 거다?",
				"싱크 다 맞췄어? 그럼 시작한다."
			],
		},
	},
	"champ": {
		"id": "champ",
		"name": "트기장 챔피언",
		"title": "사돌 트기장의 무패 챔피언",
		"accent_color": Color(0.32, 0.56, 0.92),
		"rig_texture": "res://assets/live2d/rigs/champ.png",
		"reactions": {
			"head": [
				"야, 머플러 좀 놔 봐. 머리까지 다 헝클어졌잖아.",
				"됐어, 됐어. 챔피언 체면 좀 살려 주라.",
				"오, 눈빛 봐라. 오늘 좀 치겠는데?"
			],
			"body": [
				"링에 올라가면… 아, 무대지. 아무튼 박자부터 잡아.",
				"딱 맞게 쳐 봐. 관중석에서 바로 소리 나온다니까?",
				"내 자리 탐나냐? 그럼 끝까지 버텨 봐."
			],
			"greet": [
				"내가 트기장 챔피언이야. 너 얼마나 치나 좀 보자.",
				"준비됐냐? 야, 오늘 한 판 제대로 해 보자."
			],
		},
	},
	"icedj": {
		"id": "icedj",
		"name": "빙결 DJ",
		"title": "얼음 동굴의 쿨한 비트메이커",
		"accent_color": Color(0.32, 0.86, 0.98),
		"rig_texture": "res://assets/live2d/rigs/icedj.png",
		"reactions": {
			"head": [
				"헤드셋 건드리면 EQ가 튄다고.",
				"고맙다. 이 말은 딱 한 번만 할게.",
				"오, 방금 그 박자 괜찮은데?"
			],
			"body": [
				"볼륨 좀 올린다. 저기 얼음도 좀 녹여야지.",
				"드롭 놓치면 손 굳는다. 잘 들어.",
				"이 곡 빠르기, 지금 발로 짚어 둬."
			],
			"greet": [
				"빙결 DJ 찾았어? 나야. 한 곡 틀어 줄까?",
				"턴테이블 다 맞췄어. 한 판 갈까?"
			],
		},
	},
	"magician": {
		"id": "magician",
		"name": "룰렛 마술사",
		"title": "신출귀몰한 카지노 일루셔니스트",
		"accent_color": Color(0.62, 0.34, 0.90),
		"rig_texture": "res://assets/live2d/rigs/magician.png",
		"reactions": {
			"head": [
				"모자는 살살. 비둘기 대신 음표가 튀어나올지도 몰라요.",
				"어허, 마술사한테 비법을 물으시면 쓰나요?",
				"오늘은 운이 꽤 좋으시겠는데요?"
			],
			"body": [
				"자, 다음 카드는 퍼펙트일까요, 미스일까요?",
				"손이 아무리 빨라도 한 박자 놓치면 들키거든요.",
				"자, 이제부터가 쇼타임입니다!"
			],
			"greet": [
				"어서 오세요. 오늘 밤은 제가 한 곡 보여 드리죠.",
				"룰렛 돌립니다. 자, 어느 박자에 멈출까요?"
			],
		},
	},
	"keeper": {
		"id": "keeper",
		"name": "탑 관리자",
		"title": "홍마탑의 냉철한 수호자",
		"accent_color": Color(0.76, 0.22, 0.32),
		"rig_texture": "res://assets/live2d/rigs/keeper.png",
		"reactions": {
			"head": [
				"…버릇하고는. 이번만 봐주겠네.",
				"탑 안에선 차례를 좀 지켜 주게.",
				"허, 썩 싫진 않구먼."
			],
			"body": [
				"위층으로 가고 싶다고? 어디, 한 곡 쳐 보게.",
				"난 딱 맞게 치는 게 좋더군. 한 음도 덧붙일 것 없이.",
				"조금만 더 가면 꼭대기야. 손 떨지 말고."
			],
			"greet": [
				"이 탑은 내가 관리하네. 지나가려면 시험부터 봐야지.",
				"이래서 명부를 안 덮고 있었지. 시작해 보세."
			],
		},
	},
	"noodle_master": {
		"id": "noodle_master",
		"name": "가래떡 장인",
		"title": "쫄깃한 박자의 달인",
		"accent_color": Color(0.95, 0.78, 0.32),
		"rig_texture": "res://assets/live2d/rigs/noodle_master.png",
		"reactions": {
			"head": [
				"허허, 이러다 머리띠 다 틀어지겠다.",
				"젊은 친구라 그런가, 손에 힘이 좋구먼.",
				"허, 손맛이 제법이야. 떡메 좀 쳐 봤냐?"
			],
			"body": [
				"어깨에 힘 빼고. 쿵, 덕. 떡 칠 때처럼 말이야.",
				"박자 꼬였어? 숨 한 번 돌리고 다시 뽑아 봐.",
				"가래떡 식겠다. 어서 한 입 먹어 봐라."
			],
			"greet": [
				"왔냐? 방금 가래떡 한 줄 뽑았는데, 한 판 할까?",
				"떡메 소리 잘 들어라. 내가 먼저 칠 테니."
			],
		},
	},
	"foreman": {
		"id": "foreman",
		"name": "광산 반장",
		"title": "황금 광산의 든든한 현장 반장",
		"accent_color": Color(0.95, 0.80, 0.22),
		"rig_texture": "res://assets/live2d/rigs/foreman.png",
		"reactions": {
			"head": [
				"안전모부터 똑바로 써. 현장에선 그게 기본이야.",
				"오, 기합 제대로 들어갔는데?",
				"오늘도 사고 없이 끝까지 가자. 콤보도 안 끊고."
			],
			"body": [
				"옆 사람하고 박자를 맞춰야 두 배는 더 캐지.",
				"땀 흘린 만큼 캐 가는 데가 여기 광산이야.",
				"자, 다음 구간이다. 한눈팔지 마."
			],
			"greet": [
				"내가 여기 반장이야. 안전모 챙겼으면 시작하자.",
				"곡괭이 소리 들리지? 거기 맞추면 돼."
			],
		},
	},
	"wrecker": {
		"id": "wrecker",
		"name": "렉카 기사",
		"title": "고속도로의 질주 리듬 드라이버",
		"accent_color": Color(0.95, 0.55, 0.14),
		"rig_texture": "res://assets/live2d/rigs/wrecker.png",
		"reactions": {
			"head": [
				"야야, 운전할 때만 그러지 말랬냐? 모자 좀 놔.",
				"오, 슬슬 액셀 좀 밟아 볼까?",
				"기름도 꽉 채웠어. 이제 좀 신나네!"
			],
			"body": [
				"박자 놓치면 불러. 내가 끌고 가 줄게.",
				"기어 올린다. 고속도로 들어가면 이 박자야.",
				"핸들 꽉 잡아. 딱 맞춰 들어가자고."
			],
			"greet": [
				"렉카 왔어. 어디까지 끌어다 주면 돼?",
				"벨트 맸어? 그럼 간다!"
			],
		},
	},
	"fisher": {
		"id": "fisher",
		"name": "낚시꾼",
		"title": "고요한 호수의 대어 사냥꾼",
		"accent_color": Color(0.32, 0.68, 0.56),
		"rig_texture": "res://assets/live2d/rigs/fisher.png",
		"reactions": {
			"head": [
				"쉿. 물고기 다 달아나겠네.",
				"좀만 더 기다려. 급히 당기면 큰놈은 놓쳐.",
				"오늘 물때가 아주 좋아!"
			],
			"body": [
				"입질 온다고 바로 당기면 안 돼. 기다렸다가… 지금!",
				"숨 좀 돌려. 저 물결 봐, 얼마나 느긋해.",
				"이야, 방금 그거 퍼펙트지? 낚시였으면 월척인데."
			],
			"greet": [
				"왔어? 바람이나 쐬면서 천천히 맞춰 보자고.",
				"오늘은 한 건 낚아야지. 물고기든 최고 기록이든."
			],
		},
	},
	"guild": {
		"id": "guild",
		"name": "상인 조합장",
		"title": "황금 저울의 카리스마 조합장",
		"accent_color": Color(0.84, 0.68, 0.24),
		"rig_texture": "res://assets/live2d/rigs/guild.png",
		"reactions": {
			"head": [
				"물건을 보셔야지, 내 머리를 만져서 뭘 아시겠나?",
				"고맙네. 자네가 믿어 주니 됐어.",
				"허, 자네 보는 눈이 있구먼."
			],
			"body": [
				"콤보가 길어지니 나도 모르게 이문을 셌지 뭔가.",
				"연습에 들인 돈은 안 아깝지. 실력이 남잖나.",
				"어디, 한 곡으로 여기 손님들 발 좀 붙잡아 보게."
			],
			"greet": [
				"내가 상인 조합장일세. 오늘 조건은 하나야. 딱 한 곡, 실수 없이 쳐 주게.",
				"잘 왔네. 서로 시간 아깝지 않게 해 보세."
			],
		},
	},
}


static func has_actor(char_id: String) -> bool:
	return STORY_CAST.has(char_id) or scan_custom_models().has(char_id)


static func has_genuine_live2d(char_id: String) -> bool:
	## True ONLY for characters with a genuine decomposed Live2D rig (remilia, luna)
	## or a user-provided custom Cubism .moc3 model. Pixel-only story characters return false.
	if char_id.is_empty():
		return false
	if scan_custom_models().has(char_id):
		return true
	var manifest_path := "res://assets/live2d/rigs/%s/rig.userdata3.json" % char_id
	return ResourceLoader.exists(manifest_path) or FileAccess.file_exists(manifest_path)


static func list_cubism_ids() -> Array:
	return []


static func list_story_ids() -> Array:
	return STORY_CAST.keys()


static func list_all_ids() -> Array:
	var result: Array = []
	for cid in STORY_CAST.keys():
		result.append(cid)
	var custom := scan_custom_models()
	for cid in custom.keys():
		if not result.has(cid):
			result.append(cid)
	return result


static func scan_custom_models() -> Dictionary:
	var found := {}
	var roots: Array[String] = ["res://assets/live2d/custom", "user://live2d"]
	for root in roots:
		var dir := DirAccess.open(root)
		if dir == null:
			continue
		dir.list_dir_begin()
		var sub := dir.get_next()
		while sub != "":
			if dir.current_is_dir() and not sub.begins_with("."):
				var folder: String = root.path_join(sub)
				var model_path := _find_model3_in_dir(folder)
				if model_path != "":
					found[sub] = model_path
			sub = dir.get_next()
		dir.list_dir_end()
	return found


static func _find_model3_in_dir(folder: String) -> String:
	var sub_dir := DirAccess.open(folder)
	if sub_dir == null:
		return ""
	var result := ""
	sub_dir.list_dir_begin()
	var fname := sub_dir.get_next()
	while fname != "":
		if not sub_dir.current_is_dir() and fname.ends_with(".model3.json"):
			result = folder.path_join(fname)
			break
		fname = sub_dir.get_next()
	sub_dir.list_dir_end()
	return result


static func resolve_rig_texture(char_id: String) -> String:
	var candidates := [
		"res://assets/live2d/rigs/%s.png" % char_id,
		"res://assets/battle_sprites/%s.png" % char_id,
		"res://assets/portraits/%s.png" % char_id,
	]
	for path in candidates:
		if ResourceLoader.exists(path) or FileAccess.file_exists(path):
			return path
	return ""


static func _build_custom_entry(char_id: String, model3_path: String, base_meta: Dictionary = {}) -> Dictionary:
	var entry := base_meta.duplicate(true)
	entry["id"] = char_id
	entry["name"] = base_meta.get("name", "%s (Custom Live2D)" % char_id)
	entry["title"] = base_meta.get("title", "커스텀 Live2D 모델")
	entry["accent_color"] = base_meta.get("accent_color", Color(0.95, 0.65, 0.85))
	entry["default_height"] = base_meta.get("default_height", 540.0)
	entry["model3"] = model3_path
	entry["mode"] = "cubism"
	entry["is_custom"] = true
	if not entry.has("expression_map"):
		entry["expression_map"] = {}
	if not entry.has("motion_map"):
		entry["motion_map"] = {"idle": ["Idle", 0], "tap": ["TapBody", 0]}
	if not entry.has("reactions"):
		entry["reactions"] = {
			"head": ["커스텀 모델 반응! 반가워요!"],
			"body": ["리듬에 맞춰 움직일 준비 완료!"],
			"greet": ["커스텀 Live2D 모델로 인사드려요!"],
		}
	return entry


static func resolve_entry(char_id: String, _cast_mode: int = 0, custom_map: Dictionary = {}) -> Dictionary:
	## Resolves the rendering configuration for `char_id`.
	## Prefers an explicit user-provided custom .moc3 if present, otherwise uses the story rig/sprite.
	var discovered := scan_custom_models()
	var merged_custom := discovered.duplicate()
	for k in custom_map.keys():
		var val = str(custom_map[k])
		if val != "" and (FileAccess.file_exists(val) or ResourceLoader.exists(val)):
			merged_custom[str(k)] = val

	# 1. Explicit custom .moc3 always wins for matching id.
	if merged_custom.has(char_id):
		var base := {}
		if STORY_CAST.has(char_id):
			base = STORY_CAST[char_id]
		return _build_custom_entry(char_id, str(merged_custom[char_id]), base)

	# 2. Story cast member.
	if STORY_CAST.has(char_id):
		var s_entry: Dictionary = STORY_CAST[char_id].duplicate(true)
		s_entry["mode"] = "rig"
		s_entry["rig_texture"] = resolve_rig_texture(char_id)
		s_entry["default_height"] = 540.0
		s_entry["is_custom"] = false
		return s_entry

	# 3. Unknown character fallback: try rig/battle/portrait texture.
	var tex_path := resolve_rig_texture(char_id)
	return {
		"id": char_id,
		"name": char_id,
		"title": "",
		"accent_color": Color(0.85, 0.45, 0.65),
		"rig_texture": tex_path,
		"default_height": 540.0,
		"mode": "rig",
		"is_custom": false,
		"reactions": {
			"head": ["반가워요!"],
			"body": ["오늘도 힘내세요!"],
			"greet": ["안녕하세요!"],
		},
	}
