extends Node
## Live2D Cubism 5 SDK + GDCubism v0.10.0 + Live2DActor + Cutscene + UI/GameState verifier.

const ACTOR_SCENE := preload("res://scenes/live2d/live2d_actor.tscn")
const CUTSCENES_DATA := preload("res://data/cutscenes.gd")

const BUNDLED_MODELS := [
	{"id": "mao", "path": "res://assets/live2d/cubism/Mao/Mao.model3.json"},
	{"id": "hiyori", "path": "res://assets/live2d/cubism/Hiyori/Hiyori.model3.json"},
	{"id": "natori", "path": "res://assets/live2d/cubism/Natori/Natori.model3.json"},
	{"id": "rice", "path": "res://assets/live2d/cubism/Rice/Rice.model3.json"},
]

const STORY_CAST := ["remilia", "lion", "luna", "champ", "icedj", "keeper", "noodle_master"]

const SMOKE_SCENES := [
	"res://scenes/live2d/cutscene_player.tscn",
	"res://scenes/live2d/live2d_studio.tscn",
	"res://scenes/live2d/live2d_rhythm_show.tscn",
	"res://scenes/title/title.tscn",
	"res://scenes/menu/menu.tscn",
	"res://scenes/ending/credits.tscn",
]

const EFFECT_CLASSES := [
	"GDCubismEffectBreath",
	"GDCubismEffectEyeBlink",
	"GDCubismEffectTargetPoint",
	"GDCubismEffectHitArea",
	"GDCubismEffectCustom",
]

var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _ready() -> void:
	await get_tree().process_frame

	# Snapshot user://settings.cfg so we can restore it cleanly if anything mutates it.
	var settings_path := "user://settings.cfg"
	var had_settings := FileAccess.file_exists(settings_path)
	var orig_settings_bytes := FileAccess.get_file_as_bytes(settings_path) if had_settings else PackedByteArray()
	var orig_cast_mode := GameState.live2d_cast_mode
	var orig_dialogue_bust := GameState.live2d_dialogue_bust
	var orig_battle_cutin := GameState.live2d_battle_cutin
	var orig_title_model := GameState.live2d_title_model
	var orig_custom_map := GameState.live2d_custom_map.duplicate(true)
	var orig_auto_cutscene := Cutscene.auto_advance
	var orig_auto_dialogue := Dialogue.auto_advance

	_test_classdb_registration()
	await _test_bundled_cubism_models()
	await _test_live2d_actor_modes()
	await _test_cutscenes_auto_advance()
	await _test_scenes_smoke()
	await _test_gamestate_helpers()

	# Restore runtime state & settings file.
	Cutscene.auto_advance = orig_auto_cutscene
	Dialogue.auto_advance = orig_auto_dialogue
	GameState.live2d_cast_mode = orig_cast_mode
	GameState.live2d_dialogue_bust = orig_dialogue_bust
	GameState.live2d_battle_cutin = orig_battle_cutin
	GameState.live2d_title_model = orig_title_model
	GameState.live2d_custom_map = orig_custom_map
	if had_settings:
		var wf := FileAccess.open(settings_path, FileAccess.WRITE)
		if wf != null:
			wf.store_buffer(orig_settings_bytes)
			wf.close()
	elif FileAccess.file_exists(settings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))

	Game.stop_bgm()
	OS.delay_msec(120)
	await get_tree().process_frame
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails else 0)


func _test_classdb_registration() -> void:
	check(ClassDB.class_exists("GDCubismUserModel"), "ClassDB has GDCubismUserModel")
	for cls in EFFECT_CLASSES:
		check(ClassDB.class_exists(cls), "ClassDB has " + cls)


func _test_bundled_cubism_models() -> void:
	for entry in BUNDLED_MODELS:
		var id: String = entry["id"]
		var path: String = entry["path"]
		var model: Node = ClassDB.instantiate("GDCubismUserModel")
		if model == null:
			check(false, "instantiate GDCubismUserModel for " + id)
			continue
		add_child(model)
		model.set("assets", path)
		await get_tree().process_frame
		await get_tree().process_frame

		var canvas_info: Dictionary = model.call("get_canvas_info")
		check(not canvas_info.is_empty(), "model %s loaded (canvas_info non-empty)" % id)

		var ver = model.call("csm_get_version")
		var ver_ok: bool = typeof(ver) == TYPE_DICTIONARY and not ver.is_empty() and int(ver.get("major", -1)) == 5
		check(ver_ok, "model %s csm_get_version major==5 (%s)" % [id, str(ver)])

		var params: Array = model.call("get_parameters")
		check(params.size() > 0, "model %s has parameters (%d)" % [id, params.size()])

		# Motions & expressions must be callable without error.
		var motions: Dictionary = model.call("get_motions")
		var exprs: Array = model.call("get_expressions")
		var calls_ok := true
		if not motions.is_empty():
			var grp: String = str(motions.keys()[0])
			var cnt := int(motions[grp])
			if cnt > 0:
				var mh = model.call("start_motion", grp, 0, 2)
				calls_ok = calls_ok and (mh != null)
		if not exprs.is_empty():
			model.call("start_expression", str(exprs[0]))
			if model.has_method("stop_expression"):
				model.call("stop_expression")
		check(calls_ok, "model %s motions(%d)/expressions(%d) callable" % [id, motions.size(), exprs.size()])

		model.queue_free()
		await get_tree().process_frame


func _exercise_actor_api(actor: Node, label: String) -> void:
	actor.call("set_expression", "smile")
	actor.call("set_expression", "angry")
	actor.call("set_expression", "normal")
	actor.call("play_motion", "idle", false)
	actor.call("play_motion", "cheer", false)
	actor.call("set_lip_sync", 0.65)
	actor.call("set_lip_sync", 0.0)
	actor.call("set_look_target", Vector2(0.4, -0.25))
	actor.call("pulse_beat", 0.8, 0)
	actor.call("pulse_beat", 0.6, 1)
	actor.call("react_hit", false)
	actor.call("react_hit", true)
	var tap_res: Dictionary = actor.call("trigger_tap", Vector2(0, -400))
	var tap_ok := tap_res.has("zone") and tap_res.has("line") and tap_res.has("xp")
	actor.call("set_speaking", true)
	actor.call("set_speaking", false)

	var exprs: Array = actor.call("get_expressions_list")
	var motions: Array = actor.call("get_motions_list")
	var snap: Dictionary = actor.call("get_parameters_snapshot")
	var override_ok := true
	if not snap.is_empty():
		var first_pid: String = str(snap.keys()[0])
		actor.call("set_parameter_override", first_pid, 0.5)
		actor.call("clear_parameter_overrides")
	else:
		override_ok = false

	check(tap_ok and exprs is Array and motions is Array and override_ok, "%s API surface & overrides (exprs=%d motions=%d params=%d)" % [label, exprs.size(), motions.size(), snap.size()])


func _test_live2d_actor_modes() -> void:
	for char_id in STORY_CAST:
		# Mode 0: Hybrid Rig
		var a0: Node = ACTOR_SCENE.instantiate()
		add_child(a0)
		var ok0 := bool(a0.call("setup_character", char_id, "", 540.0, 0))
		await get_tree().process_frame
		check(ok0 and not bool(a0.call("is_cubism_native")), "Live2DActor mode=0 (Hybrid Rig) %s init" % char_id)
		_exercise_actor_api(a0, "actor[mode=0,%s]" % char_id)
		a0.queue_free()
		await get_tree().process_frame

		# Mode 1: Forced Cubism Native
		var a1: Node = ACTOR_SCENE.instantiate()
		add_child(a1)
		var ok1 := bool(a1.call("setup_character", char_id, "", 540.0, 1))
		await get_tree().process_frame
		await get_tree().process_frame
		check(ok1 and bool(a1.call("is_cubism_native")), "Live2DActor mode=1 (Cubism Native) %s init" % char_id)
		_exercise_actor_api(a1, "actor[mode=1,%s]" % char_id)
		a1.queue_free()
		await get_tree().process_frame


func _test_cutscenes_auto_advance() -> void:
	GameState.reset()
	var ids: Array = CUTSCENES_DATA.list_ids()
	check(ids.size() == 11, "Cutscenes.list_ids() count == 11 (got %d)" % ids.size())
	Cutscene.auto_advance = true
	for id in ids:
		var cid := str(id)
		await Cutscene.play(cid)
		check(cid in GameState.cutscenes_seen and GameState.has_seen_cutscene(cid), "Cutscene.play(%s) recorded in GameState.cutscenes_seen" % cid)
	Cutscene.auto_advance = false


func _test_scenes_smoke() -> void:
	for path in SMOKE_SCENES:
		var packed := load(path) as PackedScene
		if packed == null:
			check(false, "load scene " + path)
			continue
		var inst := packed.instantiate()
		if inst == null:
			check(false, "instantiate scene " + path)
			continue
		add_child(inst)
		await get_tree().process_frame
		await get_tree().process_frame
		check(is_instance_valid(inst), "scene smoke instantiate/process: " + path)
		inst.queue_free()
		await get_tree().process_frame


func _test_gamestate_helpers() -> void:
	GameState.reset()
	check(GameState.cutscenes_seen.is_empty(), "GameState.reset() clears cutscenes_seen")
	check(GameState.live2d_bonds.is_empty(), "GameState.reset() clears live2d_bonds")

	var b0 := GameState.get_bond("mao")
	check(int(b0["level"]) == 1 and int(b0["xp"]) == 0 and int(b0["next_xp"]) == 100, "get_bond initial Lv.1 0/100")

	var r1 := GameState.add_bond_xp("mao", 40)
	check(int(r1["level"]) == 1 and int(r1["xp"]) == 40 and not bool(r1["leveled_up"]), "add_bond_xp(+40) no level-up")

	var r2 := GameState.add_bond_xp("mao", 80)
	check(int(r2["level"]) == 2 and int(r2["xp"]) == 20 and int(r2["next_xp"]) == 200 and bool(r2["leveled_up"]), "add_bond_xp(+80) levels up to Lv.2 20/200")

	var b_after := GameState.get_bond("mao")
	check(int(b_after["level"]) == 2 and int(b_after["xp"]) == 20, "get_bond persists after add_bond_xp")

	check(not GameState.has_seen_cutscene("test_cs"), "has_seen_cutscene false initially")
	GameState.mark_cutscene_seen("test_cs")
	GameState.mark_cutscene_seen("test_cs")
	check(GameState.has_seen_cutscene("test_cs") and GameState.cutscenes_seen.count("test_cs") == 1, "mark_cutscene_seen deduplicates")

	GameState.reset()
	check(not GameState.has_seen_cutscene("test_cs") and int(GameState.get_bond("mao")["level"]) == 1, "GameState.reset() restores clean state")
