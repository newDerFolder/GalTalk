@icon("res://addons/gal_talk/asset/icon/icon_run.png")
class_name ShakeContent extends EffectContent

## 震动强度（像素）。
@export_range(0.0, 100.0, 0.5) var strength := 8.0
## 持续时间（秒）。
@export_range(0.0, 5.0, 0.05) var duration := 0.35
## 每秒抖动次数。
@export_range(0.0, 60.0, 1.0) var frequency := 25.0


func apply(scene: GalScene, instant: bool) -> bool:
	if instant or duration <= 0.0 or strength <= 0.0:
		return false
	scene.effect_kill_tween(&"shake")
	_restore(scene)
	var base_roles := scene.roles.position
	var base_text := scene.text_panel.position
	scene.effect_set_state(&"shake_bases", {"roles": base_roles, "text": base_text})
	var steps := maxi(1, int(ceil(duration * maxf(frequency, 0.1))))
	var step_time := duration / float(steps)
	var tween := scene.create_tween()
	for i in steps:
		tween.tween_callback(_shake_tick.bind(scene, base_roles, base_text, strength))
		tween.tween_interval(step_time)
	tween.tween_callback(_end_shake.bind(scene, base_roles, base_text))
	scene.effect_set_tween(&"shake", tween)
	return scene.effect_wait(duration, false)


func reset(scene: GalScene) -> void:
	_restore(scene)


func _shake_tick(scene: GalScene, base_roles: Vector2, base_text: Vector2, tick_strength: float) -> void:
	var offset := Vector2(
		randf_range(-tick_strength, tick_strength),
		randf_range(-tick_strength, tick_strength)
	)
	scene.roles.position = base_roles + offset
	scene.text_panel.position = base_text + offset


func _end_shake(scene: GalScene, base_roles: Vector2, base_text: Vector2) -> void:
	scene.roles.position = base_roles
	scene.text_panel.position = base_text
	scene.effect_erase_state(&"shake_bases")


func _restore(scene: GalScene) -> void:
	var bases: Dictionary = scene.effect_get_state(&"shake_bases", {})
	if bases.is_empty():
		return
	scene.roles.position = bases.get("roles", Vector2.ZERO)
	scene.text_panel.position = bases.get("text", Vector2.ZERO)
	scene.effect_erase_state(&"shake_bases")
