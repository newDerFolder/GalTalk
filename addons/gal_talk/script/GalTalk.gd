class_name GalTalk extends Node

## 已废弃：旧版本用它计算立绘缩放，仅为兼容而保留。
const character_mod_size := Vector2(-0.5, -0.5)

const GAL_SCENE := preload("res://addons/gal_talk/scene/gal_scene.tscn")


## 便捷入口：根据章节数据创建一个可以直接 add_child() 的 GalScene。
static func get_scene_by_chapter(chapter: GalChapter) -> GalScene:
	var scene := GAL_SCENE.instantiate() as GalScene
	if scene == null:
		push_error("GalTalk: 无法实例化 gal_scene.tscn")
		return null
	scene.chapter = chapter
	return scene
