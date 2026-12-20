@icon("res://addons/gal_talk/asset/icon/icon_writer.png")
class_name GalTextEditor extends PanelContainer
## GalTalk 作家模式的剧本卡片编辑器。
## 将 GalChapter.body 中的文本与背景内容显示为卡片：
## - 文本卡片：点击角色名（或“变更角色名称或无角色名称”）切换说话角色 / 旁白 / 自动 / 自定义名称，
##   下方 TextEdit 直接编辑台词文本。
## - 背景卡片：点击“更改背景”选择图片替换背景，支持清除背景。
## - 其它内容：以只读提示行显示摘要，请在“通用”模式中编辑。
## 仅使用 Godot 内置 API 与 addons/gal_talk 内部资源，不依赖其它插件或项目代码。

## 剧本内容被修改或章节内容数量变化时发出
signal chapter_changed(chapter: GalChapter)
## 一次编辑操作完成时发出（例如文本框失去焦点），用于立即自动保存
signal edit_committed(chapter: GalChapter)

const SPEAKER_ICON: Texture2D = preload("res://addons/gal_talk/asset/icon/icon_role.png")
const BG_ICON: Texture2D = preload("res://addons/gal_talk/asset/icon/icon_background.png")
const IMAGE_FILTERS := "*.png, *.jpg, *.jpeg, *.webp, *.svg, *.bmp, *.tga"
const IMAGE_PICKER_SCENE_PATH := "res://addons/gal_talk/scene/editor/node/ImagePicker.tscn"

const SPEAKER_MENU_AUTO := 0
const SPEAKER_MENU_NARRATION := 1
const SPEAKER_MENU_LEFT := 2
const SPEAKER_MENU_RIGHT := 3
const SPEAKER_MENU_CENTER := 4
const SPEAKER_MENU_CUSTOM := 5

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

## 要编辑的章节资源；在检查器中指定或赋值后会立即刷新
@export var chapter: GalChapter:
	set(value):
		if chapter == value:
			return
		chapter = value
		_scroll_to_top = true
		if is_inside_tree():
			refresh()

var _scroll_to_top := false

@onready var _scroll: ScrollContainer = $VBoxContainer/ScrollContainer
@onready var _content_list: VBoxContainer = $VBoxContainer/ScrollContainer/ContentList
@onready var _add_text_button: Button = $VBoxContainer/Toolbar/AddTextButton
@onready var _add_bg_button: Button = $VBoxContainer/Toolbar/AddBgButton
@onready var _status_label: Label = $VBoxContainer/Toolbar/StatusLabel


func _ready() -> void:
	_add_text_button.pressed.connect(_on_add_text_pressed)
	_add_bg_button.pressed.connect(_on_add_bg_pressed)
	refresh()


## 设置正在编辑的章节；传入 null 清空
func set_chapter(new_chapter: GalChapter) -> void:
	if chapter != new_chapter:
		chapter = new_chapter
		return
	if is_inside_tree():
		_scroll_to_top = true
		refresh()


## 重新读取章节内容并重建卡片列表
func refresh() -> void:
	var saved_scroll := _scroll.scroll_vertical
	for child in _content_list.get_children():
		_content_list.remove_child(child)
		child.queue_free()

	if chapter == null:
		_add_hint("从左侧文件树双击章节文件开始编辑")
		_add_hint("文本与背景内容将在这里以剧本卡片形式显示")
		_update_toolbar_state()
		_restore_scroll(saved_scroll)
		return

	var state := {
		"slots": {},
		"last_name": "",
		"last_slot": GalSlot.Slot.No,
	}
	var visible_count := 0
	for i in chapter.body.size():
		var content := chapter.body[i]
		if content is TextContent:
			_add_text_card(i, content as TextContent, _resolve_speaker(content as TextContent, state))
			visible_count += 1
		elif content is BgContent:
			_add_bg_card(i, content as BgContent)
			visible_count += 1
		elif content != null:
			_add_other_row(i, content)
			visible_count += 1
		_track_state(content, state)

	if chapter.body.is_empty():
		_add_hint("章节内容为空，可在下方点击“添加文本”或“添加背景”开始编写")
	elif visible_count == 0:
		_add_hint("章节中没有可显示的内容")

	_update_toolbar_state()
	_restore_scroll(saved_scroll)


## 返回章节中可直接编辑的文本 / 背景内容数量
func get_editable_count() -> int:
	if chapter == null:
		return 0
	var count := 0
	for content in chapter.body:
		if content is TextContent or content is BgContent:
			count += 1
	return count


# region 文本卡片

func _add_text_card(index: int, content: TextContent, speaker_name: String) -> void:
	var panel := PanelContainer.new()
	panel.name = "TextCard_%d" % index
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_list.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(header)

	var speaker_button := MenuButton.new()
	speaker_button.text = speaker_name
	speaker_button.icon = SPEAKER_ICON
	speaker_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	speaker_button.tooltip_text = "点击切换说话角色 / 旁白 / 自动"
	speaker_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(speaker_button)
	_setup_speaker_menu(speaker_button, content)

	var change_button := Button.new()
	change_button.text = "变更角色名称或无角色名称"
	change_button.tooltip_text = "选择说话角色、旁白（无角色名称）或自动"
	header.add_child(change_button)
	change_button.pressed.connect(speaker_button.show_popup)

	var text_edit := TextEdit.new()
	text_edit.custom_minimum_size = Vector2(0, 100)
	text_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text_edit.placeholder_text = "在这里输入对话文本…"
	text_edit.text = content.text
	vbox.add_child(text_edit)
	text_edit.text_changed.connect(_on_text_edit_changed.bind(text_edit, content))
	text_edit.focus_exited.connect(_on_text_edit_focus_exited)


func _setup_speaker_menu(button: MenuButton, content: TextContent) -> void:
	var popup := button.get_popup()
	popup.clear()
	var checked_id := _current_speaker_menu_id(content)
	var entries: Array = [
		["自动（沿用上一个角色）", SPEAKER_MENU_AUTO],
		["旁白（无角色名称）", SPEAKER_MENU_NARRATION],
		null,
		["左侧角色", SPEAKER_MENU_LEFT],
		["右侧角色", SPEAKER_MENU_RIGHT],
		["中间角色", SPEAKER_MENU_CENTER],
		null,
		["自定义名称…", SPEAKER_MENU_CUSTOM],
	]
	for entry in entries:
		if entry == null:
			popup.add_separator()
			continue
		popup.add_radio_check_item(entry[0], entry[1])
		if entry[1] == checked_id:
			popup.set_item_checked(popup.item_count - 1, true)
	popup.id_pressed.connect(_on_speaker_menu_id_pressed.bind(content))


func _current_speaker_menu_id(content: TextContent) -> int:
	if content == null:
		return SPEAKER_MENU_AUTO
	if not content.speaker_override.is_empty():
		return SPEAKER_MENU_CUSTOM
	match content.slot:
		GalSlot.Slot.Auto: return SPEAKER_MENU_AUTO
		GalSlot.Slot.No: return SPEAKER_MENU_NARRATION
		GalSlot.Slot.Left: return SPEAKER_MENU_LEFT
		GalSlot.Slot.Right: return SPEAKER_MENU_RIGHT
		GalSlot.Slot.Center: return SPEAKER_MENU_CENTER
	return SPEAKER_MENU_AUTO


func _on_speaker_menu_id_pressed(id: int, content: TextContent) -> void:
	if content == null:
		return
	match id:
		SPEAKER_MENU_AUTO:
			content.slot = GalSlot.Slot.Auto
			content.speaker_override = ""
		SPEAKER_MENU_NARRATION:
			content.slot = GalSlot.Slot.No
			content.speaker_override = ""
		SPEAKER_MENU_LEFT:
			content.slot = GalSlot.Slot.Left
			content.speaker_override = ""
		SPEAKER_MENU_RIGHT:
			content.slot = GalSlot.Slot.Right
			content.speaker_override = ""
		SPEAKER_MENU_CENTER:
			content.slot = GalSlot.Slot.Center
			content.speaker_override = ""
		SPEAKER_MENU_CUSTOM:
			_open_custom_speaker_dialog(content)
			return
		_:
			return
	_notify_changed()
	call_deferred("refresh")


func _open_custom_speaker_dialog(content: TextContent) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "自定义角色名称"
	dialog.ok_button_text = "确定"
	dialog.add_cancel_button("取消")

	var line_edit := LineEdit.new()
	line_edit.custom_minimum_size = Vector2(260, 0)
	line_edit.placeholder_text = "留空则恢复为按槽位自动决定"
	line_edit.text = content.speaker_override
	dialog.add_child(line_edit)

	dialog.confirmed.connect(_on_custom_speaker_confirmed.bind(content, line_edit))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()
	line_edit.grab_focus()


func _on_custom_speaker_confirmed(content: TextContent, line_edit: LineEdit) -> void:
	if content == null:
		return
	content.speaker_override = line_edit.text.strip_edges()
	_notify_changed()
	call_deferred("refresh")


func _on_text_edit_changed(text_edit: TextEdit, content: TextContent) -> void:
	if text_edit == null or content == null:
		return
	content.text = text_edit.text
	_notify_changed()


func _on_text_edit_focus_exited() -> void:
	if chapter != null:
		edit_committed.emit(chapter)


# endregion


# region 背景卡片

func _add_bg_card(index: int, content: BgContent) -> void:
	var panel := PanelContainer.new()
	panel.name = "BgCard_%d" % index
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_list.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(header)

	var change_button := Button.new()
	change_button.text = "更改背景"
	change_button.icon = BG_ICON
	change_button.tooltip_text = "选择一张图片作为该条内容的背景"
	change_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(change_button)

	var clear_button := Button.new()
	clear_button.text = "清除"
	clear_button.tooltip_text = "清除该背景（设为空）"
	clear_button.disabled = content.bg == null
	header.add_child(clear_button)

	if content.bg != null:
		var preview := TextureRect.new()
		preview.custom_minimum_size = Vector2(0, 150)
		preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preview.texture = content.bg
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vbox.add_child(preview)
	else:
		var center := CenterContainer.new()
		center.custom_minimum_size = Vector2(0, 150)
		center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.add_child(center)
		var empty_label := Label.new()
		empty_label.text = "未设置背景"
		empty_label.modulate = Color(1, 1, 1, 0.5)
		center.add_child(empty_label)

	change_button.pressed.connect(_on_change_bg_pressed.bind(content))
	clear_button.pressed.connect(_on_clear_bg_pressed.bind(content))


func _on_change_bg_pressed(content: BgContent) -> void:
	if content == null:
		return
	# 优先弹出 GalTalk 图片选择器；加载失败时回退到普通文件对话框
	if _open_image_picker(content):
		return
	_open_bg_file_dialog(content)


func _open_image_picker(content: BgContent) -> bool:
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
	picker.connect("image_selected", _on_picker_image_selected.bind(content, picker))
	picker.close_requested.connect(picker.queue_free)
	var current_path := ""
	if content.bg != null and not content.bg.resource_path.is_empty():
		current_path = content.bg.resource_path
	picker.call("open_picker", current_path)
	return true


func _on_picker_image_selected(path: String, content: BgContent, picker: Window) -> void:
	if picker != null and is_instance_valid(picker):
		picker.queue_free()
	_apply_bg_path(content, path)


func _open_bg_file_dialog(content: BgContent) -> void:
	var dialog := FileDialog.new()
	dialog.title = "选择背景图片"
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_RESOURCES
	dialog.filters = PackedStringArray([IMAGE_FILTERS])
	if content.bg != null and not content.bg.resource_path.is_empty():
		dialog.current_path = content.bg.resource_path
	dialog.file_selected.connect(_on_bg_file_selected.bind(content, dialog))
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(760, 500))


func _on_bg_file_selected(path: String, content: BgContent, dialog: FileDialog) -> void:
	if dialog != null and is_instance_valid(dialog):
		dialog.queue_free()
	_apply_bg_path(content, path)


func _apply_bg_path(content: BgContent, path: String) -> void:
	if content == null:
		return
	var texture := load(path) as Texture2D
	if texture == null:
		push_warning("GalTextEditor: 无法作为纹理加载：" + path)
		return
	content.bg = texture
	_notify_changed()
	call_deferred("refresh")


func _on_clear_bg_pressed(content: BgContent) -> void:
	if content == null:
		return
	content.bg = null
	_notify_changed()
	call_deferred("refresh")


# endregion


# region 其它内容

func _add_other_row(index: int, content: GalContent) -> void:
	var label := Label.new()
	label.name = "OtherRow_%d" % index
	label.text = "· [%d] %s（请在通用模式中编辑）" % [index, _content_summary(content)]
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.modulate = Color(1, 1, 1, 0.65)
	label.tooltip_text = "该内容类型在作家模式中仅作提示显示，切换到“通用”模式可编辑全部属性"
	_content_list.add_child(label)


func _add_hint(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.modulate = Color(1, 1, 1, 0.55)
	_content_list.add_child(label)


func _content_type_name(content: GalContent) -> String:
	if content == null:
		return "空内容"
	var script := content.get_script() as Script
	if script == null:
		return content.get_class()
	var global_name := script.get_global_name()
	if global_name != &"":
		return String(global_name)
	return script.resource_path.get_file().get_basename()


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
		return "换背景：" + _resource_file_name((content as BgContent).bg)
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
	return TYPE_NAMES.get(type_name, type_name)


func _resource_file_name(res: Resource) -> String:
	if res == null:
		return "未指定"
	if res.resource_path.is_empty():
		return "（内嵌资源）"
	return res.resource_path.get_file()


# endregion


# region 说话人解析（与 GalScene 的播放规则保持一致）

func _resolve_speaker(content: TextContent, state: Dictionary) -> String:
	var slots: Dictionary = state.slots
	var slot := content.slot
	var speaker := ""
	if slot == GalSlot.Slot.Auto:
		var last_name: String = state.last_name
		if not last_name.is_empty():
			speaker = last_name
		else:
			for key in slots:
				var candidate: String = slots[key]
				if not candidate.is_empty():
					speaker = candidate
					break
	elif GalSlot.is_side_slot(slot):
		if slots.has(slot):
			speaker = slots[slot]
			if not speaker.is_empty():
				state.last_name = speaker
				state.last_slot = slot
	if not content.speaker_override.is_empty():
		speaker = content.speaker_override
	if speaker.is_empty():
		if GalSlot.is_side_slot(slot):
			return _slot_fallback_name(slot) + "（无角色）"
		return "旁白"
	return speaker


func _slot_fallback_name(slot: int) -> String:
	match slot:
		GalSlot.Slot.Left: return "左侧角色"
		GalSlot.Slot.Right: return "右侧角色"
		GalSlot.Slot.Center: return "中间角色"
	return "旁白"


func _track_state(content: GalContent, state: Dictionary) -> void:
	if content == null:
		return
	var slots: Dictionary = state.slots
	if content is AddCharacterContent:
		var add_c := content as AddCharacterContent
		if add_c.character == null:
			return
		var slot := _resolve_add_slot(add_c.slot, slots)
		if not GalSlot.is_side_slot(slot):
			return
		slots[slot] = add_c.character.name
		state.last_name = add_c.character.name
		state.last_slot = slot
		return
	if content is RemoveCharacterContent:
		var rem_c := content as RemoveCharacterContent
		if rem_c.remove_all or rem_c.slot == GalSlot.Slot.No:
			slots.clear()
		elif rem_c.slot == GalSlot.Slot.Auto:
			if slots.has(GalSlot.Slot.Center):
				slots.erase(GalSlot.Slot.Center)
			elif slots.has(GalSlot.Slot.Right):
				slots.erase(GalSlot.Slot.Right)
			elif slots.has(GalSlot.Slot.Left):
				slots.erase(GalSlot.Slot.Left)
		elif GalSlot.is_side_slot(rem_c.slot):
			slots.erase(rem_c.slot)
		return


func _resolve_add_slot(slot: int, slots: Dictionary) -> int:
	if slot != GalSlot.Slot.Auto:
		return slot
	# Auto：Left → Right → Center；三个槽位都占用时顶替 Right。
	if not slots.has(GalSlot.Slot.Left):
		return GalSlot.Slot.Left
	if not slots.has(GalSlot.Slot.Right):
		return GalSlot.Slot.Right
	if not slots.has(GalSlot.Slot.Center):
		return GalSlot.Slot.Center
	return GalSlot.Slot.Right


# endregion


# region 工具栏与滚动

func _on_add_text_pressed() -> void:
	if chapter == null:
		return
	var content := TextContent.new()
	content.text = ""
	content.slot = GalSlot.Slot.Auto
	chapter.body.append(content)
	_notify_changed()
	refresh()
	call_deferred("_scroll_to_bottom")


func _on_add_bg_pressed() -> void:
	if chapter == null:
		return
	chapter.body.append(BgContent.new())
	_notify_changed()
	refresh()
	call_deferred("_scroll_to_bottom")


func _notify_changed() -> void:
	chapter_changed.emit(chapter)


func _update_toolbar_state() -> void:
	var has_chapter := chapter != null
	_add_text_button.disabled = not has_chapter
	_add_bg_button.disabled = not has_chapter
	if _status_label == null:
		return
	if not has_chapter:
		_status_label.text = "未打开章节"
		return
	_status_label.text = "共 %d 项内容（可编辑 %d 项）" % [chapter.body.size(), get_editable_count()]


func _restore_scroll(saved_scroll: int) -> void:
	if _scroll_to_top:
		_scroll_to_top = false
		saved_scroll = 0
	call_deferred("_set_scroll", saved_scroll)


func _set_scroll(value: int) -> void:
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = value


func _scroll_to_bottom() -> void:
	await get_tree().process_frame
	if not is_instance_valid(_scroll):
		return
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


# endregion
