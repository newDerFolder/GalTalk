@icon("res://addons/gal_talk/asset/icon/icon_run.png")
class_name GalRunPreview extends PanelContainer
## GalTalk 独立编辑器的运行预览节点。
## 把选中的 GalChapter 嵌入面板中播放，按面板大小等比缩放，
## 并提供重播、下一步、自动播放等预览控制。
## 仅使用 Godot 内置 API 与 addons/gal_talk 内部资源，不依赖其它插件或项目代码。

## 章节播放结束时发出
signal chapter_finished()

## 预览使用的虚拟设计分辨率（与 GalScene 默认设计尺寸一致），按面板等比缩放
const PREVIEW_RESOLUTION := Vector2(1152.0, 648.0)

## 要预览的章节资源；在检查器中指定后会立即开始播放
@export var chapter: GalChapter:
	set(value):
		if chapter == value:
			return
		chapter = value
		if is_inside_tree():
			play_chapter(chapter)

var _gal_scene: GalScene = null

@onready var _preview_area: Control = $VBoxContainer/PreviewArea
@onready var _placeholder: Label = $VBoxContainer/PreviewArea/Placeholder
@onready var _replay_button: Button = $VBoxContainer/Controls/ReplayButton
@onready var _advance_button: Button = $VBoxContainer/Controls/AdvanceButton
@onready var _auto_check: Button = $VBoxContainer/Controls/AutoCheck


func _ready() -> void:
	_replay_button.pressed.connect(_on_replay_pressed)
	_advance_button.pressed.connect(_on_advance_pressed)
	_auto_check.toggled.connect(_on_auto_toggled)
	_preview_area.resized.connect(_layout_preview)
	if chapter != null:
		play_chapter(chapter)
	else:
		_show_placeholder("从左侧文件树选择章节后开始预览")


## 开始预览指定章节；传入 null 等同于停止预览
func play_chapter(new_chapter: GalChapter) -> void:
	# 通过 chapter 的 setter 统一进入本函数，避免直接递归调用
	if chapter != new_chapter:
		chapter = new_chapter
		return
	if not is_inside_tree():
		return
	_clear_gal_scene()
	if chapter == null:
		_show_placeholder("从左侧文件树选择章节后开始预览")
		return

	var gal := GalTalk.get_scene_by_chapter(chapter)
	if gal == null:
		_show_placeholder("无法创建预览场景")
		return
	_gal_scene = gal
	_placeholder.visible = false

	# 以固定设计分辨率渲染，再由 _layout_preview() 等比缩放并居中
	gal.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	gal.size = PREVIEW_RESOLUTION
	gal.position = Vector2.ZERO
	gal.chapter_finish.connect(_on_chapter_finished)
	_preview_area.add_child(gal)

	_auto_check.set_pressed_no_signal(false)
	_auto_check.disabled = false
	_replay_button.disabled = false
	_advance_button.disabled = false

	_layout_preview()


## 停止并清空当前预览
func stop_preview() -> void:
	_clear_gal_scene()
	_show_placeholder("从左侧文件树选择章节后开始预览")


## 从头重新播放当前章节
func restart() -> void:
	if _gal_scene != null and is_instance_valid(_gal_scene):
		_gal_scene.restart()


## 前进一步（打字中则先补全文本）
func advance() -> void:
	if _gal_scene != null and is_instance_valid(_gal_scene):
		_gal_scene.advance()


## 跳转到章节中的指定内容项开始预览（先还原之前内容的画面状态）
func jump_to_content(index: int) -> void:
	if _gal_scene != null and is_instance_valid(_gal_scene):
		_gal_scene.start_from(index)


## 返回当前用于预览的 GalScene（没有时为 null）
func get_gal_scene() -> GalScene:
	return _gal_scene


func _clear_gal_scene() -> void:
	if _gal_scene != null and is_instance_valid(_gal_scene):
		_gal_scene.queue_free()
	_gal_scene = null
	_auto_check.set_pressed_no_signal(false)
	_auto_check.disabled = true
	_replay_button.disabled = true
	_advance_button.disabled = true


func _show_placeholder(text: String) -> void:
	_placeholder.text = text
	_placeholder.visible = true


func _layout_preview() -> void:
	if _gal_scene == null or not is_instance_valid(_gal_scene):
		return
	var area_size := _preview_area.size
	if area_size.x <= 0.0 or area_size.y <= 0.0:
		return
	var preview_scale := minf(area_size.x / PREVIEW_RESOLUTION.x, area_size.y / PREVIEW_RESOLUTION.y)
	_gal_scene.scale = Vector2(preview_scale, preview_scale)
	_gal_scene.position = (area_size - PREVIEW_RESOLUTION * preview_scale) * 0.5


func _on_replay_pressed() -> void:
	restart()


func _on_advance_pressed() -> void:
	advance()


func _on_auto_toggled(pressed: bool) -> void:
	if _gal_scene != null and is_instance_valid(_gal_scene):
		_gal_scene.set_auto_advance(pressed)


func _on_chapter_finished() -> void:
	chapter_finished.emit()
