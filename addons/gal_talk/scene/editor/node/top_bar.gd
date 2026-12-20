extends PanelContainer
## GalTalk 独立编辑器顶部工具栏。
## 负责显示当前章节路径、保存章节，以及在不同编辑模式场景之间切换。

## 成功切换编辑模式时发出（新场景创建前的模式 id）
signal mode_changed(mode_id: int)

## 已实现的编辑模式及其场景路径；未列出的模式（导演 / 程序员）暂未实现
const MODE_SCENES := {
	0: "res://addons/gal_talk/scene/editor/main_gal_editor.tscn",
	1: "res://addons/gal_talk/scene/editor/WriterEditor.tscn",
	2: "res://addons/gal_talk/scene/editor/AnimatorEditor.tscn",
}

@export var cur_file: GalChapter
## 当前编辑模式 id（0 = 通用，1 = 作家，2 = 动画师）
@export var current_mode := 0
## 当前模式专用的保存目标（例如动画师模式编辑的 GalCharacter）；为空时保存 cur_file
var edit_target: Resource = null
## 切换编辑器时待动画师模式打开的角色资源路径
var _pending_character_path := ""
## 自动保存防抖延迟（秒）
@export_range(0.1, 5.0, 0.1) var auto_save_delay := 0.5

var _auto_save_timer: Timer

@onready var _save_button: Button = $HBox/Button
@onready var _file_path_label: Label = $HBox/FilePath
@onready var _mode_option: OptionButton = $HBox/OptionButton


func _ready() -> void:
	_save_button.pressed.connect(_on_save_pressed)
	_mode_option.item_selected.connect(_on_mode_item_selected)
	_auto_save_timer = Timer.new()
	_auto_save_timer.one_shot = true
	_auto_save_timer.wait_time = auto_save_delay
	_auto_save_timer.timeout.connect(_on_auto_save_timeout)
	add_child(_auto_save_timer)
	select_mode(current_mode)


func _exit_tree() -> void:
	if _auto_save_timer != null and not _auto_save_timer.is_stopped():
		_auto_save_timer.stop()
		save_current()


func refresh() -> void:
	if _file_path_label == null:
		return
	var target := _active_resource()
	if target == null:
		_file_path_label.text = ""
		return
	_file_path_label.text = target.resource_path


## 设置当前模式专用的保存目标（如动画师模式选中的角色）；传入 null 恢复保存 cur_file
func set_edit_target(target: Resource) -> void:
	edit_target = target
	refresh()


## 以代码方式选中某个编辑模式（不会触发切换逻辑）
func select_mode(mode_id: int) -> void:
	current_mode = mode_id
	if _mode_option == null:
		return
	for i in _mode_option.item_count:
		if _mode_option.get_item_id(i) == mode_id:
			_mode_option.select(i)
			return


## 保存当前编辑目标（edit_target 优先，否则 cur_file）到其原路径
func save_current() -> bool:
	var target := _active_resource()
	if target == null:
		return false
	var path := target.resource_path
	if path.is_empty() or not path.begins_with("res://"):
		push_warning("GalTalk: 当前资源没有有效的保存路径。")
		return false
	var err := ResourceSaver.save(target, path)
	if err != OK:
		push_error("GalTalk: 保存资源失败 (%s)：%s" % [path, error_string(err)])
		return false
	return true


func _on_save_pressed() -> void:
	flush_auto_save()
	save_current()


## 请求自动保存：延迟期间重复调用会重新计时；delay <= 0 时立即保存
func request_auto_save(delay: float = -1.0) -> void:
	if not _can_save() or _auto_save_timer == null:
		return
	var wait := auto_save_delay if delay < 0.0 else delay
	if wait <= 0.0:
		flush_auto_save()
		return
	_auto_save_timer.start(wait)


## 若存在待自动保存的改动则立即保存
func flush_auto_save() -> void:
	if _auto_save_timer == null or _auto_save_timer.is_stopped():
		return
	_auto_save_timer.stop()
	save_current()


## 是否存在待自动保存的改动
func has_pending_auto_save() -> bool:
	return _auto_save_timer != null and not _auto_save_timer.is_stopped()


## 以代码方式切换到指定编辑模式
func switch_mode(mode_id: int) -> bool:
	if mode_id == current_mode:
		return true
	if not MODE_SCENES.has(mode_id):
		# 未实现的模式：恢复为当前模式选择
		select_mode(current_mode)
		return false
	if _switch_editor(mode_id):
		return true
	select_mode(current_mode)
	return false


## 切换到动画师模式并打开指定的角色资源（例如文件树中双击角色文件）
func open_character_in_animator(character_path: String) -> bool:
	var trimmed := character_path.strip_edges()
	if trimmed.is_empty():
		return false
	if current_mode == 2:
		var editor_root := _find_editor_root()
		if editor_root != null and editor_root.has_method("open_character"):
			editor_root.call("open_character", trimmed)
			return true
		return false
	_pending_character_path = trimmed
	if switch_mode(2):
		return true
	_pending_character_path = ""
	return false


func _active_resource() -> Resource:
	if edit_target != null and is_instance_valid(edit_target):
		return edit_target
	return cur_file


func _can_save() -> bool:
	var target := _active_resource()
	if target == null:
		return false
	var path := target.resource_path
	return not path.is_empty() and path.begins_with("res://")


func _on_auto_save_timeout() -> void:
	if _can_save():
		save_current()


func _on_mode_item_selected(index: int) -> void:
	var mode_id := _mode_option.get_item_id(index)
	if mode_id == current_mode:
		return
	switch_mode(mode_id)


func _switch_editor(mode_id: int) -> bool:
	var scene_path: String = MODE_SCENES[mode_id]
	if not ResourceLoader.exists(scene_path):
		push_warning("GalTalk: 找不到编辑模式场景：" + scene_path)
		return false
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("GalTalk: 无法加载编辑模式场景：" + scene_path)
		return false
	var editor_root := _find_editor_root()
	if editor_root == null or editor_root.get_parent() == null:
		push_warning("GalTalk: 找不到可替换的编辑器根节点。")
		return false

	# 切换前先把尚未落盘的自动保存改动写入文件
	flush_auto_save()

	var parent := editor_root.get_parent()
	var new_editor := packed.instantiate() as Control
	if new_editor == null:
		push_error("GalTalk: 无法实例化编辑模式场景：" + scene_path)
		return false
	if cur_file != null and _has_property(new_editor, "cur_file"):
		new_editor.set("cur_file", cur_file)

	var old_index := editor_root.get_index()
	var tree := editor_root.get_tree()
	var was_current_scene := tree != null and tree.current_scene == editor_root
	parent.add_child(new_editor)
	parent.move_child(new_editor, old_index)
	if was_current_scene:
		tree.current_scene = new_editor
	if not _pending_character_path.is_empty():
		var pending_path := _pending_character_path
		_pending_character_path = ""
		if new_editor.has_method("open_character"):
			new_editor.call("open_character", pending_path)
	mode_changed.emit(mode_id)
	editor_root.queue_free()
	return true


## 编辑器根节点指带有 open_file() 的祖先 Control（主编辑器 / 作家编辑器）
func _find_editor_root() -> Node:
	var node: Node = get_parent()
	while node != null:
		if node is Control and node.has_method("open_file"):
			return node
		node = node.get_parent()
	return null


func _has_property(obj: Object, property_name: String) -> bool:
	for prop in obj.get_property_list():
		if String(prop.name) == property_name:
			return true
	return false
