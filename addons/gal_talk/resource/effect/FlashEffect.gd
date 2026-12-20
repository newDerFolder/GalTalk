@icon("res://addons/gal_talk/asset/icon/icon_run.png")
class_name FlashEffect extends EffectContent
## 示范特效：全屏闪光。
## 立即盖上一层指定颜色并淡出；演示如何继承 EffectContent 并重写 apply()。

## 闪光颜色，alpha 作为最大不透明度。
@export var color: Color = Color(1.0, 1.0, 1.0, 0.85)
## 淡出时间（秒）。
@export_range(0.0, 5.0, 0.05) var duration := 0.35
## 淡出结束前是否阻塞剧情推进。
@export var blocking := true


func apply(scene: GalScene, instant: bool) -> bool:
	var layer := scene.effect_get_layer(&"flash", 90) as ColorRect
	scene.effect_kill_tween(&"flash")
	if instant or duration <= 0.0 or color.a <= 0.0:
		layer.visible = false
		layer.color = Color(color.r, color.g, color.b, 0.0)
		return false
	layer.color = color
	layer.visible = true
	var tween := scene.create_tween()
	tween.tween_property(layer, "color:a", 0.0, duration)
	tween.finished.connect(layer.hide)
	scene.effect_set_tween(&"flash", tween)
	if blocking:
		return scene.effect_wait(duration, false)
	return false
