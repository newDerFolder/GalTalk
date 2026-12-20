@tool
extends EditorPlugin

const DEMO_SCENE := "res://addons/gal_talk/demo/demo.tscn"


func _enter_tree() -> void:
	add_tool_menu_item("Open GalTalk Demo", _open_demo)


func _exit_tree() -> void:
	remove_tool_menu_item("Open GalTalk Demo")


func _open_demo() -> void:
	if FileAccess.file_exists(DEMO_SCENE):
		EditorInterface.open_scene_from_path(DEMO_SCENE)
	else:
		push_warning("GalTalk: 找不到演示场景 " + DEMO_SCENE)
