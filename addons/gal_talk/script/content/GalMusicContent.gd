@icon("res://addons/gal_talk/asset/icon/icon_music.png")
class_name MusicContent extends GalContent

## 背景音乐。stream 为空或 stop 为 true 时停止当前 BGM。
## 默认循环播放，直到另一条 MusicContent 替换 / 停止它；无需在音频资源上配置 loop。
@export var stream: AudioStream
@export_range(-80.0, 24.0, 0.1) var volume_db := 0.0
@export var stop := false
## 是否循环。关闭后只播放一遍。
@export var loop := true
