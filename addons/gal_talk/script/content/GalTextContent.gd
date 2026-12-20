@icon("res://addons/gal_talk/asset/icon/icon_talk.png")
class_name TextContent extends SlotContent

@export_multiline var text := "new text"
## 覆盖说话人名字；留空时按槽位规则决定：显式槽位取对应角色名，
## Auto 沿用上一个角色名，No 始终为旁白。
@export var speaker_override := ""
## 本行语音。显示文本时播放，切换到下一行或结束时停止。
@export var voice: AudioStream
@export_range(-80.0, 24.0, 0.1) var voice_volume_db := 0.0
