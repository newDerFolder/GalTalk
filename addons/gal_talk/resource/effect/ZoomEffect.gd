@icon("res://addons/gal_talk/asset/icon/icon_scence.png")
class_name ZoomEffect extends EffectContent
## 示范特效：以演出区域中心为轴，对整个画面做一次放大 / 缩小冲击。
## 演示如何保存并还原自定义运行时状态（scene.effect_set_state / reset）。

## 相对当前缩放的倍数（> 1 放大，< 1 缩小）。
@export_range(0.1, 3.0, 0.01) var scale_multiplier := 1.08
## 完整往返动画时长（秒）。
@export_range(0.0, 5.0, 0.05) var duration := 0.35
## 动画结束前是否阻塞剧情推进。
@export var blocking := true


func apply(scene: GalScene, instant: bool) -> bool:
	scene.effect_kill_tween(&"zoom")
	_restore(scene)
	if instant or duration <= 0.0 or is_equal_approx(scale_multiplier, 1.0):
		return false
	var base_scale := scene.scale
	var base_pivot := scene.pivot_offset
	scene.effect_set_state(&"zoom_base", {"scale": base_scale, "pivot": base_pivot})
	scene.pivot_offset = scene.effect_layout_area() * 0.5
	var peak := base_scale * scale_multiplier
	var tween := scene.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(scene, "scale", peak, duration * 0.4)
	tween.tween_property(scene, "scale", base_scale, duration * 0.6)
	tween.finished.connect(_restore.bind(scene))
	scene.effect_set_tween(&"zoom", tween)
	if blocking:
		return scene.effect_wait(duration, false)
	return false


func reset(scene: GalScene) -> void:
	_restore(scene)


func _restore(scene: GalScene) -> void:
	var state: Dictionary = scene.effect_get_state(&"zoom_base", {})
	if state.is_empty():
		return
	scene.scale = state.get("scale", Vector2.ONE)
	scene.pivot_offset = state.get("pivot", Vector2.ZERO)
	scene.effect_erase_state(&"zoom_base")
