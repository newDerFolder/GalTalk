@icon("res://addons/gal_talk/asset/icon/icon_run.png")
class_name EffectContent extends GalContent
## 特效内容基类。
## 所有演出 / 特效类内容（转场、震动、CG、角色移动 / 缩放等）都继承自它。
## 默认实现不产生任何特效，需要子类重写 apply() 来真正实现效果；
## 可在 res://addons/gal_talk/resource/effect/ 下参考示范特效。
##
## 可用场景辅助接口（见 GalScene）：
## - effect_get_layer(key, z_index, texture_layer) 获取 / 创建全屏图层
## - effect_set_tween(key, tween) / effect_kill_tween(key) 管理 Tween
## - effect_wait(seconds, skippable) 阻塞等待
## - effect_layout_area() / effect_set_slot_offset() / effect_set_slot_scale()
## - effect_set_state() / effect_get_state() / effect_erase_state() 保存运行时状态


## 真正执行特效。
## scene：正在播放的 GalScene；instant 为 true 时表示快进 / 跳转还原，
## 应立即到达最终状态且不阻塞。
## 返回 true 表示该特效会阻塞剧情推进（实现中需调用 scene.effect_wait()）。
func apply(_scene: GalScene, _instant: bool) -> bool:
	push_warning("EffectContent: 基类默认不实现任何特效，请继承并重写 apply(scene, instant)。")
	return false


## 场景重置 / 重新开始时还原特效留下的持久状态（例如修改过的节点变换）。
func reset(_scene: GalScene) -> void:
	pass
