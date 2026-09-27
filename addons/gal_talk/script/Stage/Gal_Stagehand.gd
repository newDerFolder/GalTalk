class_name Gal_Stagehand extends Node

func _ready() -> void:
	var stage=get_parent()
	if stage is Gal_Stage:
		pass
	else:
		push_error("get_parent() is not Gal_Stage")
	apply_make(stage)

func apply_make(stage:Gal_Stage)->void:
	for i in get_children():
		if i is Gal_RolePositionMark:
			stage.role_pos_dict[i.point]=i.position
