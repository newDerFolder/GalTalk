@icon("res://addons/gal_talk/asset/icon/icon_role.png")
class_name GalCharacter extends Resource

## 说话人显示名。
@export var name := "New GalCharacter"
@export_multiline var des := ""
@export var texture: Texture2D

## 立绘基础缩放。默认 0.5，保持旧版本自动缩半的视觉效果。
@export_range(0.01, 8.0, 0.01) var display_scale := 0.5
## 在“底边居中”对齐基础上的像素偏移（纹理像素，会被缩放）。
@export var offset := Vector2.ZERO
## 角色自身是否水平翻转；右侧槽位会在此基础上自动翻转。
@export var flip_h := false
