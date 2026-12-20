@icon("res://addons/gal_talk/asset/icon/icon_role.png")
class_name ScaleCharacterContent extends EffectContent

## 内容关联的角色槽位（仅 Left / Right 生效）。
@export var slot: GalSlot.Slot = GalSlot.Slot.Auto
## 相对角色 display_scale 的倍数。
@export_range(0.1, 5.0, 0.05) var multiplier := 1.1
## 动画时长（秒）。
@export_range(0.0, 5.0, 0.05) var duration := 0.3
## 动画结束后是否阻塞播放。
@export var blocking := true


func apply(scene: GalScene, instant: bool) -> bool:
	if not GalSlot.is_side_slot(slot) or not scene.characters.has(slot):
		return false
	var node: GalCharacterNode = scene.characters[slot]
	if not is_instance_valid(node) or node.res == null:
		return false
	scene.effect_set_slot_scale(slot, multiplier)
	var base := node.res.display_scale
	if base <= 0.0:
		base = 0.01
	var target := Vector2.ONE * base * multiplier
	scene.effect_kill_tween(StringName("scale_%d" % slot))
	if instant or duration <= 0.0:
		node.scale = target
		return false
	var tween := node.create_tween()
	tween.tween_property(node, "scale", target, duration)
	scene.effect_set_tween(StringName("scale_%d" % slot), tween)
	if blocking:
		return scene.effect_wait(duration, false)
	return false
