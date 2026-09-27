class_name Gal_Stage extends Control


@export var story:Gal_SceneRes
@export var role_pos_dict:Dictionary[Gal_Enum.RolePosition,Vector2]={}
var cur_blocl_index=-1
var role_pool:Dictionary[Gal_Enum.RolePosition,Vector2]={}


func _ready() -> void:
	if story==null:
		push_error("story is null")
	GalTalk.role_point_pos=role_pos_dict

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			next_black()

func next_black():
	if cur_blocl_index<story.story.size()-1:
		cur_blocl_index+=1
		var block=story.story[cur_blocl_index]
		run_block(block)
	else:
		print("play end")
		pass
	

func run_block(block:Gal_BlockRes):
	if block is Gal_ImageRes:
		var node=Gal_ImageNode.new()
		node.res=block
		add_child(node)
