@icon("res://addons/gal_talk/asset/icon/icon_talkList_window.png")
class_name GalChapterBodyEditor extends PanelContainer
## GalTalk 独立编辑器的章节内容列表（Body Items）查看器。
## 只负责显示 GalChapter.body 的条目列表并支持添加、选中、上移/下移/复制/删除；
## 单个条目的属性编辑由 ChapterBodyItemEditor 负责。
## 仅使用 Godot 内置 API 与 addons/gal_talk 内部资源，不依赖其它插件或项目代码。

## 章节内容列表发生结构性修改时发出
signal chapter_changed()
## 选中的条目索引变化时发出；没有选中时为 -1
signal item_selected(index: int)
## 条目的属性被内联编辑（双击文本输入、双击背景选择图片）时发出
signal content_edited(index: int)
## 一次内联编辑完成时发出（用于立即自动保存）
signal content_commit_requested()

const IMAGE_PICKER_SCENE_PATH := "res://addons/gal_talk/scene/editor/node/ImagePicker.tscn"
const IMAGE_FILTERS := "*.png, *.jpg, *.jpeg, *.webp, *.svg, *.bmp, *.tga"

## 可添加的基础内容类型：文本、背景、添加角色、移除角色、等待
const BASIC_CONTENT_CLASSES: Array[Script] = [
	preload("res://addons/gal_talk/script/content/GalTextContent.gd"),
	preload("res://addons/gal_talk/script/content/GalBgContent.gd"),
	preload("res://addons/gal_talk/script/content/GalAddCharacterContent.gd"),
	preload("res://addons/gal_talk/script/content/GalRemoveCharacterContent.gd"),
	preload("res://addons/gal_talk/script/content/GalWaitContent.gd"),
]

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

const TYPE_ICONS := {
	"TextContent": preload("res://addons/gal_talk/asset/icon/icon_talk.png"),
	"BgContent": preload("res://addons/gal_talk/asset/icon/icon_background.png"),
	"AddCharacterContent": preload("res://addons/gal_talk/asset/icon/icon_role.png"),
	"RemoveCharacterContent": preload("res://addons/gal_talk/asset/icon/icon_role.png"),
	"MoveCharacterContent": preload("res://addons/gal_talk/asset/icon/icon_role.png"),
	"ScaleCharacterContent": preload("res://addons/gal_talk/asset/icon/icon_role.png"),
	"TogetherContent": preload("res://addons/gal_talk/asset/icon/icon_talkList_window.png"),
	"WaitContent": preload("res://addons/gal_talk/asset/icon/icon_run.png"),
	"MusicContent": preload("res://addons/gal_talk/asset/icon/icon_music.png"),
	"SoundContent": preload("res://addons/gal_talk/asset/icon/icon_sound.png"),
	"SignalContent": preload("res://addons/gal_talk/asset/icon/icon_run.png"),
	"HideTextContent": preload("res://addons/gal_talk/asset/icon/icon_background.png"),
	"EffectContent": preload("res://addons/gal_talk/asset/icon/icon_run.png"),
	"FadeContent": preload("res://addons/gal_talk/asset/icon/icon_background.png"),
	"ShakeContent": preload("res://addons/gal_talk/asset/icon/icon_run.png"),
	"CgContent": preload("res://addons/gal_talk/asset/icon/icon_scence.png"),
	"FlashEffect": preload("res://addons/gal_talk/asset/icon/icon_run.png"),
	"ZoomEffect": preload("res://addons/gal_talk/asset/icon/icon_scence.png"),
}

## 要编辑的章节资源；在检查器中指定后会立即刷新
@export var chapter: GalChapter:
	set(value):
		if chapter == value:
			return
		chapter = value
		if is_inside_tree():
			refresh()

var _selected_index := -1
var _item_buttons: Array[Button] = []
## 正在内联编辑文本的条目索引（未编辑时为 -1）
var _editing_index := -1
var _inline_editor: Control = null
var _inline_text_edit: TextEdit = null
var _edit_original_text := ""

@onready var _add_menu: MenuButton = $VBoxContainer/Toolbar/AddMenu
@onready var _move_up_button: Button = $VBoxContainer/Toolbar/MoveUp
@onready var _move_down_button: Button = $VBoxContainer/Toolbar/MoveDown
@onready var _duplicate_button: Button = $VBoxContainer/Toolbar/Duplicate
@onready var _delete_button: Button = $VBoxContainer/Toolbar/Delete
@onready var _item_scroll: ScrollContainer = $VBoxContainer/ItemScroll
@onready var _item_list: VBoxContainer = $VBoxContainer/ItemScroll/ItemList
@onready var _add_menu_bottom: MenuButton = $VBoxContainer/AddMenuBottom


func _ready() -> void:
	_setup_add_menu(_add_menu)
	_setup_add_menu(_add_menu_bottom)
	_move_up_button.pressed.connect(_on_move_up_pressed)
	_move_down_button.pressed.connect(_on_move_down_pressed)
	_duplicate_button.pressed.connect(_on_duplicate_pressed)
	_delete_button.pressed.connect(_on_delete_pressed)
	refresh()


func _setup_add_menu(menu: MenuButton) -> void:
	var popup := menu.get_popup()
	for i in BASIC_CONTENT_CLASSES.size():
		var script := BASIC_CONTENT_CLASSES[i]
		var type_name := _script_display_name(script)
		var label := TYPE_NAMES.get(type_name, type_name)
		var icon: Texture2D = TYPE_ICONS.get(type_name, null)
		if icon != null:
			popup.add_icon_item(icon, label, i)
		else:
			popup.add_item(label, i)
	popup.id_pressed.connect(_on_add_menu_id_pressed)


## 设置正在编辑的章节；传入 null 清空
func set_chapter(new_chapter: GalChapter) -> void:
	# 通过 chapter 的 setter 统一进入 refresh()，避免直接递归
	if chapter != new_chapter:
		chapter = new_chapter
		return
	if is_inside_tree():
		refresh()


## 重新读取章节内容并重建列表
func refresh() -> void:
	_selected_index = -1
	_refresh_item_list()
	item_selected.emit(-1)


## 选中指定索引的内容项，并发出 item_selected 信号
func select_index(index: int) -> void:
	var body_size := _body_size()
	if index < 0 or index >= body_size:
		index = -1
	_selected_index = index
	_update_item_highlight()
	_update_toolbar_state()
	_scroll_selected_into_view()
	item_selected.emit(_selected_index)


## 返回当前选中的索引（无选中为 -1）
func get_selected_index() -> int:
	return _selected_index


## 返回当前选中的内容（无选中为 null）
func get_selected_content() -> GalContent:
	if chapter == null or _selected_index < 0 or _selected_index >= chapter.body.size():
		return null
	return chapter.body[_selected_index]


## 条目属性被外部编辑后，原地刷新列表摘要文字
func update_summary() -> void:
	if chapter != null and _item_buttons.size() == chapter.body.size():
		for i in chapter.body.size():
			_item_buttons[i].text = "[%d] %s" % [i, _content_summary(chapter.body[i])]
	_update_toolbar_state()


func _scroll_selected_into_view() -> void:
	if _selected_index < 0 or _selected_index >= _item_buttons.size():
		return
	if _editing_index == _selected_index and _inline_editor != null and is_instance_valid(_inline_editor):
		call_deferred("_ensure_item_visible", _inline_editor)
		return
	var btn := _item_buttons[_selected_index]
	if not btn.visible:
		return
	call_deferred("_ensure_item_visible", btn)


func _ensure_item_visible(control: Control) -> void:
	if is_instance_valid(control) and control.is_inside_tree():
		_item_scroll.ensure_control_visible(control)


# region 列表

func _body_size() -> int:
	if chapter == null:
		return 0
	return chapter.body.size()


func _refresh_item_list() -> void:
	_cleanup_inline_edit()
	for child in _item_list.get_children():
		_item_list.remove_child(child)
		child.queue_free()
	_item_buttons.clear()

	if chapter == null:
		_add_list_hint("请选择章节")
		_update_toolbar_state()
		return
	if chapter.body.is_empty():
		_add_empty_state()
		_update_toolbar_state()
		return

	if _selected_index >= chapter.body.size():
		_selected_index = chapter.body.size() - 1

	for i in chapter.body.size():
		var content := chapter.body[i]
		var btn := Button.new()
		btn.flat = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.clip_text = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.text = "[%d] %s" % [i, _content_summary(content)]
		var icon: Texture2D = _content_icon(content)
		if icon != null:
			btn.icon = icon
		btn.pressed.connect(_on_item_pressed.bind(i))
		btn.gui_input.connect(_on_item_gui_input.bind(i))
		_item_list.add_child(btn)
		_item_buttons.append(btn)

	_update_item_highlight()
	_update_toolbar_state()


func _add_list_hint(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = Color(1, 1, 1, 0.6)
	_item_list.add_child(label)


func _add_empty_state() -> void:
	_add_list_hint("章节内容为空")
	var add_button := Button.new()
	add_button.text = "＋ 添加第一条内容"
	add_button.icon = TYPE_ICONS.get("TextContent", null)
	add_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_button.pressed.connect(_on_empty_add_pressed)
	_item_list.add_child(add_button)


func _on_empty_add_pressed() -> void:
	_add_menu.show_popup()


func _update_item_highlight() -> void:
	for i in _item_buttons.size():
		var btn := _item_buttons[i]
		btn.self_modulate = Color(1.0, 0.78, 0.35) if i == _selected_index else Color.WHITE


func _update_toolbar_state() -> void:
	var has_selection := _selected_index >= 0 and _selected_index < _body_size()
	_move_up_button.disabled = not has_selection or _selected_index <= 0
	_move_down_button.disabled = not has_selection or _selected_index >= _body_size() - 1
	_duplicate_button.disabled = not has_selection
	_delete_button.disabled = not has_selection
	_add_menu.disabled = chapter == null
	_add_menu_bottom.disabled = chapter == null


func _script_display_name(script: Script) -> String:
	if script == null:
		return "Unknown"
	var global_name := script.get_global_name()
	if global_name != &"":
		return String(global_name)
	return script.resource_path.get_file().get_basename()


func _content_type_name(content: GalContent) -> String:
	if content == null:
		return "空内容"
	var script := content.get_script() as Script
	return _script_display_name(script)


func _content_icon(content: GalContent) -> Texture2D:
	return TYPE_ICONS.get(_content_type_name(content), null)


func _content_summary(content: GalContent) -> String:
	if content == null:
		return "空内容"
	var type_name := _content_type_name(content)
	if content is TextContent:
		var t := content as TextContent
		var preview := t.text.replace("\n", " ")
		if preview.length() > 16:
			preview = preview.substr(0, 16) + "…"
		return "文本：" + preview
	if content is BgContent:
		var bg := content as BgContent
		return "换背景：" + _resource_file_name(bg.bg)
	if content is AddCharacterContent:
		var add_c := content as AddCharacterContent
		var char_name := "未指定"
		if add_c.character != null:
			char_name = add_c.character.name
		return "添加角色：" + char_name
	if content is RemoveCharacterContent:
		return "移除角色" + ("（全部）" if (content as RemoveCharacterContent).remove_all else "")
	if content is MoveCharacterContent:
		return "移动角色"
	if content is ScaleCharacterContent:
		return "缩放角色（x%.2f）" % (content as ScaleCharacterContent).multiplier
	if content is WaitContent:
		return "等待 %.2f 秒" % (content as WaitContent).seconds
	if content is MusicContent:
		var music := content as MusicContent
		if music.stop or music.stream == null:
			return "音乐：停止"
		return "音乐：" + _resource_file_name(music.stream)
	if content is SoundContent:
		return "音效：" + _resource_file_name((content as SoundContent).stream)
	if content is SignalContent:
		return "信号：" + (content as SignalContent).event_name
	if content is HideTextContent:
		return "隐藏文本"
	if content is FadeContent:
		return "全屏转场"
	if content is ShakeContent:
		return "震动"
	if content is CgContent:
		return "CG：" + _resource_file_name((content as CgContent).texture)
	if content is TogetherContent:
		return "组合（%d 项）" % (content as TogetherContent).contents.size()
	if content is EffectContent:
		return "特效：" + TYPE_NAMES.get(type_name, type_name)
	return type_name


func _resource_file_name(res: Resource) -> String:
	if res == null:
		return "未指定"
	if res.resource_path.is_empty():
		return "（内嵌资源）"
	return res.resource_path.get_file()


# endregion


# region 列表操作

func _on_item_pressed(index: int) -> void:
	select_index(index)


# region 双击快捷编辑（文本内联输入 / 背景图片选择器）

func _on_item_gui_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		_activate_item(index)


## 双击条目：文本直接在列表内出现输入框编辑；背景直接打开图片选择器
func _activate_item(index: int) -> void:
	if chapter == null or index < 0 or index >= chapter.body.size():
		return
	select_index(index)
	var item := chapter.body[index]
	if item is TextContent:
		_begin_text_inline_edit(index)
	elif item is BgContent:
		_open_bg_picker(index)


# region 文本内联编辑

func _begin_text_inline_edit(index: int) -> void:
	if chapter == null or index < 0 or index >= chapter.body.size() or index >= _item_buttons.size():
		return
	var item := chapter.body[index]
	if not (item is TextContent):
		return
	if _editing_index == index and _inline_text_edit != null and is_instance_valid(_inline_text_edit):
		_focus_inline_edit()
		return
	if _editing_index >= 0:
		_end_text_inline_edit(true)
	var text_content := item as TextContent
	var button := _item_buttons[index]

	var container := PanelContainer.new()
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vbox := VBoxContainer.new()
	container.add_child(vbox)

	var edit := TextEdit.new()
	edit.custom_minimum_size = Vector2(0, 72)
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.text = text_content.text
	edit.text_changed.connect(_on_inline_text_changed.bind(edit))
	edit.focus_exited.connect(_on_inline_focus_exited.bind(edit))
	edit.gui_input.connect(_on_inline_gui_input.bind(edit))
	vbox.add_child(edit)

	var hint := Label.new()
	hint.text = "文本编辑中：Ctrl+Enter 完成，Esc 取消"
	hint.modulate = Color(1, 1, 1, 0.55)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(hint)

	_editing_index = index
	_edit_original_text = text_content.text
	_inline_editor = container
	_inline_text_edit = edit
	button.visible = false
	_item_list.add_child(container)
	_item_list.move_child(container, button.get_index() + 1)
	_ensure_item_visible(container)
	call_deferred("_focus_inline_edit")


func _focus_inline_edit() -> void:
	if _inline_text_edit == null or not is_instance_valid(_inline_text_edit):
		return
	_inline_text_edit.grab_focus()
	var lines := _inline_text_edit.get_line_count()
	if lines > 0:
		var last := lines - 1
		_inline_text_edit.set_caret_line(last)
		_inline_text_edit.set_caret_column(_inline_text_edit.get_line(last).length())


func _edited_content() -> GalContent:
	if chapter == null or _editing_index < 0 or _editing_index >= chapter.body.size():
		return null
	return chapter.body[_editing_index]


func _on_inline_text_changed(edit: TextEdit) -> void:
	if edit != _inline_text_edit or _editing_index < 0:
		return
	var item := _edited_content()
	if item is TextContent:
		(item as TextContent).text = edit.text
		update_summary()
		content_edited.emit(_editing_index)


func _on_inline_focus_exited(edit: TextEdit) -> void:
	if edit != _inline_text_edit:
		return
	_end_text_inline_edit(true)


func _on_inline_gui_input(event: InputEvent, edit: TextEdit) -> void:
	if edit != _inline_text_edit or not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_ESCAPE:
		edit.accept_event()
		_end_text_inline_edit(false)
	elif (key_event.keycode == KEY_ENTER or key_event.keycode == KEY_KP_ENTER) and (key_event.ctrl_pressed or key_event.meta_pressed):
		edit.accept_event()
		_end_text_inline_edit(true)


func _end_text_inline_edit(commit: bool) -> void:
	if _editing_index < 0:
		return
	var index := _editing_index
	var item := _edited_content()
	var edit := _inline_text_edit
	var editor := _inline_editor
	# 先清空状态，避免移除节点触发 focus_exited 时递归进入
	_editing_index = -1
	_inline_text_edit = null
	_inline_editor = null
	if not commit and item is TextContent and edit != null and is_instance_valid(edit):
		(item as TextContent).text = _edit_original_text
		update_summary()
	if edit != null and is_instance_valid(edit) and edit.has_focus():
		edit.release_focus()
	if editor != null and is_instance_valid(editor):
		if editor.get_parent() != null:
			editor.get_parent().remove_child(editor)
		editor.queue_free()
	if index >= 0 and index < _item_buttons.size() and is_instance_valid(_item_buttons[index]):
		_item_buttons[index].visible = true
	if index >= 0 and index < _body_size():
		content_edited.emit(index)
		if commit:
			content_commit_requested.emit()


## 列表重建前清理内联编辑控件（保留已输入到内容中的文本，不发出信号）
func _cleanup_inline_edit() -> void:
	if _editing_index < 0 and _inline_editor == null:
		return
	var editor := _inline_editor
	_editing_index = -1
	_inline_editor = null
	_inline_text_edit = null
	if editor != null and is_instance_valid(editor):
		if editor.get_parent() != null:
			editor.get_parent().remove_child(editor)
		editor.queue_free()


# endregion


# region 背景图片选择器

func _open_bg_picker(index: int) -> void:
	if chapter == null or index < 0 or index >= chapter.body.size():
		return
	var item := chapter.body[index]
	if not (item is BgContent):
		return
	var bg_content := item as BgContent
	var current_path := bg_content.bg.resource_path if bg_content.bg != null else ""
	if _try_open_image_picker(index, bg_content, current_path):
		return
	_open_bg_file_dialog(index, bg_content, current_path)


func _try_open_image_picker(index: int, bg_content: BgContent, current_path: String) -> bool:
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
	picker.connect("image_selected", _on_bg_picker_selected.bind(index, bg_content, picker))
	picker.close_requested.connect(picker.queue_free)
	picker.call("open_picker", current_path)
	return true


func _on_bg_picker_selected(path: String, index: int, bg_content: BgContent, picker: Window) -> void:
	if picker != null and is_instance_valid(picker):
		picker.queue_free()
	_apply_bg_texture(index, bg_content, path)


func _open_bg_file_dialog(index: int, bg_content: BgContent, current_path: String) -> void:
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_RESOURCES
	dialog.title = "选择背景图片"
	dialog.filters = PackedStringArray([IMAGE_FILTERS])
	if not current_path.is_empty() and ResourceLoader.exists(current_path):
		dialog.current_path = current_path
	dialog.file_selected.connect(_on_bg_file_selected.bind(index, bg_content, dialog))
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(760, 500))


func _on_bg_file_selected(path: String, index: int, bg_content: BgContent, dialog: FileDialog) -> void:
	if dialog != null and is_instance_valid(dialog):
		dialog.queue_free()
	_apply_bg_texture(index, bg_content, path)


func _apply_bg_texture(index: int, bg_content: BgContent, path: String) -> bool:
	var trimmed := path.strip_edges()
	if trimmed.is_empty() or bg_content == null or not ResourceLoader.exists(trimmed):
		return false
	var res := ResourceLoader.load(trimmed)
	if not (res is Texture2D):
		return false
	bg_content.bg = res as Texture2D
	update_summary()
	content_edited.emit(index)
	content_commit_requested.emit()
	return true


# endregion


# endregion


func _on_add_menu_id_pressed(id: int) -> void:
	if chapter == null or id < 0 or id >= BASIC_CONTENT_CLASSES.size():
		return
	var script := BASIC_CONTENT_CLASSES[id]
	var content := script.new() as GalContent
	if content == null:
		return
	var insert_at := chapter.body.size()
	if _selected_index >= 0 and _selected_index < chapter.body.size():
		insert_at = _selected_index + 1
	chapter.body.insert(insert_at, content)
	_selected_index = insert_at
	_refresh_item_list()
	_update_toolbar_state()
	_scroll_selected_into_view()
	chapter_changed.emit()
	item_selected.emit(_selected_index)


func _on_move_up_pressed() -> void:
	_move_selected(-1)


func _on_move_down_pressed() -> void:
	_move_selected(1)


func _move_selected(delta: int) -> void:
	if chapter == null:
		return
	var target := _selected_index + delta
	if _selected_index < 0 or _selected_index >= chapter.body.size():
		return
	if target < 0 or target >= chapter.body.size():
		return
	var tmp := chapter.body[_selected_index]
	chapter.body[_selected_index] = chapter.body[target]
	chapter.body[target] = tmp
	_selected_index = target
	_refresh_item_list()
	_update_toolbar_state()
	_scroll_selected_into_view()
	chapter_changed.emit()
	item_selected.emit(_selected_index)


func _on_duplicate_pressed() -> void:
	if chapter == null or _selected_index < 0 or _selected_index >= chapter.body.size():
		return
	var source := chapter.body[_selected_index]
	if source == null:
		return
	var copy := source.duplicate() as GalContent
	if copy == null:
		return
	var insert_at := _selected_index + 1
	chapter.body.insert(insert_at, copy)
	_selected_index = insert_at
	_refresh_item_list()
	_update_toolbar_state()
	_scroll_selected_into_view()
	chapter_changed.emit()
	item_selected.emit(_selected_index)


func _on_delete_pressed() -> void:
	if chapter == null or _selected_index < 0 or _selected_index >= chapter.body.size():
		return
	var remove_at := _selected_index
	chapter.body.remove_at(remove_at)
	if chapter.body.is_empty():
		_selected_index = -1
	else:
		_selected_index = mini(remove_at, chapter.body.size() - 1)
	_refresh_item_list()
	_update_toolbar_state()
	_scroll_selected_into_view()
	chapter_changed.emit()
	item_selected.emit(_selected_index)


# endregion
