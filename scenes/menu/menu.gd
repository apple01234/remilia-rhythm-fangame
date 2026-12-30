extends CanvasLayer
## 필드 메뉴 (X): 상태, 옵션 장착, 스킨 장착, 수집 도감, 아이템, 설정, 저장, 타이틀로

signal closed

const Requests := preload("res://data/song_requests.gd")
const SETTINGS := preload("res://scenes/settings/settings.tscn")
const TUTORIAL := preload("res://scenes/tutorial/tutorial.tscn")
const PAGES := ["상태", "옵션 장착", "스킨 장착", "수집 도감", "아이템", "튜토리얼", "설정", "저장", "타이틀로", "닫기"]

var _menu: ItemList
var _sub: ItemList
var _detail: Label
var _page := ""
var _busy := false
var _ready_done := false
var _skin_entries: Array = []


func _ready() -> void:
	var left := Ui.make_panel(self, Rect2(40, 40, 300, 640), "래더 수첩")
	_menu = Ui.item_list(PAGES)
	left.add_child(_menu)
	left.add_child(Ui.hint_bar([
		["interact", "선택", "Z"],
		["cancel", "닫기", "X"],
	], 15, ArcadeTheme.INK_MUTED))
	var right := Ui.make_panel(self, Rect2(360, 40, 880, 640), "")
	_sub = Ui.item_list([])
	_sub.custom_minimum_size = Vector2(0, 300)
	right.add_child(_sub)
	_detail = Ui.label("", 20)
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_detail)
	_sub.item_selected.connect(func(_i):
		if _ready_done:
			Game.play_sfx("cursor", -4.0)
		_update_detail()
	)
	_menu.item_selected.connect(func(_i):
		if _ready_done:
			Game.play_sfx("cursor", -4.0)
		_preview()
	)
	_menu.grab_focus()
	_preview()
	_ready_done = true


func _preview() -> void:
	_page = PAGES[_menu.get_selected_items()[0]]
	_sub.clear()
	_skin_entries.clear()
	_detail.text = ""
	var show_list := _page in ["옵션 장착", "스킨 장착", "아이템"]
	_sub.visible = show_list
	match _page:
		"상태":
			_detail.text = _status_text()
		"옵션 장착":
			for id in GameState.options_owned:
				_sub.add_item(("[장착] " if id in GameState.options_equipped else "       ") + Options.name_of(id))
			if GameState.options_owned.is_empty():
				_sub.visible = false
				_detail.text = "가진 옵션이 없어요. 사돌 마을 룰렛 상점에서 뽑아 보세요."
		"스킨 장착":
			for id in Skins.CHAR_SKINS:
				if id in GameState.skins_owned:
					var eq: bool = id == GameState.equipped_char_skin
					_skin_entries.append({"id": id, "is_note": false})
					_sub.add_item(("[장착] " if eq else "       ") + "[캐릭터] " + Skins.name_of(id))
			for id in Skins.NOTE_SKINS:
				if id in GameState.skins_owned:
					var eq: bool = id == GameState.equipped_note_skin
					_skin_entries.append({"id": id, "is_note": true})
					_sub.add_item(("[장착] " if eq else "       ") + "[노트] " + Skins.name_of(id))
		"수집 도감":
			_detail.text = _collection_text()
		"아이템":
			for id in GameState.items:
				_sub.add_item("%s  x%d" % [Items.name_of(id), GameState.items[id]])
			if GameState.items.is_empty():
				_sub.visible = false
				_detail.text = "가진 아이템이 없어요."
		"튜토리얼":
			_detail.text = "4K 키 배치, 일반 노트, 롱노트, 승패 규칙, 기믹 예고까지 직접 치면서 연습합니다."
		"설정":
			_detail.text = "키 배치, 오디오 버퍼, 배속, 싱크 보정, 화면 효과를 바꿉니다."
		"저장":
			_detail.text = "지금 위치에서 저장해요.\n\n" + GameState.save_summary()
		"타이틀로":
			_detail.text = "저장하지 않은 진행은 사라져요."
		"닫기":
			_detail.text = "필드로 돌아가요.  [X]"
	if _sub.visible and _sub.item_count > 0:
		_sub.select(0)
		_update_detail()


func _update_detail() -> void:
	var sel := _sub.get_selected_items()
	if sel.is_empty():
		return
	if _page == "옵션 장착":
		var id: String = GameState.options_owned[sel[0]]
		_detail.text = "%s\n%s\n\n장착 %d/%d  [Z] 끼우기/빼기" % [Options.name_of(id), Options.ALL[id]["desc"], GameState.options_equipped.size(), GameState.MAX_EQUIPPED]
	elif _page == "스킨 장착" and sel[0] < _skin_entries.size():
		var e: Dictionary = _skin_entries[sel[0]]
		var info := Skins.note_info(e["id"]) if e["is_note"] else Skins.char_info(e["id"])
		_detail.text = "%s\n%s\n\n[Z] 장착하기   (각 마을 상점에서 새 스킨 구매 가능)" % [info["name"], info["desc"]]
	elif _page == "아이템":
		_detail.text = Items.desc_of(GameState.items.keys()[sel[0]])


func _status_text() -> String:
	var full := 0
	var won := 0
	var total := 0
	for id in Battles.ALL:
		if Battles.ALL[id].get("forced_loss", false):
			continue
		total += 1
		if GameState.won(id):
			won += 1
			if GameState.medal(id) >= 4:
				full += 1
	var card := ""
	if not GameState.varchive.is_empty():
		card = "\nV-ARCHIVE 4B: %s / %s" % [GameState.varchive.get("tier", "-"), GameState.varchive.get("dj_class", "-")]
	var eq := []
	for o in GameState.options_equipped:
		eq.append(Options.name_of(o))
	return "%s\n\n목표: %s\n\n래더 티어: %s\n포인트: %d P\n스토리 승부: %d / %d판 승리  ·  풀콤보 이상 %d곡\n캐릭터 스킨: %s\n노트 스킨: %s\n장착 옵션: %s\n플레이 시간: %s%s" % [
		GameState.player_name(), World.objective(), GameState.tier_name(), GameState.points, won, total, full,
		Skins.name_of(GameState.equipped_char_skin), Skins.name_of(GameState.equipped_note_skin),
		", ".join(eq) if not eq.is_empty() else "없음", GameState.format_time(GameState.playtime), card]


func _cub_hint() -> String:
	var hint := "전부 귀가 완료"
	for id in MapScript.CUBS:
		if not GameState.flag("cub_" + id):
			hint = "다음 단서  ·  " + MapScript.CUBS[id]
			break
	if MapScript.cubs_found() > GameState.get_var("cubs_rewarded"):
		hint += "    사돌이네 집에서 보상 받기"
	return hint


func _mail_hint() -> String:
	if GameState.flag("mail_reward"):
		return "감사의 표시 획득"
	if not GameState.flag("mail_got"):
		return "사돌 마을 우체부 만나기"
	for id in MapScript.MAIL:
		if not GameState.flag("mail_" + id):
			return MapScript.MAIL[id] + "  ·  " + Cast.name_of(id)
	return "우체부에게 보상 받기"


func _collection_text() -> String:
	var encore := "도전 가능" if Requests.unlocked("b01") else "잠김"
	if Requests.stars("b01") > 0:
		encore = "완료"
	var fish_species := [
		["carp", "은빛 잉어"],
		["goldfish", "황금 붕어"],
		["trout", "네온 송어"],
		["catfish", "수정 메기"],
		["tuna", "사돌 참치"],
		["scarlet_fish", "전설의 스칼렛 피쉬"],
	]
	var caught_types := 0
	var fish_lines := PackedStringArray()
	for f in fish_species:
		var cnt: int = int(GameState.fish_log.get(f[0], 0))
		if cnt > 0:
			caught_types += 1
			fish_lines.append("  • %s  (%d마리)" % [f[1], cnt])
		else:
			fish_lines.append("  • ???  (미발견)")
	return "■ 탐험 & 수집 기록\n\n" \
		+ "사돌 마을 방송 게시판  ·  신청곡 %d / 12곡  ·  앵콜 %s\n" % [Requests.cleared(), encore] \
		+ "아기 사자 찾기: %d / %d마리    %s\n" % [MapScript.cubs_found(), MapScript.CUBS.size(), _cub_hint()] \
		+ "우편 배달: %d / %d통    %s\n" % [MapScript.mail_done(), MapScript.MAIL.size(), _mail_hint()] \
		+ "보유 스킨: %d / %d종\n" % [GameState.skins_owned.size(), Skins.CHAR_SKINS.size() + Skins.NOTE_SKINS.size()] \
		+ "별똥별 코인 대시 최고 기록: %d 코인\n\n" % GameState.get_var("dodge_best") \
		+ "■ 낚시 도감 (%d / %d종)\n%s" % [caught_types, fish_species.size(), "\n".join(fish_lines)]


func _input(event: InputEvent) -> void:
	if _busy or event.is_echo():
		return
	var in_sub := _sub.has_focus()
	if event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		Game.play_sfx("cancel", -3.0)
		if in_sub:
			_menu.grab_focus()
		else:
			closed.emit()
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		Game.play_sfx("confirm", -3.0)
		if in_sub:
			_use_sub()
		else:
			_open_page()


func _open_page() -> void:
	match _page:
		"옵션 장착", "스킨 장착", "아이템":
			if _sub.visible and _sub.item_count > 0:
				_sub.grab_focus()
		"튜토리얼":
			_busy = true
			var tut := TUTORIAL.instantiate()
			add_child(tut)
			if tut is CanvasLayer:
				Ui.push_layer(tut, 40)
			await tut.closed
			tut.queue_free()
			_busy = false
			_menu.grab_focus()
		"설정":
			_busy = true
			var s := SETTINGS.instantiate()
			add_child(s)
			await s.closed
			s.queue_free()
			_busy = false
			_menu.grab_focus()
		"저장":
			Dialogue.toast("저장했어요." if Game.save() else "저장하지 못했어요.")
			_preview()
		"타이틀로":
			_busy = true
			var i: int = await Dialogue.choose("", "타이틀로 돌아갈까요?", ["돌아가기", "취소"])
			_busy = false
			if i == 0:
				closed.emit()
				Game.to_title()
			else:
				_menu.grab_focus()
		"닫기":
			closed.emit()


func _use_sub() -> void:
	var i: int = _sub.get_selected_items()[0]
	if _page == "옵션 장착":
		var id: String = GameState.options_owned[i]
		if id in GameState.options_equipped:
			GameState.options_equipped.erase(id)
		elif GameState.options_equipped.size() < GameState.MAX_EQUIPPED:
			GameState.options_equipped.append(id)
		else:
			Dialogue.toast("옵션은 %d개까지 낄 수 있어요." % GameState.MAX_EQUIPPED)
	elif _page == "스킨 장착" and i < _skin_entries.size():
		var e: Dictionary = _skin_entries[i]
		GameState.equip_skin(e["id"], e["is_note"])
		Dialogue.toast("[%s] 장착 완료!" % Skins.name_of(e["id"]))
	else:
		return
	_preview()
	_sub.select(i)
	_update_detail()
	_sub.grab_focus()
