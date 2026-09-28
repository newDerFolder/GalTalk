class_name Gal_Stage extends Control


@export var story:Gal_SceneRes
@export var role_points:Dictionary[Gal_Enum.RolePosition,Vector2]={}


var cur_index=-1
var role_pool:Dictionary[Gal_Enum.RolePosition,Vector2]={}


func get_pos_by_rolePoint(point:Gal_Enum.RolePosition)->Vector2:
	return GalTalk.get_pos_by_rolePoint(point)

func _ready() -> void:
	if story==null:
		push_error("story is null")
	GalTalk.reset()
	GalTalk.init_by_stage(self)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			next_black()

func next_black():
	if cur_index<story.story.size()-1:
		cur_index+=1
		var block=story.story[cur_index]
		run_block(block)
		print("now index:",cur_index)
		if cur_index+1<story.story.size() and story.story[cur_index+1].autoplay==true:
			print("auto play")
			next_black()

	else:
		print("play end")
		pass


func run_block(block:Gal_BlockRes):
	if block is Gal_ImageRes:
		var node=Gal_ImageNode.new(get_pos_by_rolePoint(block.point))
		node.res=block
		add_child(node)
