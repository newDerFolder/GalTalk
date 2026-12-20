class_name GalSlot extends Node

## 角色槽位。No = 无槽位（旁白 / 全体），Auto = 自动选择。
enum Slot {
	No = -1,
	Auto = 0,
	Left = 1,
	Right = 2,
	Center = 3,
}

## 参考分辨率。仅用于兼容旧的 get_pos() 无参调用。
const DESIGN_SIZE := Vector2(1152, 648)

## 各槽位的水平位置比例，相对于播放区域宽度。
const X_RATIO := {
	Slot.Left: 0.27,
	Slot.Right: 0.73,
	Slot.Center: 0.5,
	Slot.Auto: 0.5,
	Slot.No: 0.5,
}

## 立绘底边在播放区域中的垂直位置比例。
const FLOOR_RATIO := 0.92


## 返回槽位在给定区域中的锚点（立绘底边中心）。
static func get_pos(slot: Slot, area: Vector2 = DESIGN_SIZE) -> Vector2:
	var width := area.x
	var height := area.y
	if width <= 0.0 or height <= 0.0:
		width = DESIGN_SIZE.x
		height = DESIGN_SIZE.y
	return Vector2(float(X_RATIO.get(slot, 0.5)) * width, FLOOR_RATIO * height)


## 是否为真正可以放立绘的槽位。
static func is_side_slot(slot: Slot) -> bool:
	return slot == Slot.Left or slot == Slot.Right or slot == Slot.Center
