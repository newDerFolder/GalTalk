extends Control

@onready var gal: GalScene = $GalScene
@onready var hint: Label = $Hint


func _ready() -> void:
	gal.chapter_finish.connect(_on_chapter_finish)
	gal.custom_event.connect(_on_custom_event)


func _on_custom_event(event_name: String, args: Array) -> void:
	if event_name == "demo_mid":
		hint.text = "自定义事件：%s" % str(args[0])


func _on_chapter_finish() -> void:
	hint.text = "章节播放完毕，1 秒后重新开始……"
	await get_tree().create_timer(1.0).timeout
	hint.text = "点击 / 空格继续"
	gal.restart()
