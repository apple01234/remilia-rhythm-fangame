extends Node
## 필드 <-> 전투 화면 전환을 담당한다.
## 필드 씬은 지우지 않고 트리에서 떼어 두었다가 전투가 끝나면 다시 붙인다.
## 그래서 플레이어 위치, NPC 상태가 그대로 유지된다.

const BATTLE_SCENE := preload("res://scenes/battle/battle.tscn")

## 전투나 이벤트 진행 중이면 true. 플레이어 이동을 막는다.
var busy := false


## enemy: {"name", "max_hp", "attack", "chart_path", "color"}
## 반환값: "win" 또는 "lose"
func start_battle(enemy: Dictionary) -> String:
	busy = true
	var tree := get_tree()
	await Transition.fade_out()

	var field := tree.current_scene
	tree.root.remove_child(field)
	var battle := BATTLE_SCENE.instantiate()
	battle.setup(enemy)
	tree.root.add_child(battle)
	tree.current_scene = battle
	await Transition.fade_in()

	var result: String = await battle.finished

	await Transition.fade_out()
	battle.queue_free()
	tree.root.add_child(field)
	tree.current_scene = field
	await Transition.fade_in()
	busy = false
	return result
