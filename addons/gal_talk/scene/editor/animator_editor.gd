extends Control
## GalTalk 动画师模式编辑器根节点。
## 左侧文件树列出角色资源（GalCharacter），右侧 CharacterPreview 预览立绘并可拖拽调整偏移，
## 旁边的属性面板可编辑名称、备注、立绘贴图、缩放、偏移与水平翻转；修改通过 TopBar 自动保存。
## 仅使用 Godot 内置 API 与 addons/gal_talk 内部资源，不依赖其它插件或项目代码。

const IMAGE_PICKER_SCENE_PATH := "res://addons/gal_talk/scene/editor/node/ImagePicker.tscn"
const IMAGE_FILTERS := "*.png, *.jpg, *.jpeg, *.webp, *.svg, *.bmp, *.tga"

## 当前打开的章节资源（仅用于顶部栏模式切换时保留主编辑器 / 作家编辑器的章节上下文）
@export var cur_file: GalChapter
## 角色资源所在目录
@export_dir var character_root := "res://resource/gal/character/"

var _character: GalCharacter = null
var _name_edit: LineEdit = null
var _texture_line_edit: LineEdit = null
var _scale_spin: SpinBox = null
var _offset_x_spin: SpinBox = null
var _offset_y_spin: SpinBox = null

@onready var _top_bar: PanelContainer = $VBox/TopBar
@onready var _file_tree: GalFileTree = $VBox/HSplitContainer/FileTree
@onready var _preview: GalCharacterPreview = $VBox/HSplitContainer/Workspace/CharacterPreview
@onready var _path_label: Label = $VBox/HSplitContainer/Workspace/PropertyPanel/VBoxContainer/SelectedPathLabel
@onready var _property_container: VBoxContainer = $VBox/HSplitContainer/Workspace/PropertyPanel/VBoxContainer/PropertyScroll/PropertyContainer


func _ready() -> void:
	_top_bar.select_mode(2)
	_file_tree.root_path = character_root
	_file_tree.extensions = PackedStringArray([".tres"])
	_file_tree.refresh()
	_file_tree.file_selected.connect(_on_file_tree_file_selected)
	_file_tree.file_activated.connect(_on_file_tree_file_activated)
	_preview.character_changed.connect(_on_preview_character_changed)
	_preview.edit_committed.connect(_on_preview_edit_committed)
	_rebuild_properties()
	refresh()


## 刷新顶部栏显示的章节 / 当前编辑角色路径
func refresh() -> void:
	if _top_bar == null:
		return
	_top_bar.cur_file = cur_file
	_top_bar.set_edit_target(_character)
	_top_bar.refresh()


## 加载并打开指定路径的章节资源（供顶部栏切换模式后复用 / 外部调用）
func open_file(path: String) -> void:
	if _top_bar != null:
		_top_bar.flush_auto_save()
	var loaded := load(path)
	if loaded == null or not (loaded is GalChapter):
		push_warning("GalTalk: 无法加载章节文件：" + path)
		return
	cur_file = loaded
	refresh()


## 返回当前正在编辑的角色资源（未选择时为 null）
func get_character() -> GalCharacter:
	return _character


## 加载并选中指定路径的角色资源（供顶部栏切换模式后复用 / 外部调用）
func open_character(path: String) -> void:
	if _character != null and _character.resource_path == path:
		refresh()
		return
	if _top_bar != null:
		_top_bar.flush_auto_save()
	var loaded := load(path)
	if loaded == null or not (loaded is GalCharacter):
		push_warning("GalTalk: 不是有效的 GalCharacter 资源：" + path)
		return
	_apply_character(loaded as GalCharacter)


func _on_file_tree_file_selected(path: String) -> void:
	_open_character_file(path)


func _on_file_tree_file_activated(path: String) -> void:
	_open_character_file(path)


func _open_character_file(path: String) -> void:
	open_character(path)


func _apply_character(character: GalCharacter) -> void:
	_character = character
	_preview.character = _character
	if _character != null:
		_file_tree.select_path(_character.resource_path)
		_path_label.text = _character.resource_path
	else:
		_path_label.text = ""
	_rebuild_properties()
	refresh()


# region 属性面板

func _rebuild_properties() -> void:
	for child in _property_container.get_children():
		_property_container.remove_child(child)
		child.queue_free()
	_name_edit = null
	_texture_line_edit = null
	_scale_spin = null
	_offset_x_spin = null
	_offset_y_spin = null

	if _character == null:
		_add_hint("从左侧文件树选择角色资源。\n选中后可在预览区拖动立绘调整偏移，并在此编辑属性；修改会自动保存。")
		return

	_build_name_row()
	_build_description_row()
	_build_texture_row()
	_build_scale_row()
	_build_offset_row()
	_build_flip_row()


func _add_row(title_text: String) -> VBoxContainer:
	var row := VBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Label.new()
	title.text = title_text
	title.modulate = Color(1, 1, 1, 0.75)
	row.add_child(title)
	_property_container.add_child(row)
	return row


func _add_hint(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = Color(1, 1, 1, 0.6)
	_property_container.add_child(label)


func _build_name_row() -> void:
	var row := _add_row("角色名称")
	_name_edit = LineEdit.new()
	_name_edit.text = _character.name
	_name_edit.placeholder_text = "说话人显示名"
	_name_edit.text_changed.connect(_on_name_changed)
	_name_edit.focus_exited.connect(_on_property_commit)
	row.add_child(_name_edit)


func _build_description_row() -> void:
	var row := _add_row("备注")
	var text_edit := TextEdit.new()
	text_edit.custom_minimum_size = Vector2(0, 64)
	text_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text_edit.text = _character.des
	text_edit.text_changed.connect(_on_description_changed.bind(text_edit))
	text_edit.focus_exited.connect(_on_property_commit)
	row.add_child(text_edit)


func _build_texture_row() -> void:
	var row := _add_row("立绘贴图")
	var hbox := HBoxContainer.new()
	row.add_child(hbox)

	_texture_line_edit = LineEdit.new()
	_texture_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_texture_line_edit.placeholder_text = "Texture2D 路径"
	if _character.texture != null:
		_texture_line_edit.text = _character.texture.resource_path
	_texture_line_edit.text_submitted.connect(_on_texture_path_submitted)
	_texture_line_edit.focus_exited.connect(_on_texture_focus_exited)
	hbox.add_child(_texture_line_edit)

	var browse := Button.new()
	browse.text = "浏览"
	browse.tooltip_text = "优先使用 GalTalk 图片选择器选择立绘贴图"
	browse.pressed.connect(_on_texture_browse_pressed)
	hbox.add_child(browse)

	var clear := Button.new()
	clear.text = "清空"
	clear.pressed.connect(_on_texture_clear_pressed)
	hbox.add_child(clear)


func _build_scale_row() -> void:
	var row := _add_row("显示缩放 (display_scale)")
	_scale_spin = SpinBox.new()
	_scale_spin.min_value = 0.01
	_scale_spin.max_value = 8.0
	_scale_spin.step = 0.01
	_scale_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scale_spin.set_value_no_signal(_character.display_scale)
	_scale_spin.value_changed.connect(_on_scale_changed)
	_scale_spin.get_line_edit().focus_exited.connect(_on_property_commit)
	row.add_child(_scale_spin)


func _build_offset_row() -> void:
	var row := _add_row("偏移 (offset)")
	var hbox := HBoxContainer.new()
	row.add_child(hbox)

	var x_label := Label.new()
	x_label.text = "X"
	hbox.add_child(x_label)
	_offset_x_spin = _create_offset_spin(_character.offset.x)
	_offset_x_spin.value_changed.connect(_on_offset_x_changed)
	hbox.add_child(_offset_x_spin)

	var y_label := Label.new()
	y_label.text = "Y"
	hbox.add_child(y_label)
	_offset_y_spin = _create_offset_spin(_character.offset.y)
	_offset_y_spin.value_changed.connect(_on_offset_y_changed)
	hbox.add_child(_offset_y_spin)


func _create_offset_spin(value: float) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = -99999.0
	spin.max_value = 99999.0
	spin.step = 0.5
	spin.custom_arrow_step = 1.0
	spin.allow_greater = true
	spin.allow_lesser = true
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.set_value_no_signal(value)
	spin.get_line_edit().focus_exited.connect(_on_property_commit)
	return spin


func _build_flip_row() -> void:
	var row := _add_row("水平翻转")
	var check := CheckBox.new()
	check.text = "启用自身翻转 (flip_h)"
	check.tooltip_text = "右侧槽位在此基础上还会按播放设置自动翻转"
	check.set_pressed_no_signal(_character.flip_h)
	check.toggled.connect(_on_flip_toggled)
	check.focus_exited.connect(_on_property_commit)
	row.add_child(check)


func _update_character_widgets() -> void:
	if _character == null:
		return
	if _offset_x_spin != null and is_instance_valid(_offset_x_spin):
		_offset_x_spin.set_value_no_signal(_character.offset.x)
	if _offset_y_spin != null and is_instance_valid(_offset_y_spin):
		_offset_y_spin.set_value_no_signal(_character.offset.y)
	if _scale_spin != null and is_instance_valid(_scale_spin):
		_scale_spin.set_value_no_signal(_character.display_scale)


func _notify_changed() -> void:
	if _top_bar != null:
		_top_bar.request_auto_save()


func _commit_changes() -> void:
	if _top_bar == null:
		return
	_top_bar.request_auto_save()
	_top_bar.flush_auto_save()


func _on_property_commit() -> void:
	if _top_bar != null:
		_top_bar.flush_auto_save()


func _on_name_changed(new_text: String) -> void:
	if _character == null:
		return
	_character.name = new_text
	_preview.refresh()
	_notify_changed()


func _on_description_changed(text_edit: TextEdit) -> void:
	if _character == null:
		return
	_character.des = text_edit.text
	_notify_changed()


func _on_scale_changed(value: float) -> void:
	if _character == null:
		return
	_character.display_scale = value
	_preview.refresh()
	_notify_changed()


func _on_offset_x_changed(value: float) -> void:
	if _character == null:
		return
	var y := _offset_y_spin.value if _offset_y_spin != null and is_instance_valid(_offset_y_spin) else _character.offset.y
	_character.offset = Vector2(value, y)
	_preview.refresh()
	_notify_changed()


func _on_offset_y_changed(value: float) -> void:
	if _character == null:
		return
	var x := _offset_x_spin.value if _offset_x_spin != null and is_instance_valid(_offset_x_spin) else _character.offset.x
	_character.offset = Vector2(x, value)
	_preview.refresh()
	_notify_changed()


func _on_flip_toggled(pressed: bool) -> void:
	if _character == null:
		return
	_character.flip_h = pressed
	_preview.refresh()
	_notify_changed()


func _on_preview_character_changed(character: GalCharacter) -> void:
	if character != _character:
		return
	_update_character_widgets()
	_notify_changed()


func _on_preview_edit_committed(character: GalCharacter) -> void:
	if character != _character:
		return
	_update_character_widgets()
	if _top_bar != null:
		_top_bar.flush_auto_save()


# endregion


# region 立绘贴图选择

func _on_texture_path_submitted(path: String) -> void:
	if _texture_line_edit == null or not is_instance_valid(_texture_line_edit):
		return
	if _submit_texture_path(path):
		_commit_changes()


func _on_texture_focus_exited() -> void:
	if _character == null or _texture_line_edit == null or not is_instance_valid(_texture_line_edit):
		return
	var current_path := _character.texture.resource_path if _character.texture != null else ""
	var submitted := _texture_line_edit.text.strip_edges()
	if submitted == current_path:
		_on_property_commit()
		return
	if not _submit_texture_path(submitted):
		_texture_line_edit.text = current_path
		_texture_line_edit.modulate = Color.WHITE
	else:
		_commit_changes()


func _submit_texture_path(path: String) -> bool:
	if _character == null:
		return false
	var trimmed := path.strip_edges()
	if trimmed.is_empty():
		_assign_texture(null)
		if _texture_line_edit != null and is_instance_valid(_texture_line_edit):
			_texture_line_edit.modulate = Color.WHITE
		return true
	if not ResourceLoader.exists(trimmed):
		_flash_texture_error()
		return false
	var res := ResourceLoader.load(trimmed)
	if not (res is Texture2D):
		_flash_texture_error()
		return false
	if _texture_line_edit != null and is_instance_valid(_texture_line_edit):
		_texture_line_edit.modulate = Color.WHITE
		_texture_line_edit.text = res.resource_path
	_assign_texture(res as Texture2D)
	return true


func _assign_texture(texture: Texture2D) -> void:
	if _character == null:
		return
	_character.texture = texture
	_preview.refresh()
	_notify_changed()


func _flash_texture_error() -> void:
	if _texture_line_edit != null and is_instance_valid(_texture_line_edit):
		_texture_line_edit.modulate = Color(1.0, 0.5, 0.5)


func _on_texture_clear_pressed() -> void:
	if _character == null:
		return
	if _texture_line_edit != null and is_instance_valid(_texture_line_edit):
		_texture_line_edit.text = ""
		_texture_line_edit.modulate = Color.WHITE
	_assign_texture(null)
	_commit_changes()


func _on_texture_browse_pressed() -> void:
	if _open_image_picker():
		return
	_open_texture_file_dialog()


func _open_image_picker() -> bool:
	if not ResourceLoader.exists(IMAGE_PICKER_SCENE_PATH):
		return false
	var packed := load(IMAGE_PICKER_SCENE_PATH) as PackedScene
	if packed == null:
		return false
	var picker := packed.instantiate() as Window
	if picker == null or not picker.has_method("open_picker") or not picker.has_signal("image_selected"):
		if picker != null:
			picker.queue_free()
		return false
	var current_path := ""
	if _character != null and _character.texture != null:
		current_path = _character.texture.resource_path
	add_child(picker)
	picker.connect("image_selected", _on_picker_image_selected.bind(picker))
	picker.close_requested.connect(picker.queue_free)
	picker.call("open_picker", current_path)
	return true


func _on_picker_image_selected(path: String, picker: Window) -> void:
	if picker != null and is_instance_valid(picker):
		picker.queue_free()
	if _character == null or _texture_line_edit == null or not is_instance_valid(_texture_line_edit):
		return
	_texture_line_edit.text = path
	if _submit_texture_path(path):
		_commit_changes()


func _open_texture_file_dialog() -> void:
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_RESOURCES
	dialog.title = "选择立绘贴图"
	dialog.filters = PackedStringArray([IMAGE_FILTERS])
	if _character != null and _character.texture != null and ResourceLoader.exists(_character.texture.resource_path):
		dialog.current_path = _character.texture.resource_path
	dialog.file_selected.connect(_on_texture_file_selected.bind(dialog))
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(760, 500))


func _on_texture_file_selected(path: String, dialog: FileDialog) -> void:
	if dialog != null and is_instance_valid(dialog):
		dialog.queue_free()
	if _texture_line_edit != null and is_instance_valid(_texture_line_edit):
		_texture_line_edit.text = path
	if _submit_texture_path(path):
		_commit_changes()

# endregion
