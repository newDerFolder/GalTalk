class_name Gal_ImageNode extends Sprite2D
var res:Gal_ImageRes
var effect:=Gal_EffectPlayer.new()

var point_pos:=Vector2.ZERO

func _ready() -> void:
	texture=res.image
	
	if res.effects.size()<=0:
		position=point_pos
	else:
		effect.play_effect(self,res.effects)
	
func _init(pos:Vector2) -> void:
	point_pos=pos
