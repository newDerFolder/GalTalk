@icon("res://addons/gal_talk/asset/icon/icon_role.png")
class_name RemoveCharacterContent extends SlotContent

## 为 true 时移除所有立绘；否则移除 slot 指定的立绘。
## slot = No 时也移除全部；slot = Auto 时按 Center → Right → Left 移除一个。
@export var remove_all := false
