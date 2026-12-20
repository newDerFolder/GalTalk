@icon("res://addons/gal_talk/asset/icon/icon_run.png")
class_name WaitContent extends GalContent

## 等待秒数。等待期间剧情暂停，超时后自动继续。
@export_range(0.0, 60.0, 0.1, "or_greater") var seconds := 1.0
## 等待期间点击 / 空格是否可以跳过。
@export var skippable := true
