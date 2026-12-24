extends Node
## 화면 흐름: 타이틀, 맵 이동, 필드 <-> 전투, 메뉴, 이벤트 실행, 필드 BGM.

const TITLE_SCENE := "res://scenes/title/title.tscn"
const MAP_SCENE := preload("res://scenes/field/map.tscn")
const BATTLE_SCENE := preload("res://scenes/battle/battle.tscn")
const MENU_SCENE := preload("res://scenes/menu/menu.tscn")
const START_MAP := ["prologue", "@", Vector2i.UP]

## 이벤트, 전투, 메뉴 중이면 true. 플레이어 이동을 막는다.
var busy := false
## 지금 맵. 타이틀이나 전투 중에는 null일 수 있다.
var field: Field = null
## 테스트용: 전투를 곡 없이 바로 이긴 것으로 처리한다 (강제 패배 전투는 진다)
var debug_auto_win := false

var _in_game := false
var _prev_script: MapScript = null
const SFX_POOL_SIZE := 8

var _bgm := AudioStreamPlayer.new()
var _bgm_id := ""
var _showtime := AudioStreamPlayer.new()
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx := 0
var _sfx_cache: Dictionary = {}


func _ready() -> void:
	add_child(_bgm)
	add_child(_showtime)
	_showtime.stream = preload("res://music/showtime.ogg")
	_showtime.stream.loop = true
	for _i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_pool.append(p)


func _exit_tree() -> void:
	_bgm.stop()
	_bgm.stream = null
	_showtime.stop()
	_showtime.stream = null
	for p in _sfx_pool:
		p.stop()
		p.stream = null
	_sfx_cache.clear()


func _process(delta: float) -> void:
	if _in_game:
		GameState.playtime += delta


## 이벤트 하나를 실행한다. 이미 다른 이벤트가 돌고 있으면 무시한다.
func run_event(event: Callable) -> void:
	if busy or not event.is_valid():
		return
	busy = true
	await event.call()
	busy = false


func new_game() -> void:
	GameState.reset()
	_in_game = true
	busy = true
	await change_map(START_MAP[0], START_MAP[1], START_MAP[2])
	busy = false


func continue_game() -> bool:
	if not GameState.load_game():
		return false
	_in_game = true
	busy = true
	await change_map(GameState.map_id, GameState.cell, GameState.facing)
	busy = false
	return true


func to_title() -> void:
	_in_game = false
	await Transition.fade_out()
	var tree := get_tree()
	if field:
		_prev_script = field.script_obj
	if tree.current_scene:
		tree.current_scene.queue_free()
	field = null
	play_bgm("title")
	tree.change_scene_to_file(TITLE_SCENE)
	await tree.process_frame
	await Transition.fade_in()


## to: 칸(Vector2i) 또는 그 맵 레이아웃의 표시 문자(String)
func change_map(id: String, to: Variant, facing := Vector2i.DOWN) -> void:
	await Transition.fade_out(0.25)
	var tree := get_tree()
	var old := tree.current_scene
	if old:
		# 맵 이동을 부른 이벤트 함수가 끝까지 돌 수 있도록 이전 맵 스크립트를 잡아 둔다
		_prev_script = old.script_obj if old is Field else null
		tree.root.remove_child(old)
		old.queue_free()
	var f: Field = MAP_SCENE.instantiate()
	f.map_id = id
	f.spawn = to
	f.spawn_facing = facing
	tree.root.add_child(f)
	tree.current_scene = f
	field = f
	GameState.map_id = id
	GameState.cell = f.spawn_cell
	GameState.facing = facing
	play_bgm(f.script_obj.bgm())
	await Transition.fade_in(0.25)
	var title := f.script_obj.title()
	if title != "":
		Dialogue.toast(title, 1.6)
	await f.script_obj.on_enter()


## 지금 위치를 세이브 데이터에 적고 저장한다
func save() -> bool:
	if field:
		GameState.map_id = field.map_id
		GameState.cell = Field.pos_to_cell(field.player.position)
		GameState.facing = field.player.facing
	return GameState.save_game()


func open_menu() -> void:
	run_event(func():
		var menu := MENU_SCENE.instantiate()
		get_tree().root.add_child(menu)
		if menu is CanvasLayer:
			Ui.push_layer(menu)
		await menu.closed
		menu.queue_free()
	)


## what: 스토리 전투 id("b03") 또는 자유곡 정의 딕셔너리. 반환값: "win" 또는 "lose"
func start_battle(what) -> String:
	var def: Dictionary = Battles.get_def(what) if what is String else what
	if debug_auto_win:
		await get_tree().process_frame
		if def.get("forced_loss", false):
			return "lose"
		record_win(def, 95.0)
		return "win"
	stop_bgm()
	var tree := get_tree()
	await Transition.fade_out()
	var current := tree.current_scene
	tree.root.remove_child(current)
	var result := "retry"
	while result == "retry":
		var battle := BATTLE_SCENE.instantiate()
		battle.setup(def)
		tree.root.add_child(battle)
		tree.current_scene = battle
		await Transition.fade_in()
		result = await battle.finished
		await Transition.fade_out()
		battle.queue_free()
	tree.root.add_child(current)
	tree.current_scene = current
	if field:
		play_bgm(field.script_obj.bgm())
	await Transition.fade_in()
	return result


## 스토리 전투 승리 기록과 포인트. 얻은 포인트를 돌려준다
func record_win(def: Dictionary, accuracy: float) -> int:
	if not def.has("id"):
		return 0 # 자유곡
	var id: String = def["id"]
	var mult := 1.0
	for o in GameState.options_equipped:
		mult *= Options.ALL.get(o, {}).get("mult", 1.0)
	var first := not GameState.records.has(id)
	GameState.records[id] = maxf(GameState.records.get(id, 0.0), accuracy)
	var pts := int(round(def.get("points", 0) * mult * (1.0 if first else 0.3)))
	GameState.points += pts
	return pts


## 필드 음악의 재생 위치를 유지하고, 같은 화자가 이어서 말할 때는 곡을 계속 재생한다.
func set_showtime(active: bool) -> void:
	if active == _showtime.playing:
		return
	if active:
		_bgm.stream_paused = true
		_showtime.play()
	else:
		_showtime.stop()
		_bgm.stream_paused = false


## 싱크 보정과 무음 챌린지에서는 화면을 닫을 때까지 반주를 멈춘다.
func pause_music_for(screen: Node) -> void:
	_bgm.stream_paused = true
	screen.tree_exiting.connect(func(): _bgm.stream_paused = false, CONNECT_ONE_SHOT)


func play_bgm(id: String) -> void:
	set_showtime(false)
	if id == _bgm_id:
		return
	_bgm_id = id
	_bgm.stop()
	for ext in ["ogg", "mp3", "wav"]:
		var path := "res://music/%s.%s" % [id, ext]
		if ResourceLoader.exists(path):
			var stream: AudioStream = load(path)
			if "loop" in stream:
				stream.loop = true
			_bgm.stream = stream
			_bgm.play()
			return


func stop_bgm() -> void:
	set_showtime(false)
	_bgm_id = ""
	_bgm.stop()


## 효과음 재생 (res://assets/sfx/<id>.wav 또는 .ogg). 파일이 없으면 조용히 무시한다.
func play_sfx(id: String, volume_db := 0.0, pitch := 1.0) -> void:
	if id == "" or _sfx_pool.is_empty():
		return
	var stream: AudioStream = null
	if _sfx_cache.has(id):
		stream = _sfx_cache[id]
	else:
		for ext in ["wav", "ogg"]:
			var path := "res://assets/sfx/%s.%s" % [id, ext]
			if ResourceLoader.exists(path):
				stream = load(path)
				break
		_sfx_cache[id] = stream
	if stream == null:
		return
	var player: AudioStreamPlayer = null
	for p in _sfx_pool:
		if not p.playing:
			player = p
			break
	if player == null:
		player = _sfx_pool[_sfx_idx]
		_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()
