@icon("res://addons/gal_talk/asset/icon/icon_file.png")
class_name GalFileTree extends PanelContainer
## GalTalk 独立编辑器的文件树节点。
## 递归扫描 root_path 下的目录，在 ScrollContainer/VBoxContainer 中
## 以可折叠的树状列表显示文件夹和资源文件。
## 仅使用 Godot 内置 API，不依赖任何其它插件、autoload 或项目资源。

## 单击某个文件时发出，参数为文件的 res:// 路径
signal file_selected(path: String)
## 双击某个文件时发出，参数为文件的 res:// 路径
signal file_activated(path: String)

const DEFAULT_FOLDER_ICON := preload("res://addons/gal_talk/asset/icon/icon_project.png")
const DEFAULT_FILE_ICON := preload("res://addons/gal_talk/asset/icon/icon_file.png")

@export_dir var root_path: String = "res://resource/gal/":
	set(value):
		if root_path == value:
			return
		root_path = value
		if is_inside_tree():
			refresh()

## 只显示这些后缀名的文件（小写，带点）；为空数组时显示所有文件
@export var extensions: PackedStringArray = PackedStringArray([".tres"])
## 是否显示隐藏文件/文件夹
@export var show_hidden := false
## 是否默认展开所有文件夹
@export var expand_all_by_default := true
@export var folder_icon: Texture2D = DEFAULT_FOLDER_ICON
@export var file_icon: Texture2D = DEFAULT_FILE_ICON

## 当前选中的文件路径（未选中时为空字符串）
var selected_path := ""

# 文件夹路径 -> 是否展开（用于刷新后恢复展开状态）
var _expanded := {}
# 文件路径 -> 对应的按钮
var _file_buttons := {}
var _selected_button: Button = null

@onready var _tree_root: VBoxContainer = $VBoxContainer/ScrollContainer/VBoxContainer


func _ready() -> void:
	refresh()


## 重新扫描 root_path 并重建树状列表
func refresh() -> void:
	if _tree_root == null:
		return
	for child in _tree_root.get_children():
		_tree_root.remove_child(child)
		child.queue_free()
	_file_buttons.clear()
	_selected_button = null

	if root_path.is_empty():
		_add_hint("未设置根目录")
		return
	var dir := DirAccess.open(root_path)
	if dir == null:
		_add_hint("目录不存在：" + root_path)
		return

	var count := _build_directory(root_path, _tree_root)
	if count <= 0:
		_add_hint("没有找到资源文件")

	if not selected_path.is_empty() and _file_buttons.has(selected_path):
		_highlight_file(selected_path)
	else:
		selected_path = ""


func get_selected_path() -> String:
	return selected_path


## 以代码方式选中某个文件（会同步更新高亮状态）
func select_path(path: String) -> void:
	selected_path = path
	_highlight_file(path)


func _is_allowed_file(file_name: String) -> bool:
	if extensions.is_empty():
		return true
	var ext := file_name.get_extension().to_lower()
	for allowed in extensions:
		var normalized := allowed.to_lower()
		if not normalized.begins_with("."):
			normalized = "." + normalized
		if normalized == "." + ext:
			return true
	return false


## 返回该目录（含子目录）中匹配的文件总数
func _build_directory(dir_path: String, parent: VBoxContainer) -> int:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return 0
	dir.include_hidden = show_hidden
	dir.include_navigational = false

	var folders: Array[String] = []
	var files: Array[String] = []
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if dir.current_is_dir():
			folders.append(entry)
		elif _is_allowed_file(entry):
			files.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()

	folders.sort()
	files.sort()

	var total := 0
	for folder_name in folders:
		total += _add_folder(dir_path.path_join(folder_name), folder_name, parent)
	for file_name in files:
		_add_file(dir_path.path_join(file_name), file_name, parent)
		total += 1
	return total


func _add_folder(folder_path: String, folder_name: String, parent: VBoxContainer) -> int:
	var folder_box := VBoxContainer.new()
	folder_box.add_theme_constant_override("separation", 0)
	parent.add_child(folder_box)

	var header := Button.new()
	header.flat = true
	header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.focus_mode = Control.FOCUS_NONE
	header.clip_text = true
	header.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if folder_icon != null:
		header.icon = folder_icon
	header.tooltip_text = folder_path
	folder_box.add_child(header)

	var indent := MarginContainer.new()
	indent.add_theme_constant_override("margin_left", 16)
	folder_box.add_child(indent)

	var children_box := VBoxContainer.new()
	children_box.add_theme_constant_override("separation", 0)
	indent.add_child(children_box)

	var count := _build_directory(folder_path, children_box)
	if count <= 0:
		# 没有可显示的文件的空目录不展示
		parent.remove_child(folder_box)
		folder_box.queue_free()
		return 0

	var expanded: bool = _expanded.get(folder_path, expand_all_by_default)
	indent.visible = expanded
	_update_folder_header(header, folder_name, expanded)
	header.pressed.connect(_toggle_folder.bind(folder_path, indent, header, folder_name))
	return count


func _toggle_folder(folder_path: String, indent: Control, header: Button, folder_name: String) -> void:
	var expanded := not indent.visible
	indent.visible = expanded
	_expanded[folder_path] = expanded
	_update_folder_header(header, folder_name, expanded)


func _update_folder_header(header: Button, folder_name: String, expanded: bool) -> void:
	header.text = ("▼ " if expanded else "▶ ") + folder_name


func _add_file(file_path: String, file_name: String, parent: VBoxContainer) -> void:
	var btn := Button.new()
	btn.flat = true
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.focus_mode = Control.FOCUS_NONE
	btn.clip_text = true
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.text = file_name.get_basename()
	btn.tooltip_text = file_path
	if file_icon != null:
		btn.icon = file_icon
	btn.pressed.connect(_on_file_pressed.bind(file_path))
	btn.gui_input.connect(_on_file_gui_input.bind(file_path))
	parent.add_child(btn)
	_file_buttons[file_path] = btn


func _on_file_pressed(file_path: String) -> void:
	select_path(file_path)
	file_selected.emit(file_path)


func _on_file_gui_input(event: InputEvent, file_path: String) -> void:
	if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		select_path(file_path)
		file_activated.emit(file_path)


func _highlight_file(file_path: String) -> void:
	if _selected_button != null and is_instance_valid(_selected_button):
		_selected_button.self_modulate = Color.WHITE
	_selected_button = _file_buttons.get(file_path)
	if _selected_button != null and is_instance_valid(_selected_button):
		_selected_button.self_modulate = Color(1.0, 0.78, 0.35)


func _add_hint(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = Color(1, 1, 1, 0.6)
	_tree_root.add_child(label)
