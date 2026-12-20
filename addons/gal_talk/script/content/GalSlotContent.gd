@icon("res://addons/gal_talk/asset/icon/icon_file.png")
class_name SlotContent extends GalContent

## 内容关联的角色槽位。
## 文本中 Auto 沿用上一个角色名，No 为旁白；添加/移除角色时 Auto 按槽位规则自动处理。
@export var slot: GalSlot.Slot = GalSlot.Slot.Auto
