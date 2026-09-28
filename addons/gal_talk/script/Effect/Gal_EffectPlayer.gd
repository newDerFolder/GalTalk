class_name Gal_EffectPlayer extends Node


var effects:Array[Gal_Effect]=[]

func play_effect(node:Node2D,effects:Array[Gal_Effect]):
	var node_point_pos=node.point_pos
	var tw=node.get_tree().create_tween()
	for i in effects:
		if i is Gal_SlideInEffect:
			node.position=GalTalk.get_pos_by_rolePoint(i.slide_start)
			tw.tween_property(node,"position",node_point_pos,i.duration)
