@icon("res://addons/gal_talk/asset/icon/icon_talk.png")
class_name GalChapterItemEditor extends PanelContainer
## GalTalk 独立编辑器的单个条目属性编辑器。
## 只负责显示与编辑一个 GalContent 的属性；
## 条目列表的显示与增删改序由 ChapterBodyEditor（章节内容查看器）负责。
## 仅使用 Godot 内置 API 与 addons/gal_talk 内部资源，不依赖其它插件或项目代码。

## 当条目的任一属性被修改时发出
signal content_changed(content: GalContent)
## 一次属性编辑操作完成时发出（例如输入框失去焦点），用于立即自动保存
signal content_committed(content: GalContent)
## 用户请求进入作家模式编辑当前文本条目时发出
signal writer_mode_requested

const WRITER_ICON: Texture2D = preload("res://addons/gal_talk/asset/icon/icon_writer.png")
const IMAGE_PICKER_SCENE_PATH := "res://addons/gal_talk/scene/editor/node/ImagePicker.tscn"

const TYPE_NAMES := {
	"TextContent": "文本",
	"BgContent": "换背景",
	"AddCharacterContent": "添加角色",
	"RemoveCharacterContent": "移除角色",
	"MoveCharacterContent": "移动角色",
	"ScaleCharacterContent": "缩放角色",
	"TogetherContent": "组合内容",
	"WaitContent": "等待",
	"MusicContent": "音乐",
	"SoundContent": "音效",
	"SignalContent": "信号",
	"HideTextContent": "隐藏文本",
	"EffectContent": "特效",
	"FadeContent": "转场",
	"ShakeContent": "震动",
	"CgContent": "CG",
	"FlashEffect": "闪光",
	"ZoomEffect": "缩放冲击",
}

const PROPERTY_LABELS := {
	"text": "文本",
	"speaker_override": "说话人覆盖",
	"voice": "语音",
	"voice_volume_db": "语音音量 (dB)",
	"slot": "槽位",
	"bg": "背景图",
	"character": "角色",
	"remove_all": "移除全部角色",
	"offset": "偏移",
	"duration": "时长",
	"blocking": "阻塞",
	"multiplier": "倍率",
	"texture": "贴图",
	"fade_time": "淡入时间",
	"color": "颜色",
	"fade_in_time": "淡入时间",
	"hold": "停留时间",
	"fade_out_time": "淡出时间",
	"strength": "强度",
	"frequency": "频率",
	"scale_multiplier": "缩放倍数",
	"event_name": "事件名",
	"args": "参数",
	"stream": "音频流",
	"volume_db": "音量 (dB)",
	"stop": "停止播放",
	"loop": "循环",
	"seconds": "秒数",
	"skippable": "可跳过",
	"clear": "清空文本",
	"contents": "子内容",
}

const SLOT_VALUE_LABELS := {
	"No": "无",
	"Auto": "自动",
	"Left": "左侧",
	"Right": "右侧",
	"Center": "中间",
}

## 要编辑的内容条目；在检查器中指定后会立即刷新
@export var content: GalContent:
	set(value):
		if content == value:
			return
		content = value
		if is_inside_tree():
			refresh()

@onready var _title_label: Label = $VBoxContainer/Header/Label
@onready var _property_scroll: ScrollContainer = $VBoxContainer/PropertyScroll
@onready var _property_container: VBoxContainer = $VBoxContainer/PropertyScroll/PropertyContainer
@onready var _writer_button: Button = $VBoxContainer/WriterButton


func _ready() -> void:
	_writer_button.icon = WRITER_ICON
	_writer_button.pressed.connect(_on_writer_button_pressed)
	refresh()


## 设置要编辑的内容条目；传入 null 清空
func set_content(new_content: GalContent) -> void:
	if content != new_content:
		content = new_content
		return
	if is_inside_tree():
		refresh()


## 重新读取当前条目的属性并重建属性面板
func refresh() -> void:
	for child in _property_container.get_children():
		_property_container.remove_child(child)
		child.queue_free()
	_property_scroll.scroll_vertical = 0

	if content == null:
		_title_label.text = "条目属性"
		_writer_button.visible = false
		_add_property_hint("选择左侧内容项以编辑属性")
		return

	var type_name := _content_type_name(content)
	_title_label.text = "条目属性 - " + TYPE_NAMES.get(type_name, type_name)
	_writer_button.visible = content is TextContent

	for prop in content.get_property_list():
		var usage: int = prop.usage
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		if usage & PROPERTY_USAGE_STORAGE == 0:
			continue
		if usage & PROPERTY_USAGE_EDITOR == 0:
			continue
		_add_property_row(content, prop)


func _content_type_name(content_item: GalContent) -> String:
	if content_item == null:
		return "空内容"
	var script := content_item.get_script() as Script
	if script == null:
		return "内容"
	var global_name := script.get_global_name()
	if global_name != &"":
		return String(global_name)
	return script.resource_path.get_file().get_basename()


func _add_property_hint(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = Color(1, 1, 1, 0.6)
	_property_container.add_child(label)


func _add_property_row(content_item: GalContent, prop: Dictionary) -> void:
	var row := VBoxContainer.new()
	_property_container.add_child(row)

	var title := Label.new()
	var prop_name := String(prop.name)
	title.text = PROPERTY_LABELS.get(prop_name, prop_name)
	title.modulate = Color(1, 1, 1, 0.75)
	row.add_child(title)

	var widget := _create_property_widget(content_item, prop)
	if widget != null:
		row.add_child(widget)


func _create_property_widget(content_item: GalContent, prop: Dictionary) -> Control:
	var prop_name: String = prop.name
	var prop_type: int = prop.type
	var hint: int = prop.hint
	var hint_string: String = prop.hint_string

	# 枚举
	if prop_type == TYPE_INT and hint == PROPERTY_HINT_ENUM:
		return _create_enum_widget(content_item, prop_name, hint_string)

	match prop_type:
		TYPE_BOOL:
			var check := CheckBox.new()
			check.button_pressed = bool(content_item.get(prop_name))
			check.toggled.connect(_on_property_bool_changed.bind(content_item, prop_name))
			return check

		TYPE_INT:
			var spin := SpinBox.new()
			spin.step = 1
			spin.rounded = true
			_apply_range_hint(spin, hint_string if hint == PROPERTY_HINT_RANGE else "", 1.0)
			spin.set_value_no_signal(float(int(content_item.get(prop_name))))
			spin.value_changed.connect(_on_property_int_changed.bind(content_item, prop_name))
			return spin

		TYPE_FLOAT:
			var spin := SpinBox.new()
			_apply_range_hint(spin, hint_string if hint == PROPERTY_HINT_RANGE else "", 0.05)
			spin.set_value_no_signal(float(content_item.get(prop_name)))
			spin.value_changed.connect(_on_property_float_changed.bind(content_item, prop_name))
			return spin

		TYPE_STRING:
			if hint == PROPERTY_HINT_MULTILINE_TEXT or prop_name in ["text", "description"]:
				var text_edit := TextEdit.new()
				text_edit.custom_minimum_size = Vector2(0, 80)
				text_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
				text_edit.text = String(content_item.get(prop_name))
				text_edit.text_changed.connect(_on_property_text_edit_changed.bind(content_item, prop_name, text_edit))
				text_edit.focus_exited.connect(_on_content_commit)
				return text_edit
			var line_edit := LineEdit.new()
			line_edit.text = String(content_item.get(prop_name))
			line_edit.text_changed.connect(_on_property_text_changed.bind(content_item, prop_name))
			line_edit.focus_exited.connect(_on_content_commit)
			return line_edit

		TYPE_COLOR:
			var picker := ColorPickerButton.new()
			picker.color = content_item.get(prop_name)
			picker.color_changed.connect(_on_property_color_changed.bind(content_item, prop_name))
			return picker

		TYPE_VECTOR2:
			var vec := content_item.get(prop_name) as Vector2
			var hbox := HBoxContainer.new()
			var spin_x := SpinBox.new()
			spin_x.step = 0.5
			spin_x.min_value = -999999.0
			spin_x.max_value = 999999.0
			spin_x.value = vec.x
			spin_x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hbox.add_child(spin_x)
			var spin_y := SpinBox.new()
			spin_y.step = 0.5
			spin_y.min_value = -999999.0
			spin_y.max_value = 999999.0
			spin_y.value = vec.y
			spin_y.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hbox.add_child(spin_y)
			spin_x.value_changed.connect(_on_property_vector2_changed.bind(content_item, prop_name, spin_x, spin_y))
			spin_y.value_changed.connect(_on_property_vector2_changed.bind(content_item, prop_name, spin_x, spin_y))
			return hbox

		TYPE_OBJECT:
			return _create_resource_widget(content_item, prop)

		TYPE_ARRAY:
			var arr: Array = content_item.get(prop_name)
			var label := Label.new()
			label.text = "Array（%d 项，暂不支持在此编辑）" % arr.size()
			label.modulate = Color(1, 1, 1, 0.6)
			return label

	return null


func _create_enum_widget(content_item: GalContent, prop_name: String, hint_string: String) -> OptionButton:
	var labels: Array[String] = []
	var values: Array[int] = []
	_parse_enum_hint(hint_string, labels, values)
	var option := OptionButton.new()
	var current := int(content_item.get(prop_name))
	for i in labels.size():
		var label := labels[i]
		if SLOT_VALUE_LABELS.has(label):
			label = SLOT_VALUE_LABELS[label]
		option.add_item(label, i)
		if values[i] == current:
			option.select(i)
	option.item_selected.connect(_on_property_enum_changed.bind(content_item, prop_name, values))
	return option


func _create_resource_widget(content_item: GalContent, prop: Dictionary) -> Control:
	var prop_name: String = prop.name
	var type_name := ""
	if prop.has("class_name") and not String(prop.class_name).is_empty():
		type_name = String(prop.class_name)
	elif prop.hint == PROPERTY_HINT_RESOURCE_TYPE:
		type_name = String(prop.hint_string).split(",")[0].strip_edges()

	var current: Resource = content_item.get(prop_name)
	var row := HBoxContainer.new()

	var line_edit := LineEdit.new()
	line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_edit.placeholder_text = type_name + " 路径"
	line_edit.text = current.resource_path if current != null else ""
	line_edit.text_submitted.connect(_on_resource_path_submitted.bind(content_item, prop_name, line_edit, type_name))
	line_edit.focus_exited.connect(_on_resource_line_edit_focus_exited.bind(content_item, prop_name, line_edit, type_name))
	row.add_child(line_edit)

	var browse := Button.new()
	browse.text = "浏览"
	browse.pressed.connect(_on_resource_browse_pressed.bind(content_item, prop_name, line_edit, type_name))
	row.add_child(browse)

	var clear := Button.new()
	clear.text = "清空"
	clear.pressed.connect(_on_resource_clear_pressed.bind(content_item, prop_name, line_edit))
	row.add_child(clear)

	return row


func _apply_range_hint(spin: SpinBox, hint_string: String, default_step: float) -> void:
	spin.min_value = -999999.0
	spin.max_value = 999999.0
	spin.step = default_step
	if hint_string.is_empty():
		return
	var parts := hint_string.split(",")
	if parts.size() >= 2:
		spin.min_value = parts[0].to_float()
		spin.max_value = parts[1].to_float()
	if parts.size() >= 3 and parts[2].to_float() > 0.0:
		spin.step = parts[2].to_float()
	for part in parts:
		var token := part.strip_edges()
		if token == "or_greater":
			spin.allow_greater = true
		elif token == "or_less":
			spin.allow_lesser = true


func _parse_enum_hint(hint_string: String, labels: Array[String], values: Array[int]) -> void:
	var parts := hint_string.split(",")
	for i in parts.size():
		var part := parts[i].strip_edges()
		if part.is_empty():
			continue
		if part.contains(":"):
			var left := part.get_slice(":", 0).strip_edges()
			var right := part.substr(part.find(":") + 1).strip_edges()
			if right.is_valid_int():
				labels.append(left)
				values.append(right.to_int())
			elif left.is_valid_int():
				values.append(left.to_int())
				labels.append(right)
			else:
				labels.append(part)
				values.append(i)
		else:
			labels.append(part)
			values.append(i)


func _on_content_modified() -> void:
	content_changed.emit(content)


func _on_content_commit() -> void:
	if content != null:
		content_committed.emit(content)


func _on_writer_button_pressed() -> void:
	writer_mode_requested.emit()


func _on_property_bool_changed(value: bool, content_item: GalContent, prop_name: String) -> void:
	content_item.set(prop_name, value)
	_on_content_modified()


func _on_property_int_changed(value: float, content_item: GalContent, prop_name: String) -> void:
	content_item.set(prop_name, int(value))
	_on_content_modified()


func _on_property_float_changed(value: float, content_item: GalContent, prop_name: String) -> void:
	content_item.set(prop_name, value)
	_on_content_modified()


func _on_property_text_changed(value: String, content_item: GalContent, prop_name: String) -> void:
	content_item.set(prop_name, value)
	_on_content_modified()


func _on_property_text_edit_changed(content_item: GalContent, prop_name: String, text_edit: TextEdit) -> void:
	content_item.set(prop_name, text_edit.text)
	_on_content_modified()


func _on_property_color_changed(color: Color, content_item: GalContent, prop_name: String) -> void:
	content_item.set(prop_name, color)
	_on_content_modified()


func _on_property_vector2_changed(_value: float, content_item: GalContent, prop_name: String, spin_x: SpinBox, spin_y: SpinBox) -> void:
	content_item.set(prop_name, Vector2(spin_x.value, spin_y.value))
	_on_content_modified()


func _on_property_enum_changed(index: int, content_item: GalContent, prop_name: String, values: Array[int]) -> void:
	if index < 0 or index >= values.size():
		return
	content_item.set(prop_name, values[index])
	_on_content_modified()


func _on_resource_path_submitted(path: String, content_item: GalContent, prop_name: String, line_edit: LineEdit, type_name: String) -> void:
	var trimmed := path.strip_edges()
	if trimmed.is_empty():
		content_item.set(prop_name, null)
		_on_content_modified()
		return
	if not ResourceLoader.exists(trimmed):
		line_edit.modulate = Color(1.0, 0.5, 0.5)
		return
	var res := ResourceLoader.load(trimmed)
	if res == null or not _is_resource_type(res, type_name):
		line_edit.modulate = Color(1.0, 0.5, 0.5)
		return
	line_edit.modulate = Color.WHITE
	line_edit.text = res.resource_path
	content_item.set(prop_name, res)
	_on_content_modified()


func _on_resource_line_edit_focus_exited(content_item: GalContent, prop_name: String, line_edit: LineEdit, type_name: String) -> void:
	_on_resource_path_submitted(line_edit.text, content_item, prop_name, line_edit, type_name)


func _on_resource_browse_pressed(content_item: GalContent, prop_name: String, line_edit: LineEdit, type_name: String) -> void:
	# 图片类资源优先弹出 GalTalk 图片选择器；加载失败时回退到普通文件对话框
	if type_name == "Texture2D" and _open_image_picker(content_item, prop_name, line_edit, type_name):
		return
	var dlg := FileDialog.new()
	dlg.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dlg.access = FileDialog.ACCESS_RESOURCES
	dlg.title = "选择 " + (type_name if not type_name.is_empty() else "资源")
	dlg.filters = PackedStringArray([_filters_for_type(type_name)])
	var current_path := line_edit.text.strip_edges()
	if not current_path.is_empty() and ResourceLoader.exists(current_path):
		dlg.current_path = current_path
	dlg.file_selected.connect(_on_resource_file_selected.bind(content_item, prop_name, line_edit, type_name))
	dlg.canceled.connect(dlg.queue_free)
	add_child(dlg)
	dlg.popup_centered(Vector2i(720, 480))


func _open_image_picker(content_item: GalContent, prop_name: String, line_edit: LineEdit, type_name: String) -> bool:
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
	add_child(picker)
	picker.connect("image_selected", _on_picker_image_selected.bind(content_item, prop_name, line_edit, type_name, picker))
	picker.close_requested.connect(picker.queue_free)
	picker.call("open_picker", line_edit.text.strip_edges())
	return true


func _on_picker_image_selected(path: String, content_item: GalContent, prop_name: String, line_edit: LineEdit, type_name: String, picker: Window) -> void:
	if picker != null and is_instance_valid(picker):
		picker.queue_free()
	if line_edit == null or not is_instance_valid(line_edit):
		return
	line_edit.text = path
	_on_resource_path_submitted(path, content_item, prop_name, line_edit, type_name)


func _on_resource_file_selected(path: String, content_item: GalContent, prop_name: String, line_edit: LineEdit, type_name: String) -> void:
	line_edit.text = path
	_on_resource_path_submitted(path, content_item, prop_name, line_edit, type_name)


func _on_resource_clear_pressed(content_item: GalContent, prop_name: String, line_edit: LineEdit) -> void:
	line_edit.text = ""
	content_item.set(prop_name, null)
	_on_content_modified()


func _filters_for_type(type_name: String) -> String:
	match type_name:
		"Texture2D":
			return "*.png, *.jpg, *.jpeg, *.webp, *.svg, *.bmp"
		"AudioStream":
			return "*.ogg, *.wav, *.mp3"
	return "*.tres, *.res"


func _is_resource_type(res: Resource, type_name: String) -> bool:
	if res == null:
		return false
	if type_name.is_empty():
		return true
	if ClassDB.class_exists(type_name):
		return res.is_class(type_name)
	var script := res.get_script() as Script
	while script != null:
		if script.get_global_name() == StringName(type_name):
			return true
		script = script.get_base_script() as Script
	return false
