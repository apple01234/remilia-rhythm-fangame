extends Node
## Live2D 시네마틱 컷씬 오토로드.
## 사용법:
##   await Cutscene.play("prologue_intro")
##   await Cutscene.play("luna_rival", 1)  # 강제 Cubism .moc3 모드

const CUTSCENES_DATA := preload("res://data/cutscenes.gd")
const PLAYER_SCENE := preload("res://scenes/live2d/cutscene_player.tscn")

var is_playing := false
## 테스트용: true면 컷씬을 즉시 시청 완료 처리하고 1프레임 뒤 반환한다.
var auto_advance := false


func has_cutscene(cutscene_id: String) -> bool:
	return not CUTSCENES_DATA.get_cutscene(cutscene_id).is_empty()


func is_seen(cutscene_id: String) -> bool:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("has_seen_cutscene"):
		return bool(gs.call("has_seen_cutscene", cutscene_id))
	return false


func mark_seen(cutscene_id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("mark_cutscene_seen"):
		gs.call("mark_cutscene_seen", cutscene_id)


func list_ids() -> Array:
	return CUTSCENES_DATA.list_ids()


func play(cutscene_id: String, force_cast_mode := -1) -> void:
	var data: Dictionary = CUTSCENES_DATA.get_cutscene(cutscene_id)
	if data.is_empty():
		push_warning("[Cutscene] Unknown cutscene id: %s" % cutscene_id)
		return

	var dlg := get_node_or_null("/root/Dialogue")
	var dlg_auto := bool(dlg.get("auto_advance")) if dlg != null else false
	if auto_advance or dlg_auto:
		mark_seen(cutscene_id)
		if is_inside_tree():
			await get_tree().process_frame
		return

	await play_data(data, force_cast_mode)


func play_data(data: Dictionary, force_cast_mode := -1) -> void:
	if data.is_empty() or is_playing:
		return
	is_playing = true
	var player := PLAYER_SCENE.instantiate()
	get_tree().root.add_child(player)
	player.call("play_data", data, force_cast_mode)
	await player.finished
	if is_instance_valid(player):
		player.queue_free()
	await get_tree().process_frame
	is_playing = false
