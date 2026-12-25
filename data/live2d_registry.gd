class_name Live2DRegistry
## Registry for native Live2D Cubism 5 (.moc3) models and 2.5D story character rigs.
## Supports dynamic discovery of user/custom models from:
##   - user://live2d/<id>/*.model3.json
##   - res://assets/live2d/custom/<id>/*.model3.json

const CUBISM_MODELS := {
	"mao": {
		"id": "mao",
		"name": "마오 (Live2D 스튜디오 MC)",
		"title": "라이브 스튜디오 마법소녀 MC",
		"role": "studio_mc",
		"model3": "res://assets/live2d/cubism/Mao/Mao.model3.json",
		"accent_color": Color(0.95, 0.42, 0.62),
		"default_height": 540.0,
		"expression_map": {
			"normal": "exp_01",
			"smile": "exp_02",
			"smug": "exp_02",
			"angry": "exp_08",
			"shock": "exp_07",
			"sad": "exp_05",
			"battle": "exp_08",
			"cheer": "exp_04",
			"blush": "exp_06",
		},
		"motion_map": {
			"idle": ["Idle", 0],
			"tap": ["TapBody", 0],
			"greet": ["TapBody", 1],
			"attack": ["TapBody", 3],
			"cheer": ["TapBody", 4],
			"shock": ["TapBody", 5],
		},
		"reactions": {
			"head": [
				"모자 기울어지잖아~ 그래도 응원 고마워!",
				"헤헤, 마법의 리듬 충전 완료!",
				"스튜디오 조명보다 네 손길이 더 눈부시네!"
			],
			"body": [
				"자, 다음 비트에 맞춰서 스타트!",
				"마오의 특제 스테이지 이펙트, 준비됐지?",
				"리듬감이 아주 살아있는걸!"
			],
			"greet": [
				"안녕! Live2D 스튜디오 MC 마오야! 오늘도 완벽한 싱크로 가자!",
				"Cubism 5 풀 리깅 모드로 인사할게! 반가워~"
			],
		},
	},
	"hiyori": {
		"id": "hiyori",
		"name": "히요리 (Live2D 게스트)",
		"title": "상쾌한 리듬 게스트",
		"role": "guest",
		"model3": "res://assets/live2d/cubism/Hiyori/Hiyori.model3.json",
		"accent_color": Color(0.36, 0.78, 0.98),
		"default_height": 540.0,
		"expression_map": {},
		"motion_map": {
			"idle": ["Idle", 0],
			"tap": ["TapBody", 0],
			"greet": ["Idle", 1],
			"attack": ["TapBody", 0],
			"cheer": ["Idle", 2],
			"shock": ["Idle", 3],
		},
		"reactions": {
			"head": [
				"에헤헤, 리본 흐트러진다~",
				"간지러워! 그래도 기분 좋네!",
				"오늘 컨디션 최고인 것 같아!"
			],
			"body": [
				"응! 언제든 같이 연주할 준비 됐어!",
				"이 곡, 정말 들으면 들을수록 신나지 않아?",
				"박자 놓치지 않게 내가 옆에서 응원할게!"
			],
			"greet": [
				"안녕! Live2D 게스트 히요리야! 오늘 무대 같이 즐겨보자!",
				"와아, 여기 무대 진짜 멋지다! 잘 부탁해~"
			],
		},
	},
	"natori": {
		"id": "natori",
		"name": "나토리 (Live2D 집사)",
		"title": "완벽주의 라이브 집사",
		"role": "butler",
		"model3": "res://assets/live2d/cubism/Natori/Natori.model3.json",
		"accent_color": Color(0.68, 0.56, 0.92),
		"default_height": 540.0,
		"expression_map": {
			"normal": "Normal",
			"smile": "Smile",
			"smug": "exp_01",
			"angry": "Angry",
			"shock": "Surprised",
			"sad": "Sad",
			"battle": "exp_02",
			"cheer": "exp_02",
			"blush": "Blushing",
		},
		"motion_map": {
			"idle": ["Idle", 0],
			"tap": ["TapBody", 0],
			"greet": ["TapBody", 1],
			"attack": ["TapBody", 2],
			"cheer": ["TapBody", 3],
			"shock": ["TapBody", 4],
		},
		"reactions": {
			"head": [
				"흠, 안경과 머리 정돈을 흐트러뜨리시는군요.",
				"신뢰의 표현으로 받아들이겠습니다. 고맙습니다.",
				"격려 감사합니다. 최상의 템포로 보답하죠."
			],
			"body": [
				"연주 준비는 언제나 완벽합니다. 지시만 내려주십시오.",
				"정교한 박자 제어야말로 집사의 소양이지요.",
				"홍차 한 잔과 함께 워밍업을 하시겠습니까?"
			],
			"greet": [
				"환영합니다. Live2D 집사 나토리, 완벽한 무대를 보좌하겠습니다.",
				"조율 완료입니다. 언제든 첫 마디를 시작하시지요."
			],
		},
	},
	"rice": {
		"id": "rice",
		"name": "라이스 (Live2D 수호자)",
		"title": "신비로운 리듬의 수호자",
		"role": "guardian",
		"model3": "res://assets/live2d/cubism/Rice/Rice.model3.json",
		"accent_color": Color(0.95, 0.80, 0.42),
		"default_height": 540.0,
		"expression_map": {},
		"motion_map": {
			"idle": ["Idle", 0],
			"tap": ["TapBody", 0],
			"greet": ["TapBody", 1],
			"attack": ["TapBody", 2],
			"cheer": ["TapBody", 1],
			"shock": ["TapBody", 0],
		},
		"reactions": {
			"head": [
				"고요한 박동이 전해지는군요.",
				"응, 수호자의 축복을 나누어 드리지요.",
				"따뜻한 손길이네요. 고마워요."
			],
			"body": [
				"리듬의 흐름이 흐트러지지 않도록 지켜보고 있어요.",
				"자신만의 템포를 믿고 나아가세요.",
				"어둠 속에서도 빛나는 음표가 보입니다."
			],
			"greet": [
				"Live2D 수호자 라이스입니다. 당신의 리듬이 맑게 울리기를.",
				"만나서 반갑습니다. 조용히, 하지만 힘차게 함께하겠습니다."
			],
		},
	},
}

const STORY_CAST := {
	"remilia": {
		"id": "remilia",
		"name": "REMILIA",
		"title": "홍마관의 스트리머 아가씨",
		"accent_color": Color(0.85, 0.18, 0.34),
		"rig_texture": "res://assets/live2d/rigs/remilia.png",
		"cubism_fallback": "mao",
		"reactions": {
			"head": [
				"흥, 프릴 모자 건드리면 가만 안 둔다?",
				"뭐… 잠깐 정도는 쓰다듬게 해줄게.",
				"오늘 방송 텐션 꽤 괜찮잖아!"
			],
			"body": [
				"자, 시청자 여러분! 리듬 배틀 시작한다!",
				"카리스마 넘치는 비트에 맞춰보라고!",
				"완벽한 판정으로 클립 각을 뽑아주겠어!"
			],
			"greet": [
				"후훗, 드디어 왔구나! 오늘 방송의 주인공은 바로 나, REMILIA다!",
				"마이크 체크 완료! 내 리듬을 따라올 수 있을까?"
			],
		},
	},
	"lion": {
		"id": "lion",
		"name": "사돌이",
		"title": "사돌 마을의 파트너 사자",
		"accent_color": Color(0.94, 0.72, 0.24),
		"rig_texture": "res://assets/live2d/rigs/lion.png",
		"cubism_fallback": "natori",
		"reactions": {
			"head": [
				"크르릉~ 갈기 쓰다듬기 좋아! 기분 최고야!",
				"헤헤, 그쪽 손길 진짜 따뜻하다!",
				"더 쓰다듬어 줘도 괜찮은데~"
			],
			"body": [
				"어흥! 다음 무대도 우리가 쓸어버리자!",
				"리듬감이 쑥쑥 올라오는 기분이야!",
				"배고프다… 끝나고 가래떡 먹으러 갈래?"
			],
			"greet": [
				"어흥! 반가워! 오늘도 신나게 리듬 타볼까?",
				"사돌이 출격 준비 완료! 네 박자만 믿고 간다!"
			],
		},
	},
	"cub": {
		"id": "cub",
		"name": "아기 사자",
		"title": "사돌 마을의 귀여운 응원단장",
		"accent_color": Color(1.0, 0.82, 0.40),
		"rig_texture": "res://assets/live2d/rigs/cub.png",
		"cubism_fallback": "hiyori",
		"reactions": {
			"head": [
				"우와~ 기분 좋아!",
				"나도 크면 멋진 리듬 마스터가 될 거야!",
				"에헤헤, 간지러워~"
			],
			"body": [
				"콩콩! 박자에 맞춰서 뛰는 거 재밌어!",
				"형아/누나, 응원할게! 파이팅!",
				"짝짝짝! 지금 진짜 멋있었어!"
			],
			"greet": [
				"어흥~ (작은 소리) 안녕! 같이 놀아줘!",
				"오늘도 멋지게 연주하는 거 구경해도 돼?"
			],
		},
	},
	"luna": {
		"id": "luna",
		"name": "루나",
		"title": "은빛 머리의 라이벌 리듬 게이머",
		"accent_color": Color(0.88, 0.28, 0.40),
		"rig_texture": "res://assets/live2d/rigs/luna.png",
		"cubism_fallback": "hiyori",
		"reactions": {
			"head": [
				"잠깐, 갑자기 머리 만지지 마!",
				"…뭐, 응원은 감사히 받아둘게.",
				"집중력 흐트러뜨리려는 작전이야?"
			],
			"body": [
				"내 풀콤보 기록, 쉽게 넘을 수 있을 것 같아?",
				"다음 곡에선 절대 안 져. 각오해.",
				"실력이 꽤 늘었잖아. 좀 봐줄 만한데?"
			],
			"greet": [
				"왔구나. 오늘이야말로 제대로 승부하자.",
				"타이밍 보정은 끝났어? 시작한다."
			],
		},
	},
	"champ": {
		"id": "champ",
		"name": "트기장 챔피언",
		"title": "사돌 트기장의 무패 챔피언",
		"accent_color": Color(0.32, 0.56, 0.92),
		"rig_texture": "res://assets/live2d/rigs/champ.png",
		"cubism_fallback": "natori",
		"reactions": {
			"head": [
				"하하, 머플러랑 머리 만지는 건 팬서비스인가?",
				"챔피언의 품격을 잃지 않지. 고맙군.",
				"좋은 눈빛이군. 기대하겠어."
			],
			"body": [
				"링 위… 아니, 무대 위에서는 박자가 곧 힘이다!",
				"정확한 판정으로 관객의 함성을 끌어내라!",
				"내 왕좌에 도전하고 싶다면 끝까지 버텨봐라!"
			],
			"greet": [
				"트기장 챔피언이다. 네 리듬이 진짜인지 직접 확인해보지.",
				"준비됐나? 최고의 승부를 만들어보자!"
			],
		},
	},
	"icedj": {
		"id": "icedj",
		"name": "빙결 DJ",
		"title": "얼음 동굴의 쿨한 비트메이커",
		"accent_color": Color(0.32, 0.86, 0.98),
		"rig_texture": "res://assets/live2d/rigs/icedj.png",
		"cubism_fallback": "hiyori",
		"reactions": {
			"head": [
				"헤드셋 건드리면 EQ가 튄다고.",
				"쿨하게 고맙다고 해둘게.",
				"오, 꽤 괜찮은 바이브인데?"
			],
			"body": [
				"볼륨 업. 얼음도 녹일 만큼 뜨거운 비트 가자.",
				"드롭 타이밍 놓치면 그대로 프리징이야.",
				"이 트랙의 BPM, 몸으로 기억해둬."
			],
			"greet": [
				"Yo, 빙결 DJ 인 더 하우스. 플로어 얼릴 준비 됐어?",
				"턴테이블 세팅 완료. 시원하게 한 판 털어보자고."
			],
		},
	},
	"magician": {
		"id": "magician",
		"name": "룰렛 마술사",
		"title": "신출귀몰한 카지노 일루셔니스트",
		"accent_color": Color(0.62, 0.34, 0.90),
		"rig_texture": "res://assets/live2d/rigs/magician.png",
		"cubism_fallback": "rice",
		"reactions": {
			"head": [
				"실크햇 속에선 비둘기 대신 음표가 튀어나올지도?",
				"후후, 마술사의 비밀을 파헤치려는 건가요?",
				"행운의 기운이 느껴지는군요!"
			],
			"body": [
				"자, 다음 카드는 퍼펙트일까요, 미스일까요?",
				"화려한 손기술보다 중요한 건 흔들리지 않는 박자랍니다.",
				"쇼타임은 이제부터 시작입니다!"
			],
			"greet": [
				"환영합니다! 오늘 밤, 마법 같은 리듬 쇼를 보여드리죠.",
				"룰렛이 돌아갑니다. 운명을 박자에 맡겨보세요!"
			],
		},
	},
	"keeper": {
		"id": "keeper",
		"name": "탑 관리자",
		"title": "홍마탑의 냉철한 수호자",
		"accent_color": Color(0.76, 0.22, 0.32),
		"rig_texture": "res://assets/live2d/rigs/keeper.png",
		"cubism_fallback": "natori",
		"reactions": {
			"head": [
				"…무례하군. 하지만 이번만은 눈감아주지.",
				"탑의 질서는 흐트러뜨리지 마라.",
				"이상하게 싫지 않은 기분이군."
			],
			"body": [
				"상층으로 올라갈 자격은 네 리듬으로 증명해라.",
				"정확하고 군더더기 없는 연주. 그것이 내 기준이다.",
				"흔들리지 마라. 정점은 바로 앞이다."
			],
			"greet": [
				"탑 관리자다. 이곳을 지나가려면 내 시험을 통과해야 한다.",
				"오랜만에 볼 만한 도전자가 왔군. 시작하지."
			],
		},
	},
	"noodle_master": {
		"id": "noodle_master",
		"name": "가래떡 장인",
		"title": "쫄깃한 박자의 달인",
		"accent_color": Color(0.95, 0.78, 0.32),
		"rig_texture": "res://assets/live2d/rigs/noodle_master.png",
		"cubism_fallback": "rice",
		"reactions": {
			"head": [
				"허허허! 머리띠 비뚤어지겠구먼!",
				"젊은 친구, 손에 기운이 넘치는구먼!",
				"떡 반죽처럼 찰진 기세야!"
			],
			"body": [
				"떡도 리듬도 힘 빼고 쿵덕쿵덕 쳐야 맛이 사는 법이지!",
				"한 번 꼬인 박자는 숨 한 번 고르고 다시 뽑아내면 돼!",
				"자, 따끈따끈한 가래떡 먹고 힘내게!"
			],
			"greet": [
				"어서 오게! 갓 뽑은 가래떡처럼 쫄깃한 비트 한 판 어때?",
				"장인의 박자 맛을 제대로 보여주지!"
			],
		},
	},
	"foreman": {
		"id": "foreman",
		"name": "광산 반장",
		"title": "황금 광산의 든든한 현장 반장",
		"accent_color": Color(0.95, 0.80, 0.22),
		"rig_texture": "res://assets/live2d/rigs/foreman.png",
		"cubism_fallback": "natori",
		"reactions": {
			"head": [
				"안전모 똑바로 써라! 현장 기본이다!",
				"오, 기합 제대로 들어갔는데?",
				"오늘도 무사고, 풀콤보 가자!"
			],
			"body": [
				"곡괭이질도 박자 맞춰야 두 배로 잘 캐진다!",
				"리듬 탄광의 땀방울은 배신하지 않지!",
				"자, 다음 작업 구간! 집중해!"
			],
			"greet": [
				"광산 반장이다! 안전모 챙겼나? 리듬 작업 시작한다!",
				"쿵쾅쿵쾅! 현장 리듬에 맞춰볼 준비 됐나!"
			],
		},
	},
	"wrecker": {
		"id": "wrecker",
		"name": "렉카 기사",
		"title": "고속도로의 질주 리듬 드라이버",
		"accent_color": Color(0.95, 0.55, 0.14),
		"rig_texture": "res://assets/live2d/rigs/wrecker.png",
		"cubism_fallback": "natori",
		"reactions": {
			"head": [
				"야야, 운전 중… 아니 대기 중에도 모자는 건드리지 마!",
				"좋았어, 액셀 밟을 기분 나네!",
				"기름도 텐션도 만땅이다!"
			],
			"body": [
				"박자 놓친 차는 내가 바로 견인해준다!",
				"기어 올리고, 하이웨이 BPM으로 쏘자!",
				"핸들은 꽉, 판정은 칼같이!"
			],
			"greet": [
				"부릉부릉! 렉카 기사 도착! 어디든 견인해줄게!",
				"안전벨트 맸어? 신나게 달려보자고!"
			],
		},
	},
	"fisher": {
		"id": "fisher",
		"name": "낚시꾼",
		"title": "고요한 호수의 대어 사냥꾼",
		"accent_color": Color(0.32, 0.68, 0.56),
		"rig_texture": "res://assets/live2d/rigs/fisher.png",
		"cubism_fallback": "rice",
		"reactions": {
			"head": [
				"쉬이~ 물고기 도망가겠네.",
				"허허, 성급하게 굴면 대어를 놓친다고.",
				"오늘 물때가 아주 좋아!"
			],
			"body": [
				"입질 오는 타이밍을 기다렸다가… 챈다! 리듬도 똑같지.",
				"잔잔한 물결처럼 호흡을 길게 가져가 봐.",
				"이야, 방금 건 퍼펙트 월척 감인데!"
			],
			"greet": [
				"어서 와. 호수 바람 쐬면서 느긋하게 박자 맞춰볼까?",
				"오늘 대어 한 마리… 아니 대박 스코어 낚아보자고."
			],
		},
	},
	"guild": {
		"id": "guild",
		"name": "상인 조합장",
		"title": "황금 저울의 카리스마 조합장",
		"accent_color": Color(0.84, 0.68, 0.24),
		"rig_texture": "res://assets/live2d/rigs/guild.png",
		"cubism_fallback": "natori",
		"reactions": {
			"head": [
				"허허, 거래 상대를 그렇게 대하는 건 새로운 전략인가?",
				"신용만큼 값진 자산은 없지. 고맙네.",
				"안목이 꽤 뛰어나군."
			],
			"body": [
				"콤보가 쌓일수록 이윤도 배가 되는 법!",
				"가장 확실한 투자는 바로 네 리듬 실력이다.",
				"훌륭한 무대로 모두를 매료시켜 보게."
			],
			"greet": [
				"상인 조합장일세. 오늘의 거래 조건은 '완벽한 연주'네.",
				"반갑네. 가치 있는 시간을 만들어보세나."
			],
		},
	},
}


static func has_actor(char_id: String) -> bool:
	return CUBISM_MODELS.has(char_id) or STORY_CAST.has(char_id) or scan_custom_models().has(char_id)


static func list_cubism_ids() -> Array:
	return CUBISM_MODELS.keys()


static func list_story_ids() -> Array:
	return STORY_CAST.keys()


static func list_all_ids() -> Array:
	var result: Array = []
	for cid in STORY_CAST.keys():
		result.append(cid)
	for cid in CUBISM_MODELS.keys():
		if not result.has(cid):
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


static func resolve_entry(char_id: String, cast_mode: int = 0, custom_map: Dictionary = {}) -> Dictionary:
	## Resolves the rendering configuration for `char_id`.
	## cast_mode:
	##   0 = hybrid (prefers story 2.5D rig unless a custom .moc3 exists for char_id)
	##   1 = force native Cubism .moc3 (uses custom .moc3 if present, else cubism_fallback)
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
		elif CUBISM_MODELS.has(char_id):
			base = CUBISM_MODELS[char_id]
		return _build_custom_entry(char_id, str(merged_custom[char_id]), base)

	# 2. Direct built-in Cubism model id.
	if CUBISM_MODELS.has(char_id):
		var c_entry: Dictionary = CUBISM_MODELS[char_id].duplicate(true)
		c_entry["mode"] = "cubism"
		c_entry["is_custom"] = false
		return c_entry

	# 3. Story cast member.
	if STORY_CAST.has(char_id):
		var s_entry: Dictionary = STORY_CAST[char_id].duplicate(true)
		if cast_mode == 1:
			var fb_id: String = str(s_entry.get("cubism_fallback", "mao"))
			var fb: Dictionary = CUBISM_MODELS.get(fb_id, CUBISM_MODELS["mao"]).duplicate(true)
			fb["story_id"] = char_id
			fb["story_name"] = s_entry.get("name", char_id)
			fb["name"] = s_entry.get("name", fb.get("name", char_id))
			fb["title"] = s_entry.get("title", fb.get("title", ""))
			fb["accent_color"] = s_entry.get("accent_color", fb.get("accent_color", Color.WHITE))
			fb["reactions"] = s_entry.get("reactions", fb.get("reactions", {}))
			fb["mode"] = "cubism"
			fb["cubism_fallback"] = fb_id
			fb["is_custom"] = false
			return fb
		s_entry["mode"] = "rig"
		s_entry["rig_texture"] = resolve_rig_texture(char_id)
		s_entry["default_height"] = 540.0
		s_entry["is_custom"] = false
		return s_entry

	# 4. Unknown character fallback: try rig texture, else Mao native Cubism.
	var tex_path := resolve_rig_texture(char_id)
	if tex_path != "" and cast_mode == 0:
		return {
			"id": char_id,
			"name": char_id,
			"title": "",
			"accent_color": Color(0.85, 0.45, 0.65),
			"rig_texture": tex_path,
			"cubism_fallback": "mao",
			"default_height": 540.0,
			"mode": "rig",
			"is_custom": false,
			"reactions": {
				"head": ["반가워요!"],
				"body": ["오늘도 힘내세요!"],
				"greet": ["안녕하세요!"],
			},
		}

	var fallback: Dictionary = CUBISM_MODELS["mao"].duplicate(true)
	fallback["mode"] = "cubism"
	fallback["is_custom"] = false
	return fallback
