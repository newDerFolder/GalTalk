@icon("res://addons/gal_talk/asset/icon/icon_background.png")
class_name GalImagePicker extends Window
## GalTalk 图片选择器。
## 扫描图片目录并以网格缩略图快速预览；支持按文件名 / 路径搜索。
## 为避免图片较多时卡顿：打开时优先加载 GalTalk 自带素材（builtin_root），
## 其余目录（如 res://asset/）的图片随后在 _process 中分批慢慢加载。
## 点击缩略图即选中并发出 image_selected(path)；也可通过“浏览其他文件…”选择任意项目图片。
## 仅使用 Godot 内置 API 与 addons/gal_talk 内部资源，不依赖其它插件或项目代码。

## 选中一张图片时发出，参数为该图片的 res:// 路径
signal image_selected(path: String)

const IMAGE_EXTENSIONS: Array[String] = [".png", ".jpg", ".jpeg", ".webp", ".svg", ".bmp", ".tga"]
const IMAGE_FILTERS := "*.png, *.jpg, *.jpeg, *.webp, *.svg, *.bmp, *.tga"
const MAX_SCAN_DEPTH := 8

## 优先加载的 GalTalk 自带素材目录
@export var builtin_root := "res://addons/gal_talk/asset/"
## 需要扫描的根目录列表（builtin_root 始终优先加载）
@export var search_roots: PackedStringArray = PackedStringArray(["res://addons/gal_talk/asset/", "res://asset/"])
## 每帧加载自带素材的时间预算（毫秒）
@export_range(1.0, 50.0, 1.0) var builtin_load_budget_ms := 10
## 自带素材加载完成后，每帧最多加载的其他素材数量
@export_range(1, 16, 1) var other_images_per_frame := 2
## 当前图片路径（用于高亮标记）
@export var current_path := ""
## 网格列数
@export var columns := 4
## 缩略图预览尺寸
@export var tile_preview_size := Vector2(168, 112)
## 单个缩略图按钮最小尺寸
@export var tile_min_size := Vector2(184, 156)
## 缩略图边距
@export var tile_margin := 4

## 已加载完成的图片条目：{path, name, texture}
var _entries: Array[Dictionary] = []
## 待加载的图片路径条目（按优先级排序）：{path, name}
var _pending_paths: Array[Dictionary] = []
var _pending_index := 0
## 自带素材在 _pending_paths 中的数量上限；之前的条目优先快速加载
var _builtin_path_count := 0
var _search_text := ""
var _shown_count := 0
var _empty_hint: Control = null

@onready var _search_edit: LineEdit = $VBoxContainer/SearchBar/SearchLineEdit
@onready var _browse_button: Button = $VBoxContainer/SearchBar/BrowseButton
@onready var _grid: GridContainer = $VBoxContainer/ScrollContainer/GridContainer
@onready var _status_label: Label = $VBoxContainer/Footer/StatusLabel
@onready var _close_button: Button = $VBoxContainer/Footer/CloseButton


func _ready() -> void:
	set_process(false)
	close_requested.connect(_on_close_requested)
	_search_edit.text_changed.connect(_on_search_text_changed)
	_browse_button.pressed.connect(_on_browse_button_pressed)
	_close_button.pressed.connect(_on_close_button_pressed)
	visibility_changed.connect(_on_visibility_changed)
	_grid.columns = columns


func _process(_delta: float) -> void:
	if _pending_index >= _pending_paths.size():
		set_process(false)
		_update_status(_shown_count)
		return

	if _pending_index < _builtin_path_count:
		# 自带素材：按时间预算尽量快加载（至少加载 1 张，避免单张超大图片卡死）
		var start_ms := Time.get_ticks_msec()
		var processed := 0
		while _pending_index < _builtin_path_count:
			if processed > 0 and Time.get_ticks_msec() - start_ms >= int(builtin_load_budget_ms):
				break
			_load_next_path()
			processed += 1
	else:
		# 其他素材：每帧只加载少量，慢慢补全
		var count := 0
		while _pending_index < _pending_paths.size() and count < other_images_per_frame:
			_load_next_path()
			count += 1

	_update_status(_shown_count)
	if _pending_index >= _pending_paths.size():
		set_process(false)


## 打开选择器并显示窗口；image_path 为当前已选择的图片路径（可为空）
func open_picker(image_path: String = "") -> void:
	current_path = image_path
	_search_text = ""
	if _search_edit != null:
		_search_edit.text = ""
	if is_inside_tree():
		refresh()
	popup_centered()


## 重新扫描目录并开始分批加载图片（自带素材优先）
func refresh() -> void:
	set_process(false)
	_pending_paths.clear()
	_pending_index = 0
	_builtin_path_count = 0
	_entries.clear()
	_shown_count = 0
	_scan_images()
	_rebuild_grid(_search_text)
	_update_status(_shown_count)
	if _pending_index < _pending_paths.size():
		set_process(true)


## 返回当前已加载完成的图片数量
func get_image_count() -> int:
	return _entries.size()


## 返回仍需加载的图片数量
func get_pending_count() -> int:
	return maxi(0, _pending_paths.size() - _pending_index)


## 是否仍在后台分批加载图片
func is_loading() -> bool:
	return _pending_index < _pending_paths.size()


# region 扫描（仅收集路径，不在此加载纹理）

func _scan_images() -> void:
	var seen: Dictionary = {}
	var scanned_roots: Dictionary = {}
	var first_root := _normalize_dir_path(builtin_root)
	if not first_root.is_empty():
		scanned_roots[first_root] = true
		_collect_directory(first_root, seen, 0)
	_builtin_path_count = _pending_paths.size()
	for root in search_roots:
		var dir_path := _normalize_dir_path(String(root))
		if dir_path.is_empty() or scanned_roots.has(dir_path):
			continue
		scanned_roots[dir_path] = true
		_collect_directory(dir_path, seen, 0)


func _normalize_dir_path(path: String) -> String:
	var p := path.strip_edges()
	if p.is_empty():
		return ""
	if not p.ends_with("/"):
		p += "/"
	return p


func _collect_directory(dir_path: String, seen: Dictionary, depth: int) -> void:
	if depth > MAX_SCAN_DEPTH:
		return
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	var files := dir.get_files()
	files.sort()
	for file_name in files:
		if file_name.begins_with("."):
			continue
		if not _is_image_file(file_name):
			continue
		var full_path := dir_path.path_join(file_name)
		if seen.has(full_path):
			continue
		seen[full_path] = true
		_pending_paths.append({
			"path": full_path,
			"name": file_name,
		})
	var dirs := dir.get_directories()
	dirs.sort()
	for sub_dir in dirs:
		if sub_dir.begins_with("."):
			continue
		_collect_directory(dir_path.path_join(sub_dir) + "/", seen, depth + 1)


func _is_image_file(file_name: String) -> bool:
	var ext := "." + file_name.get_extension().to_lower()
	return IMAGE_EXTENSIONS.has(ext)


# endregion


# region 分批加载与网格

func _load_next_path() -> void:
	if _pending_index >= _pending_paths.size():
		return
	var item: Dictionary = _pending_paths[_pending_index]
	_pending_index += 1
	var full_path := String(item.get("path", ""))
	var texture := load(full_path) as Texture2D
	if texture == null:
		return
	_append_entry({
		"path": full_path,
		"name": String(item.get("name", full_path.get_file())),
		"texture": texture,
	})


func _append_entry(entry: Dictionary) -> void:
	_entries.append(entry)
	if not _matches_filter(entry, _search_text):
		return
	_clear_empty_hint()
	_grid.add_child(_create_tile(entry))
	_shown_count += 1


func _matches_filter(entry: Dictionary, filter_text: String) -> bool:
	var query := filter_text.strip_edges().to_lower()
	if query.is_empty():
		return true
	var file_name := String(entry.get("name", "")).to_lower()
	var full_path := String(entry.get("path", "")).to_lower()
	return file_name.contains(query) or full_path.contains(query)


func _rebuild_grid(filter_text: String) -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_empty_hint = null
	_shown_count = 0
	for entry in _entries:
		if not _matches_filter(entry, filter_text):
			continue
		_grid.add_child(_create_tile(entry))
		_shown_count += 1
	if _shown_count == 0:
		var hint := Label.new()
		if is_loading():
			hint.text = "正在加载图片…"
		elif _entries.is_empty():
			hint.text = "未找到图片资源，可点击“浏览其他文件…”选择"
		else:
			hint.text = "没有找到匹配的图片"
		hint.modulate = Color(1, 1, 1, 0.6)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid.add_child(hint)
		_empty_hint = hint


func _clear_empty_hint() -> void:
	if _empty_hint != null and is_instance_valid(_empty_hint):
		_grid.remove_child(_empty_hint)
		_empty_hint.queue_free()
	_empty_hint = null


func _update_status(shown: int) -> void:
	if _status_label == null:
		return
	var total := _pending_paths.size()
	if is_loading():
		var progress := mini(_pending_index, total)
		if query_is_active():
			_status_label.text = "正在加载图片… %d / %d（显示 %d 张）" % [progress, total, shown]
		else:
			_status_label.text = "正在加载图片… %d / %d" % [progress, total]
		return
	if _entries.is_empty():
		_status_label.text = "未找到图片资源，可点击“浏览其他文件…”选择"
	elif query_is_active():
		_status_label.text = "显示 %d / %d 张图片" % [shown, _entries.size()]
	else:
		_status_label.text = "共 %d 张图片" % _entries.size()


func query_is_active() -> bool:
	return not _search_text.strip_edges().is_empty()


# endregion


# region 缩略图与交互

func _create_tile(entry: Dictionary) -> Control:
	var full_path := String(entry.get("path", ""))
	var file_name := String(entry.get("name", ""))
	var texture: Texture2D = entry.get("texture", null)

	var button := Button.new()
	button.custom_minimum_size = tile_min_size
	button.tooltip_text = full_path
	button.focus_mode = Control.FOCUS_NONE
	if full_path == current_path:
		button.modulate = Color(1.0, 0.86, 0.55)
	button.pressed.connect(_on_tile_pressed.bind(full_path))

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", tile_margin)
	margin.add_theme_constant_override("margin_right", tile_margin)
	margin.add_theme_constant_override("margin_top", tile_margin)
	margin.add_theme_constant_override("margin_bottom", tile_margin)
	button.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)

	var preview := TextureRect.new()
	preview.texture = texture
	preview.custom_minimum_size = tile_preview_size
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(preview)

	var label := Label.new()
	label.text = file_name
	label.clip_text = true
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(label)

	return button


func _on_tile_pressed(path: String) -> void:
	hide()
	image_selected.emit(path)


func _on_search_text_changed(new_text: String) -> void:
	_search_text = new_text
	_rebuild_grid(_search_text)
	_update_status(_shown_count)


func _on_visibility_changed() -> void:
	if not visible:
		set_process(false)


func _on_browse_button_pressed() -> void:
	var dialog := FileDialog.new()
	dialog.title = "选择图片"
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_RESOURCES
	dialog.filters = PackedStringArray([IMAGE_FILTERS])
	if not current_path.is_empty() and ResourceLoader.exists(current_path):
		dialog.current_path = current_path
	dialog.file_selected.connect(_on_browse_file_selected.bind(dialog))
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(760, 500))


func _on_browse_file_selected(path: String, dialog: FileDialog) -> void:
	if dialog != null and is_instance_valid(dialog):
		dialog.queue_free()
	hide()
	image_selected.emit(path)


func _on_close_button_pressed() -> void:
	hide()
	close_requested.emit()


func _on_close_requested() -> void:
	hide()


# endregion
