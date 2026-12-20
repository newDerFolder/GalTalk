@icon("res://addons/gal_talk/asset/icon/icon_sound.png")
class_name SoundContent extends GalContent

## 一次性音效。插件内部使用小型播放器池，不依赖任何 autoload。
@export var stream: AudioStream
@export_range(-80.0, 24.0, 0.1) var volume_db := 0.0
