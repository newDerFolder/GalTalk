@tool
extends EditorPlugin


func _enable_plugin() -> void:
	add_autoload_singleton("GalTalk","res://addons/gal_talk/GalManager.tscn")


func _disable_plugin() -> void:
	remove_autoload_singleton("GalTalk")


func _enter_tree() -> void:
	add_autoload_singleton("GalTalk","res://addons/gal_talk/GalManager.tscn")
	pass


func _exit_tree() -> void:
	# Clean-up of the plugin goes here.
	pass
