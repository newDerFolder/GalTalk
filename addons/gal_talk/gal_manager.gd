extends Node


var role_point_pos:Dictionary[Gal_Enum.RolePosition,Vector2]={}


func get_pos_by_role_point(point:Gal_Enum.RolePosition)->Vector2:
	var pos:=Vector2.ZERO
	if role_point_pos.has(point):
		pos=role_point_pos[point]
	return pos
	
