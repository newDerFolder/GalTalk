@icon("res://addons/gal_talk/asset/icon/icon_role.png")
class_name GalCharacterPreview extends PanelContainer
## GalTalk 角色预览节点。
## 按 1152×648 设计分辨率等比缩放显示角色立绘，显示槽位锚点 / 地面线等参考线，
## 支持拖拽立绘直观调整 GalCharacter.offset，并可在左 / 右 / 中间槽位间切换预览。
## 仅使用 Godot 内置 API 与 addons/gal_talk 内部资源，不依赖其它插件或项目代码。

## 角色被修改（如拖拽调整偏移）时发出
signal character_changed(character: GalCharacter)
## 一次编辑操作完成时发出（如松开拖拽、重置偏移），用于立即自动保存
signal edit_committed(character: GalCharacter)
## 预览槽位切换时发出
signal slot_changed(slot: int)

const DESIGN_SIZE := Vector2(1152.0, 648.0)
const FIT_PADDING := 12.0
const SLOT_VALUES: Array[int] = [GalSlot.Slot.Left, GalSlot.Slot.Right, GalSlot.Slot.Center]
const SLOT_NAMES := {
	GalSlot.Slot.Left: "左侧",
	GalSlot.Slot.Right: "右侧",
	GalSlot.Slot.Center: "中间",
}

## 要预览的角色资源
@export var character: GalCharacter:
	set(value):
		if character == value:
			return
		character = value
		_cancel_drag()
		if is_inside_tree():
			refresh()

## 预览使用的槽位（GalSlot.Slot.Left / Right / Center）
@export_enum("左侧:1", "右侧:2", "中间:3") var slot: int = GalSlot.Slot.Left:
	set(value):
		if slot == value:
			return
		slot = value
		_cancel_drag()
		if is_inside_tree():
			_sync_slot_option()
			refresh()
			slot_changed.emit(slot)

## 右侧槽位是否像 GalScene 默认那样自动水平翻转
@export var flip_right_characters := true

var _view_scale := 1.0
var _canvas_offset := Vector2.ZERO
var _dragging := false
var _drag_start_design := Vector2.ZERO
var _drag_start_offset := Vector2.ZERO
var _hovering_character := false
var _canvas: Node2D
var _sprite: GalCharacterNode
var _guide: Control

@onready var _slot_option: OptionButton = $VBoxContainer/Header/HBox/SlotOption
@onready var _preview_area: Control = $VBoxContainer/PreviewArea
@onready var _info_label: Label = $VBoxContainer/Footer/InfoLabel
@onready var _reset_offset_button: Button = $VBoxContainer/Footer/ResetOffsetButton


## 内部参考线绘制层：委托给外部的 _draw_guide() 绘制
class GuideLayer extends Control:
	var preview: Variant = null

	func _draw() -> void:
		if preview != null:
			preview.call("_draw_guide", self)


func _ready() -> void:
	_preview_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_preview_area.clip_contents = true
	_preview_area.gui_input.connect(_on_preview_gui_input)
	_preview_area.resized.connect(_layout_preview)
	_reset_offset_button.pressed.connect(_on_reset_offset_pressed)
	_slot_option.item_selected.connect(_on_slot_option_selected)

	_slot_option.clear()
	_slot_option.add_item("左侧", 0)
	_slot_option.add_item("右侧", 1)
	_slot_option.add_item("中间", 2)
	_sync_slot_option()

	_guide = GuideLayer.new()
	_guide.name = "GuideLayer"
	_guide.preview = self
	_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_area.add_child(_guide)
	_guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_canvas = Node2D.new()
	_canvas.name = "PreviewCanvas"
	_preview_area.add_child(_canvas)

	_sprite = GalCharacterNode.new()
	_sprite.name = "PreviewCharacter"
	_canvas.add_child(_sprite)
	_sprite.visible = false

	set_process_input(false)
	refresh()
	_layout_preview.call_deferred()


## 重新读取角色属性并刷新预览
func refresh() -> void:
	if _sprite == null:
		return
	_apply_character()
	_layout_preview()
	_update_info()
	if _guide != null:
		_guide.queue_redraw()


## 切换预览槽位（Left / Right / Center）
func set_slot_value(slot_value: int) -> void:
	if not SLOT_VALUES.has(slot_value):
		slot_value = GalSlot.Slot.Left
	slot = slot_value


## 将角色偏移归零
func reset_offset() -> void:
	if character == null:
		return
	if character.offset == Vector2.ZERO:
		return
	character.offset = Vector2.ZERO
	refresh()
	character_changed.emit(character)
	edit_committed.emit(character)


func _slot_value_enum() -> GalSlot.Slot:
	match slot:
		GalSlot.Slot.Right:
			return GalSlot.Slot.Right
		GalSlot.Slot.Center:
			return GalSlot.Slot.Center
		_:
			return GalSlot.Slot.Left


func _sync_slot_option() -> void:
	if _slot_option == null:
		return
	var index := SLOT_VALUES.find(slot)
	if index >= 0:
		_slot_option.select(index)


func _apply_character() -> void:
	if _sprite == null:
		return
	if character == null or character.texture == null:
		_sprite.visible = false
		return
	var resolved := _slot_value_enum()
	_sprite.visible = true
	_sprite.setup(character, resolved, flip_right_characters)
	_sprite.position = GalSlot.get_pos(resolved, DESIGN_SIZE)
	_sprite.self_modulate = Color.WHITE
	_sprite.modulate = Color.WHITE


func _layout_preview() -> void:
	if _canvas == null or _preview_area == null:
		return
	var area_size := _preview_area.size
	if area_size.x <= 0.0 or area_size.y <= 0.0:
		return
	var available := area_size - Vector2(FIT_PADDING, FIT_PADDING) * 2.0
	if available.x <= 0.0 or available.y <= 0.0:
		return
	_view_scale = minf(available.x / DESIGN_SIZE.x, available.y / DESIGN_SIZE.y)
	if _view_scale <= 0.0:
		_view_scale = 0.01
	_canvas_offset = (area_size - DESIGN_SIZE * _view_scale) * 0.5
	_canvas.position = _canvas_offset
	_canvas.scale = Vector2(_view_scale, _view_scale)
	if _sprite != null and character != null:
		_sprite.position = GalSlot.get_pos(_slot_value_enum(), DESIGN_SIZE)
	if _guide != null:
		_guide.queue_redraw()


func _update_info() -> void:
	if _info_label == null:
		return
	if character == null:
		_info_label.text = "从左侧文件树选择角色资源"
		_reset_offset_button.disabled = true
		return
	_reset_offset_button.disabled = false
	var texture_info := "无贴图"
	if character.texture != null:
		var texture_size := character.texture.get_size()
		texture_info = "%d × %d" % [int(texture_size.x), int(texture_size.y)]
	_info_label.text = "%s｜偏移 (%.1f, %.1f)｜缩放 %.2f｜贴图 %s" % [
		character.name,
		character.offset.x,
		character.offset.y,
		character.display_scale,
		texture_info,
	]


# region 坐标换算与拖拽

func _design_to_preview(design_pos: Vector2) -> Vector2:
	return _canvas_offset + design_pos * _view_scale


func _preview_to_design(preview_pos: Vector2) -> Vector2:
	if _view_scale <= 0.0:
		return Vector2.ZERO
	return (preview_pos - _canvas_offset) / _view_scale


func _viewport_to_design(viewport_pos: Vector2) -> Vector2:
	var local_pos: Vector2 = _preview_area.get_global_transform_with_canvas().affine_inverse() * viewport_pos
	return _preview_to_design(local_pos)


## 角色贴图在“设计坐标”中的包围盒（与 GalCharacterNode 的底边对齐规则一致）
func _character_design_rect() -> Rect2:
	if character == null or character.texture == null:
		return Rect2()
	var texture_size := character.texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return Rect2()
	var s := maxf(character.display_scale, 0.01)
	var anchor := GalSlot.get_pos(_slot_value_enum(), DESIGN_SIZE)
	var top_left := anchor + (Vector2(-texture_size.x * 0.5, -texture_size.y) + character.offset) * s
	return Rect2(top_left, texture_size * s)


func _character_hit_test(preview_local_pos: Vector2) -> bool:
	var design_rect := _character_design_rect()
	if design_rect.size == Vector2.ZERO:
		return false
	return design_rect.has_point(_preview_to_design(preview_local_pos))


func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT and mouse_button.pressed:
			if _character_hit_test(mouse_button.position):
				_begin_drag(mouse_button.position)
				_preview_area.accept_event()
	elif event is InputEventMouseMotion:
		if not _dragging:
			_set_hover(_character_hit_test((event as InputEventMouseMotion).position))


func _input(event: InputEvent) -> void:
	if not _dragging:
		set_process_input(false)
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if character != null:
			var design_pos := _viewport_to_design(motion.position)
			var delta := design_pos - _drag_start_design
			var s := maxf(character.display_scale, 0.01)
			character.offset = _drag_start_offset + delta / s
			_apply_character()
			_update_info()
			if _guide != null:
				_guide.queue_redraw()
			character_changed.emit(character)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT and not mouse_button.pressed:
			_end_drag()
			get_viewport().set_input_as_handled()


func _begin_drag(preview_local_pos: Vector2) -> void:
	if character == null or character.texture == null:
		return
	_dragging = true
	_drag_start_design = _preview_to_design(preview_local_pos)
	_drag_start_offset = character.offset
	set_process_input(true)
	_update_cursor()
	if _guide != null:
		_guide.queue_redraw()


func _end_drag() -> void:
	if not _dragging:
		return
	_dragging = false
	set_process_input(false)
	_update_cursor()
	if _guide != null:
		_guide.queue_redraw()
	if character != null:
		edit_committed.emit(character)


func _cancel_drag() -> void:
	_dragging = false
	_hovering_character = false
	set_process_input(false)
	if _preview_area != null:
		_update_cursor()


func _set_hover(hovering: bool) -> void:
	if _hovering_character == hovering:
		return
	_hovering_character = hovering
	_update_cursor()
	if _guide != null:
		_guide.queue_redraw()


func _update_cursor() -> void:
	if _preview_area == null:
		return
	_preview_area.mouse_default_cursor_shape = (
		Control.CURSOR_MOVE if (_dragging or _hovering_character) else Control.CURSOR_ARROW
	)


func _on_reset_offset_pressed() -> void:
	reset_offset()


func _on_slot_option_selected(index: int) -> void:
	if index < 0 or index >= SLOT_VALUES.size():
		return
	slot = SLOT_VALUES[index]


# endregion


# region 参考线绘制

func _draw_guide(layer: Control) -> void:
	var layer_size := layer.size
	if layer_size.x <= 0.0 or layer_size.y <= 0.0:
		return
	layer.draw_rect(Rect2(Vector2.ZERO, layer_size), Color(0.05, 0.06, 0.09, 1.0))
	if _view_scale <= 0.0:
		return

	var design_rect := Rect2(_canvas_offset, DESIGN_SIZE * _view_scale)
	layer.draw_rect(design_rect, Color(0.10, 0.12, 0.17, 1.0), true)

	var current_slot := _slot_value_enum()

	# 各槽位垂直参考线与锚点
	for s in SLOT_VALUES:
		var anchor := _design_to_preview(GalSlot.get_pos(s, DESIGN_SIZE))
		var active := s == current_slot
		var line_color := Color(1.0, 0.82, 0.45, 0.55) if active else Color(0.62, 0.66, 0.76, 0.22)
		layer.draw_line(
			Vector2(anchor.x, design_rect.position.y),
			Vector2(anchor.x, design_rect.end.y),
			line_color,
			1.0
		)
		layer.draw_circle(anchor, 4.0 if active else 2.5, line_color)

	# 地面线（立绘底边预留位置）
	var floor_y := _design_to_preview(Vector2(0.0, GalSlot.FLOOR_RATIO * DESIGN_SIZE.y)).y
	layer.draw_line(
		Vector2(design_rect.position.x, floor_y),
		Vector2(design_rect.end.x, floor_y),
		Color(0.62, 0.66, 0.76, 0.4),
		1.0
	)

	# 当前槽位锚点十字标记
	var active_anchor := _design_to_preview(GalSlot.get_pos(current_slot, DESIGN_SIZE))
	var cross_color := Color(1.0, 0.55, 0.35, 0.9)
	layer.draw_line(active_anchor - Vector2(10.0, 0.0), active_anchor + Vector2(10.0, 0.0), cross_color, 1.5)
	layer.draw_line(active_anchor - Vector2(0.0, 10.0), active_anchor + Vector2(0.0, 10.0), cross_color, 1.5)
	layer.draw_arc(active_anchor, 12.0, 0.0, TAU, 24, cross_color, 1.5)

	# 悬停 / 拖拽时高亮立绘包围盒
	if character != null and character.texture != null and (_hovering_character or _dragging):
		var design_char_rect := _character_design_rect()
		var preview_char_rect := Rect2(
			_design_to_preview(design_char_rect.position),
			design_char_rect.size * _view_scale
		)
		layer.draw_rect(preview_char_rect, Color(1.0, 0.82, 0.45, 0.85), false, 1.5)

	layer.draw_rect(design_rect, Color(0.62, 0.68, 0.8, 0.65), false, 1.0)

	var font := ThemeDB.fallback_font
	if font == null:
		return
	var title := String(SLOT_NAMES.get(current_slot, "左侧")) + "位置预览"
	layer.draw_string(
		font,
		design_rect.position + Vector2(12.0, 22.0),
		title,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		15,
		Color(0.9, 0.93, 1.0, 0.85)
	)

	if character == null:
		_draw_centered_hint(layer, font, design_rect, "从左侧文件树选择角色资源")
	elif character.texture == null:
		_draw_centered_hint(layer, font, design_rect, "该角色还没有设置立绘贴图")
	elif _character_design_rect().size == Vector2.ZERO:
		_draw_centered_hint(layer, font, design_rect, "立绘贴图尺寸无效")


func _draw_centered_hint(layer: Control, font: Font, design_rect: Rect2, text: String) -> void:
	const FONT_SIZE := 16
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var pos := design_rect.position + (design_rect.size - text_size) * 0.5
	pos.y += text_size.y * 0.8
	layer.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(0.8, 0.85, 0.95, 0.55))


# endregion
