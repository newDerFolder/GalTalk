@icon("res://addons/gal_talk/asset/icon/icon_run.png")
class_name SignalContent extends GalContent

## 触发 GalScene.custom_event 的信号名。
@export var event_name := ""
## 附带参数，会原样传给监听者。
@export var args: Array = []
