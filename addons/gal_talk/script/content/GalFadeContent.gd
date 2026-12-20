@icon("res://addons/gal_talk/asset/icon/icon_background.png")
class_name FadeContent extends EffectContent

## 全屏遮罩的颜色（使用其 alpha 作为最大不透明度）。
@export var color: Color = Color.BLACK
## 从透明淡入到遮罩颜色的时间。
@export_range(0.0, 10.0, 0.05) var fade_in_time := 0.3
## 完全遮住画面后停留的时间。
@export_range(0.0, 10.0, 0.05) var hold := 0.1
## 从遮罩颜色淡回透明的时间。
@export_range(0.0, 10.0, 0.05) var fade_out_time := 0.3


## 整段演出的总时长。
func total_time() -> float:
	return fade_in_time + hold + fade_out_time


func apply(scene: GalScene, instant: bool) -> bool:
	var layer := scene.effect_get_layer(&"fade", 100) as ColorRect
	scene.effect_kill_tween(&"fade")
	var target_alpha := color.a
	layer.color = Color(color.r, color.g, color.b, 0.0)
	if instant or target_alpha <= 0.0 or total_time() <= 0.0:
		layer.visible = false
		return false
	layer.visible = true
	var tween := scene.create_tween()
	tween.tween_property(layer, "color:a", target_alpha, fade_in_time)
	if hold > 0.0:
		tween.tween_interval(hold)
	tween.tween_property(layer, "color:a", 0.0, fade_out_time)
	tween.finished.connect(layer.hide)
	scene.effect_set_tween(&"fade", tween)
	return scene.effect_wait(total_time(), false)
