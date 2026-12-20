class_name GalCharacterNode extends Sprite2D

## 当前立绘数据。
@export var res: GalCharacter
## 当前所在槽位。
@export var slot: GalSlot.Slot = GalSlot.Slot.No
## 右侧槽位是否自动水平翻转。
@export var auto_flip_right := true


func _init(character: GalCharacter = null) -> void:
	res = character


func _ready() -> void:
	_apply()


## 配置立绘。可以在 add_child() 之前调用。
func setup(character: GalCharacter, slot_value: GalSlot.Slot, flip_right: bool = true) -> void:
	res = character
	slot = slot_value
	auto_flip_right = flip_right
	_apply()


## 说话人高亮：使用 self_modulate，避免和淡入淡出使用的 modulate.a 冲突。
func set_speaking(speaking: bool) -> void:
	self_modulate = Color.WHITE if speaking else Color(0.62, 0.62, 0.62, 1.0)
	z_index = 1 if speaking else 0


func fade_in(duration: float) -> void:
	modulate.a = 0.0
	if duration <= 0.0:
		modulate.a = 1.0
		return
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, duration)


func fade_out_and_free(duration: float) -> void:
	if duration <= 0.0:
		queue_free()
		return
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, duration)
	tween.finished.connect(queue_free)


func _apply() -> void:
	if res == null:
		return
	texture = res.texture
	var s := res.display_scale
	if s <= 0.0:
		s = 0.01
	scale = Vector2(s, s)
	centered = true
	flip_h = res.flip_h or (auto_flip_right and slot == GalSlot.Slot.Right)

	# 把精灵底边对齐到节点位置：offset 在本地空间，会被 scale 缩放。
	var texture_height := texture.get_height() if texture != null else 0.0
	offset = Vector2(0.0, -texture_height * 0.5) + res.offset
