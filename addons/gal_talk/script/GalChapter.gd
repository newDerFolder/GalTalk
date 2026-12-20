@icon("res://addons/gal_talk/asset/icon/icon_talkList_window.png")
class_name GalChapter extends Resource

## 章节内容列表（按 body 顺序播放）。
@export var body: Array[GalContent] = []

## 旧版本的播放游标。保留导出只为兼容已序列化的数据；
## GalScene 现在使用自己的运行时游标，绝不读写这个字段。
@export var index := -1

## 仅用于兼容旧版 next() 的运行时游标。
var _cursor := -1


func get_size() -> int:
	return body.size()


func get_content(i: int) -> GalContent:
	if i < 0 or i >= body.size():
		return null
	return body[i]


## 兼容旧接口。优先使用 get_content()，不要依赖这个游标。
func next() -> GalContent:
	if _cursor < get_size() - 1:
		_cursor += 1
		return body[_cursor]
	return null


## 重置兼容游标。不会修改导出的 index。
func reset() -> void:
	_cursor = -1
