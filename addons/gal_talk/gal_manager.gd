class_name GalManager extends Node

var role_points:Dictionary[Gal_Enum.RolePosition,Vector2]={}

var role_pool:Dictionary[Gal_Enum.RolePosition,Node]={}

var last_role:Node

func update_role(role:Node):
	last_role=role

func reset():
	role_points.clear()

func init_by_stage(stage:Gal_Stage):
	role_points=stage.role_points


func get_pos_by_rolePoint(point:Gal_Enum.RolePosition)->Vector2:
	var pos:=Vector2.ZERO
	if point==Gal_Enum.RolePosition.Auto:
		pass
	else:
		if role_points.has(point):
			pos=role_points[point]
	
	return pos
