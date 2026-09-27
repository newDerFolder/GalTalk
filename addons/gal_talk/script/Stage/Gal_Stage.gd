class_name Gal_Stage extends Control


@export var story:Gal_SceneRes
@export var role_pos_dict:Dictionary[Gal_Enum.RolePosition,Vector2]={}



func _ready() -> void:
	if story==null:
		push_error("story is null")


func next_black():
	pass
