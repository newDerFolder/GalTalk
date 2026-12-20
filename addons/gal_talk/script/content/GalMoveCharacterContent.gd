@icon("res://addons/gal_talk/asset/icon/icon_role.png")
class_name MoveCharacterContent extends EffectContent

## 内容关联的角色槽位（仅 Left / Right 生效）。
@export var slot: GalSlot.Slot = GalSlot.Slot.Auto
## 相对槽位默认位置的偏移。
@export var offset := Vector2(0.0, -40.0)
## 动画时长（秒）。
@export_range(0.0, 5.0, 0.05) var duration := 0.3
## 动画结束后是否阻塞播放。
@export var blocking := true


func apply(scene: GalScene, instant: bool) -> bool:
	if not GalSlot.is_side_slot(slot) or not scene.characters.has(slot):
		return false
	scene.effect_set_slot_offset(slot, offset)
	var node: GalCharacterNode = scene.characters[slot]
	if not is_instance_valid(node):
		return false
	var target := GalSlot.get_pos(slot, scene.effect_layout_area()) + offset
	scene.effect_kill_tween(StringName("move_%d" % slot))
	if instant or duration <= 0.0:
		node.position = target
		return false
	var tween := node.create_tween()
	tween.tween_property(node, "position", target, duration)
	scene.effect_set_tween(StringName("move_%d" % slot), tween)
	if blocking:
		return scene.effect_wait(duration, false)
	return false
