extends CanvasLayer
## 화면 전환용 페이드.

var _rect := ColorRect.new()


func _ready() -> void:
	layer = 100
	_rect.color = Color(0, 0, 0, 0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)


func fade_out(duration: float = 0.35) -> void:
	await _fade_to(1.0, duration)


func fade_in(duration: float = 0.35) -> void:
	await _fade_to(0.0, duration)


func _fade_to(alpha: float, duration: float) -> void:
	var tween := create_tween()
	tween.tween_property(_rect, "color:a", alpha, duration)
	await tween.finished
