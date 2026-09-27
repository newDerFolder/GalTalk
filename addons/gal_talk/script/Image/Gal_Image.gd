class_name Gal_ImageNode extends Sprite2D
var res:Gal_ImageRes

func _ready() -> void:
	texture=res.image
	position=GalTalk.get_pos_by_role_point(res.point)
