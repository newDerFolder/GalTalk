@icon("res://addons/gal_talk/asset/icon/icon_scence.png")
class_name CgContent extends EffectContent

## 全屏 CG。为空时清除当前 CG。
@export var texture: Texture2D
## 淡入 / 淡出时间。
@export_range(0.0, 5.0, 0.05) var fade_time := 0.3
## 淡入完成后是否阻塞播放；false 时淡入的同时继续播放后续内容。
@export var blocking := false


func apply(scene: GalScene, instant: bool) -> bool:
	var layer := scene.effect_get_layer(&"cg", 0, true) as TextureRect
	scene.effect_kill_tween(&"cg")
	if texture == null:
		if instant or fade_time <= 0.0:
			_hide_layer(layer)
			return false
		var fade_out_tween := scene.create_tween()
		fade_out_tween.tween_property(layer, "modulate:a", 0.0, fade_time)
		fade_out_tween.finished.connect(_hide_layer.bind(layer))
		scene.effect_set_tween(&"cg", fade_out_tween)
		return scene.effect_wait(fade_time, false)
	layer.texture = texture
	layer.visible = true
	if instant or fade_time <= 0.0:
		layer.modulate.a = 1.0
		return false
	layer.modulate.a = 0.0
	var fade_in_tween := scene.create_tween()
	fade_in_tween.tween_property(layer, "modulate:a", 1.0, fade_time)
	scene.effect_set_tween(&"cg", fade_in_tween)
	if blocking:
		return scene.effect_wait(fade_time, false)
	return false


func _hide_layer(layer: TextureRect) -> void:
	if not is_instance_valid(layer):
		return
	layer.visible = false
	layer.modulate.a = 1.0
