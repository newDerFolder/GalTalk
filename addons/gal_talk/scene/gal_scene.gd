class_name GalScene extends Control

signal chapter_finish()
signal chapter_started()
signal content_started(content: GalContent)
signal text_shown(content: TextContent)
signal text_typed()
signal character_added(character: GalCharacterNode)
signal character_removed(slot: int)
signal auto_advance_changed(enabled: bool)
signal fast_forward_changed(enabled: bool)
signal history_added(speaker: String, text: String)
## 来自 SignalContent 的自定义事件，供项目侧连接。
signal custom_event(event_name: String, args: Array)

@export var chapter: GalChapter
## 加入场景树后是否自动开始播放。
@export var autoplay := true

@export_group("Text")
## 打字机速度（字/秒）。<= 0 时文本立即显示。
@export_range(0.0, 200.0, 1.0) var characters_per_second := 40.0

@export_group("Auto")
## 打字完成后是否自动推进到下一段文本。
@export var auto_advance := false
## 自动推进前的停顿时间（秒）。
@export_range(0.0, 10.0, 0.05) var auto_delay := 1.0
## 快进模式：立即完成打字并连续推进，可跳过的等待也会被跳过。
@export var fast_forward := false

@export_group("Layout")
## 右侧槽位的立绘是否默认水平翻转。
@export var flip_right_characters := true

@export_group("Transition")
@export_range(0.0, 2.0, 0.01) var bg_fade_time := 0.2
@export_range(0.0, 2.0, 0.01) var character_fade_time := 0.2

@export_group("Audio")
## 音频总线。不存在时自动回退到 Master。
@export var audio_bus := "Master"

@onready var bg: TextureRect = $BG
@onready var roles: Node2D = $Roles
@onready var text_panel: VBoxContainer = $Text
@onready var name_label: Label = $Text/HBox/PanelContainer/Label
@onready var text_label: RichTextLabel = $Text/PanelContainer/RichTextLabel

## 当前显示的立绘，键为 GalSlot.Slot 的整数值。
var characters: Dictionary[int, GalCharacterNode] = {}
## 兼容旧版本：最近一次说话的角色节点。
var last_character: GalCharacterNode = null

## 最近一次出现过的角色名与槽位，供 Auto 槽位复用。
var _last_speaker_name := ""
var _last_speaker_slot: GalSlot.Slot = GalSlot.Slot.No

var _queue: Array[GalContent] = []
var _running := false
var _finished := false
var _typing := false
var _waiting := false
var _wait_skippable := true
var _advancing := false
## 为 true 时静默还原之前的内容（不播音、不记历史、不触发自动播放），用于跳转预览。
var _replay_silent := false
var _type_tween: Tween
var _bg_tween: Tween
var _wait_timer: Timer
var _auto_timer: Timer
var _music: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
## 当前 BGM 的原始资源（用于判断“同一首歌”而不重新播放）与循环标记。
var _music_source: AudioStream
var _music_loop := false

## 特效运行时状态：全屏图层、Tween、自定义数据与已执行的特效内容。
var _effect_layers: Dictionary = {}
var _effect_tweens: Dictionary = {}
var _effect_states: Dictionary = {}
var _active_effects: Array[EffectContent] = []
## Move / Scale 内容对槽位的累计偏移与缩放倍数。
var _slot_offsets: Dictionary[int, Vector2] = {}
var _slot_scales: Dictionary[int, float] = {}
## 播放过的文本记录，元素为 {"speaker": String, "text": String}。
var history: Array[Dictionary] = []


func _ready() -> void:
	_wait_timer = Timer.new()
	_wait_timer.name = "GalWaitTimer"
	_wait_timer.one_shot = true
	_wait_timer.timeout.connect(_on_wait_timeout)
	add_child(_wait_timer)

	_auto_timer = Timer.new()
	_auto_timer.name = "GalAutoTimer"
	_auto_timer.one_shot = true
	_auto_timer.timeout.connect(_on_auto_timeout)
	add_child(_auto_timer)

	text_panel.visible = false
	resized.connect(_layout_characters)
	get_viewport().size_changed.connect(_layout_characters)

	if chapter == null:
		push_error("GalScene: chapter 为 null，无法播放。")
		return
	if autoplay:
		start.call_deferred()


func _exit_tree() -> void:
	_kill_type_tween()
	_cancel_auto()
	if _wait_timer != null:
		_wait_timer.stop()
	if _bg_tween != null and _bg_tween.is_valid():
		_bg_tween.kill()
	_stop_audio()


## 从头开始播放。
func start() -> void:
	if chapter == null:
		push_error("GalScene: chapter 为 null，无法播放。")
		return
	_reset_runtime()
	_queue.append_array(chapter.body)
	_running = true
	_finished = false
	_layout_characters.call_deferred()
	chapter_started.emit()
	_advance_loop()


## 重新播放当前章节。
func restart() -> void:
	start()


## 从章节 body 的指定索引处开始播放。
## 索引之前的内容只用于快速还原背景、角色、文本面板等画面状态，
## 不等待、不播放音频/信号，也不写入历史。
func start_from(index: int) -> void:
	if chapter == null:
		push_error("GalScene: chapter 为 null，无法播放。")
		return
	if chapter.body.is_empty():
		start()
		return
	index = clampi(index, 0, chapter.body.size() - 1)
	_reset_runtime()
	_running = true
	_finished = false
	_layout_characters.call_deferred()

	var saved_fast_forward := fast_forward
	fast_forward = true
	_replay_silent = true
	for i in index:
		_replay_prior_content(chapter.body[i])
	_replay_silent = false
	fast_forward = saved_fast_forward

	_queue.clear()
	for i in range(index, chapter.body.size()):
		_queue.append(chapter.body[i])
	chapter_started.emit()
	_advance_loop()


## 静默执行 index 之前的内容，仅用于还原画面状态。
func _replay_prior_content(content: GalContent) -> void:
	if content == null:
		return
	if content is TogetherContent:
		for child in (content as TogetherContent).contents:
			_replay_prior_content(child)
		return
	if content is WaitContent or content is MusicContent or content is SoundContent or content is SignalContent:
		return
	_execute(content)


## 兼容旧入口：未开始时开始播放，播放中则前进一步。
func play() -> void:
	if _running:
		advance()
	else:
		start()


## 前进一步；打字中则先补全当前文本。
func advance() -> void:
	if _finished:
		return
	_cancel_auto()
	if not _running:
		start()
		return
	if _typing:
		_complete_typing()
		return
	if _waiting:
		if _wait_skippable:
			_cancel_wait()
			_advance_loop()
		return
	_advance_loop()


## 开关自动播放。开启后，文本打字完成并等待 auto_delay 秒再自动前进。
func set_auto_advance(enabled: bool) -> void:
	if auto_advance == enabled:
		return
	auto_advance = enabled
	auto_advance_changed.emit(enabled)
	if enabled:
		_schedule_auto()
	else:
		_cancel_auto()


## 开关快进模式。开启后立即完成打字并连续推进，可跳过的等待也会跳过。
func set_fast_forward(enabled: bool) -> void:
	if fast_forward == enabled:
		return
	fast_forward = enabled
	fast_forward_changed.emit(enabled)
	if enabled:
		if _typing:
			_complete_typing()
		elif _waiting and _wait_skippable:
			_cancel_wait()
			_advance_loop()
		else:
			_schedule_auto()
	else:
		_cancel_auto()
		_schedule_auto()


## 清空历史记录（不会影响当前播放）。
func clear_history() -> void:
	history.clear()


## 返回历史记录的副本。
func get_history() -> Array[Dictionary]:
	return history.duplicate(true)


## 立即执行一条内容。返回 true 表示该内容会阻塞播放（文本 / 等待）。
## 这是底层接口，通常应使用 advance() / start()。
func run_content(content: GalContent) -> bool:
	if content == null:
		return false
	content_started.emit(content)
	return _execute(content)


func _advance_loop() -> void:
	if _advancing:
		return
	_advancing = true
	while _running and not _finished:
		if _queue.is_empty():
			_advancing = false
			_finish()
			return
		var content: GalContent = _queue.pop_front()
		if content == null:
			continue
		content_started.emit(content)
		if _execute(content):
			_advancing = false
			return
	_advancing = false


func _execute(content: GalContent) -> bool:
	if content is BgContent:
		_show_bg(content.bg)
		return false
	if content is TextContent:
		_show_text(content)
		return true
	if content is AddCharacterContent:
		_add_character(content)
		return false
	if content is RemoveCharacterContent:
		_remove_character(content)
		return false
	if content is EffectContent:
		return _apply_effect(content, fast_forward)
	if content is WaitContent:
		if fast_forward and content.skippable:
			return false
		return _start_wait(content.seconds, content.skippable)
	if content is HideTextContent:
		_hide_text_panel(content.clear)
		return false
	if content is SignalContent:
		custom_event.emit(content.event_name, content.args)
		return false
	if content is MusicContent:
		_apply_music(content)
		return false
	if content is SoundContent:
		_apply_sound(content)
		return false
	if content is TogetherContent:
		for i in range(content.contents.size() - 1, -1, -1):
			var child: GalContent = content.contents[i]
			if child != null:
				_queue.push_front(child)
		return false
	push_warning("GalScene: 未处理的 GalContent 类型：%s" % str(content))
	return false


func _finish() -> void:
	if _finished:
		return
	_finished = true
	_running = false
	_typing = false
	_waiting = false
	_kill_type_tween()
	_cancel_auto()
	if _wait_timer != null:
		_wait_timer.stop()
	_stop_audio()
	# 发出信号后不要再访问子节点：监听者可能立即释放本场景。
	chapter_finish.emit()


func _reset_runtime() -> void:
	_running = false
	_finished = false
	_typing = false
	_waiting = false
	_advancing = false
	_replay_silent = false
	_queue.clear()
	_cancel_auto()

	_kill_type_tween()
	if _wait_timer != null:
		_wait_timer.stop()
	if _bg_tween != null and _bg_tween.is_valid():
		_bg_tween.kill()
	_bg_tween = null

	for node in characters.values():
		if is_instance_valid(node):
			node.queue_free()
	characters.clear()
	last_character = null
	_last_speaker_name = ""
	_last_speaker_slot = GalSlot.Slot.No

	bg.texture = null
	bg.modulate = Color.WHITE
	text_panel.visible = false
	name_label.text = ""
	text_label.text = ""
	text_label.visible_characters = -1

	_stop_audio()
	if _music != null:
		_music.stream = null
	_music_source = null

	_slot_offsets.clear()
	_slot_scales.clear()
	_reset_effect_nodes()

	if chapter != null:
		chapter.reset()


# region 文本 / 背景

func _show_bg(texture: Texture2D) -> void:
	if _bg_tween != null and _bg_tween.is_valid():
		_bg_tween.kill()
	bg.texture = texture
	if texture == null or bg_fade_time <= 0.0:
		bg.modulate.a = 1.0
		return
	bg.modulate.a = 0.0
	_bg_tween = create_tween()
	_bg_tween.tween_property(bg, "modulate:a", 1.0, bg_fade_time)


func _show_text(content: TextContent) -> void:
	text_panel.visible = true

	var slot := content.slot
	var speaker := ""
	var highlight_slot := GalSlot.Slot.No

	if slot == GalSlot.Slot.Auto:
		# Auto：沿用上一个角色（最近添加或说话）的名字；从未有过角色则为旁白。
		if not _last_speaker_name.is_empty():
			speaker = _last_speaker_name
			if characters.has(_last_speaker_slot):
				highlight_slot = _last_speaker_slot
		else:
			var fallback := _pick_any_character()
			if fallback != null and fallback.res != null:
				speaker = fallback.res.name
				highlight_slot = fallback.slot
	elif GalSlot.is_side_slot(slot):
		var speaker_node: GalCharacterNode = characters.get(slot)
		if speaker_node != null and speaker_node.res != null:
			speaker = speaker_node.res.name
			_remember_speaker(speaker, slot)
		highlight_slot = slot
	# GalSlot.Slot.No：旁白，即使场上有角色也不显示名字。

	if not content.speaker_override.is_empty():
		speaker = content.speaker_override

	name_label.text = speaker
	text_label.text = content.text
	text_label.visible_characters = -1
	_highlight_speaker(highlight_slot)
	if not _replay_silent:
		_play_voice(content.voice, content.voice_volume_db)
		if not content.text.strip_edges().is_empty():
			history.append({"speaker": speaker, "text": content.text})
			history_added.emit(speaker, content.text)
	_start_typing()
	if not _replay_silent:
		text_shown.emit(content)
		if not _typing:
			_schedule_auto()


func _start_typing() -> void:
	_kill_type_tween()
	_typing = false
	var total := text_label.get_total_character_count()
	if fast_forward or characters_per_second <= 0.0 or total <= 0:
		text_label.visible_characters = -1
		return
	text_label.visible_characters = 0
	_typing = true
	_type_tween = create_tween()
	_type_tween.tween_property(
		text_label,
		"visible_characters",
		total,
		float(total) / characters_per_second
	)
	_type_tween.finished.connect(_complete_typing, CONNECT_ONE_SHOT)


func _complete_typing() -> void:
	if not _typing:
		return
	_typing = false
	_kill_type_tween()
	text_label.visible_characters = -1
	text_typed.emit()
	_schedule_auto()


func _kill_type_tween() -> void:
	if _type_tween != null and _type_tween.is_valid():
		_type_tween.kill()
	_type_tween = null


func _highlight_speaker(slot: GalSlot.Slot) -> void:
	last_character = null
	for key in characters:
		var node: GalCharacterNode = characters[key]
		if not is_instance_valid(node):
			continue
		var speaking := GalSlot.is_side_slot(slot) and key == slot
		node.set_speaking(speaking)
		if speaking:
			last_character = node


func _remember_speaker(speaker_name: String, slot: GalSlot.Slot) -> void:
	_last_speaker_name = speaker_name
	_last_speaker_slot = slot


func _pick_any_character() -> GalCharacterNode:
	for key in characters:
		var node: GalCharacterNode = characters[key]
		if is_instance_valid(node):
			return node
	return null

# endregion


func _hide_text_panel(clear: bool) -> void:
	_kill_type_tween()
	_typing = false
	_cancel_auto()
	text_panel.visible = false
	if clear:
		name_label.text = ""
		text_label.text = ""
		text_label.visible_characters = -1


# region 演出效果 / 特效

## 执行一条 EffectContent：记录到活动特效列表，再交由子类重写的 apply() 实现。
func _apply_effect(effect: EffectContent, instant: bool) -> bool:
	if effect == null:
		return false
	if not _active_effects.has(effect):
		_active_effects.append(effect)
	return effect.apply(self, instant)


## 获取（或创建）由特效使用的全屏图层，挂在 GalScene 下并随场景重置释放。
## z_index 决定绘制层级；z_index <= 0 时插在立绘层之下（背景之上）。
## texture_layer = true 返回 TextureRect（适合 CG / 贴图），否则返回 ColorRect。
func effect_get_layer(key: StringName, z_index: int, texture_layer := false) -> Control:
	var existing: Variant = _effect_layers.get(key)
	if existing != null and is_instance_valid(existing):
		return existing as Control
	var layer: Control
	if texture_layer:
		var texture_rect := TextureRect.new()
		texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_rect.stretch_mode = TextureRect.STRETCH_SCALE
		layer = texture_rect
	else:
		var color_rect := ColorRect.new()
		color_rect.color = Color(0.0, 0.0, 0.0, 0.0)
		layer = color_rect
	layer.name = "GalEffect_" + String(key)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.z_index = z_index
	layer.visible = false
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if z_index <= 0 and roles != null and roles.get_parent() == self:
		move_child(layer, roles.get_index())
	_effect_layers[key] = layer
	return layer


## 登记由特效创建的 Tween（会先终止并替换同 key 的旧 Tween）。
## 场景重置时所有登记过的 Tween 会统一终止。
func effect_set_tween(key: StringName, tween: Tween) -> void:
	effect_kill_tween(key)
	if tween == null:
		return
	_effect_tweens[key] = tween
	tween.finished.connect(_on_effect_tween_finished.bind(key, tween))


## 终止并移除指定 key 的 Tween。
func effect_kill_tween(key: StringName) -> void:
	if not _effect_tweens.has(key):
		return
	var tween: Tween = _effect_tweens[key]
	if tween != null and tween.is_valid():
		tween.kill()
	_effect_tweens.erase(key)


func _on_effect_tween_finished(key: StringName, tween: Tween) -> void:
	if _effect_tweens.get(key) == tween:
		_effect_tweens.erase(key)


## 特效阻塞等待。快进或静默还原（跳转预览）时不等待，直接返回 false。
func effect_wait(seconds: float, skippable := false) -> bool:
	if _replay_silent or fast_forward or seconds <= 0.0:
		return false
	return _start_wait(seconds, skippable)


## 特效可保存自己的运行时状态（按场景隔离），场景重置时自动清空。
func effect_set_state(key: StringName, value: Variant) -> void:
	_effect_states[key] = value


func effect_get_state(key: StringName, default_value: Variant = null) -> Variant:
	return _effect_states.get(key, default_value)


func effect_erase_state(key: StringName) -> void:
	_effect_states.erase(key)


## 当前演出区域尺寸，供特效定位使用。
func effect_layout_area() -> Vector2:
	return _layout_area()


## 更新槽位偏移缓存，使特效设置的偏移在窗口缩放后仍然保持。
func effect_set_slot_offset(slot: int, offset: Vector2) -> void:
	_slot_offsets[slot] = offset


## 更新槽位缩放倍数缓存。
func effect_set_slot_scale(slot: int, multiplier: float) -> void:
	_slot_scales[slot] = multiplier


func _reset_effect_nodes() -> void:
	for key in _effect_tweens.keys():
		effect_kill_tween(key)
	_effect_tweens.clear()
	for effect in _active_effects:
		if effect != null:
			effect.reset(self)
	_active_effects.clear()
	_effect_states.clear()
	roles.position = Vector2.ZERO
	text_panel.position = Vector2.ZERO
	for key in _effect_layers.keys():
		var layer: Variant = _effect_layers[key]
		if layer != null and is_instance_valid(layer):
			(layer as Node).queue_free()
	_effect_layers.clear()

# endregion


# region 自动播放

func _schedule_auto() -> void:
	if _auto_timer == null:
		return
	if not (_running and not _finished and not _typing and not _waiting):
		_auto_timer.stop()
		return
	if fast_forward:
		_auto_timer.start(0.01)
	elif auto_advance:
		_auto_timer.start(maxf(auto_delay, 0.001))
	else:
		_auto_timer.stop()


func _cancel_auto() -> void:
	if _auto_timer != null:
		_auto_timer.stop()


func _on_auto_timeout() -> void:
	if not (_running and not _finished):
		return
	advance()

# endregion


# region 立绘 / 槽位

func _add_character(content: AddCharacterContent) -> void:
	if content.character == null:
		push_warning("AddCharacterContent: character 为空。")
		return

	var slot := _resolve_add_slot(content.slot)
	if not GalSlot.is_side_slot(slot):
		push_warning("AddCharacterContent: 需要 Left / Right / Auto 槽位。")
		return

	if characters.has(slot):
		var old: GalCharacterNode = characters[slot]
		characters.erase(slot)
		if is_instance_valid(old):
			old.fade_out_and_free(character_fade_time)

	var node := GalCharacterNode.new(content.character)
	node.setup(content.character, slot, flip_right_characters)
	roles.add_child(node)
	characters[slot] = node
	_slot_offsets.erase(slot)
	_slot_scales.erase(slot)
	_remember_speaker(content.character.name, slot)
	node.position = GalSlot.get_pos(slot, _layout_area())
	node.fade_in(character_fade_time)
	character_added.emit(node)


func _resolve_add_slot(slot: GalSlot.Slot) -> GalSlot.Slot:
	if slot != GalSlot.Slot.Auto:
		return slot
	# Auto：Left → Right → Center；三个槽位都占用时顶替 Right。
	if not characters.has(GalSlot.Slot.Left):
		return GalSlot.Slot.Left
	if not characters.has(GalSlot.Slot.Right):
		return GalSlot.Slot.Right
	if not characters.has(GalSlot.Slot.Center):
		return GalSlot.Slot.Center
	return GalSlot.Slot.Right


func _remove_character(content: RemoveCharacterContent) -> void:
	if content.remove_all or content.slot == GalSlot.Slot.No:
		for key in characters.keys():
			_remove_character_slot(key)
		return
	if content.slot == GalSlot.Slot.Auto:
		# Auto：按添加优先级的逆序移除一个（Center → Right → Left）。
		var target := _resolve_remove_slot()
		if target != GalSlot.Slot.No:
			_remove_character_slot(target)
		return
	if GalSlot.is_side_slot(content.slot):
		_remove_character_slot(content.slot)


func _resolve_remove_slot() -> GalSlot.Slot:
	if characters.has(GalSlot.Slot.Center):
		return GalSlot.Slot.Center
	if characters.has(GalSlot.Slot.Right):
		return GalSlot.Slot.Right
	if characters.has(GalSlot.Slot.Left):
		return GalSlot.Slot.Left
	return GalSlot.Slot.No


func _remove_character_slot(slot: int) -> void:
	if not characters.has(slot):
		return
	var node: GalCharacterNode = characters[slot]
	characters.erase(slot)
	_slot_offsets.erase(slot)
	_slot_scales.erase(slot)
	if last_character == node:
		last_character = null
	if is_instance_valid(node):
		node.fade_out_and_free(character_fade_time)
	character_removed.emit(slot)


func _layout_characters() -> void:
	var area := _layout_area()
	for key in characters:
		var node: GalCharacterNode = characters[key]
		if is_instance_valid(node):
			var offset: Vector2 = _slot_offsets.get(key, Vector2.ZERO)
			node.position = GalSlot.get_pos(key, area) + offset


func _layout_area() -> Vector2:
	var area := size
	if area.x <= 0.0 or area.y <= 0.0:
		area = get_viewport_rect().size
	return area

# endregion


# region 等待 / 音频

func _start_wait(seconds: float, skippable: bool) -> bool:
	if seconds <= 0.0:
		return false
	_cancel_auto()
	_waiting = true
	_wait_skippable = skippable
	_wait_timer.start(seconds)
	return true


func _cancel_wait() -> void:
	_waiting = false
	if _wait_timer != null:
		_wait_timer.stop()


func _on_wait_timeout() -> void:
	if not _waiting:
		return
	_waiting = false
	_advance_loop()


func _ensure_audio() -> void:
	var bus := _audio_bus_name()
	if _music == null:
		_music = AudioStreamPlayer.new()
		_music.name = "GalMusic"
		_music.bus = bus
		add_child(_music)
	if not _music.finished.is_connected(_on_music_finished):
		_music.finished.connect(_on_music_finished)
	if _voice == null:
		_voice = AudioStreamPlayer.new()
		_voice.name = "GalVoice"
		_voice.bus = bus
		add_child(_voice)
	if _sfx_pool.is_empty():
		for i in 3:
			var player := AudioStreamPlayer.new()
			player.name = "GalSFX%d" % i
			player.bus = bus
			add_child(player)
			_sfx_pool.append(player)


func _audio_bus_name() -> StringName:
	if AudioServer.get_bus_index(audio_bus) != -1:
		return StringName(audio_bus)
	return &"Master"


func _apply_music(content: MusicContent) -> void:
	_ensure_audio()
	var requested := content.stream
	if content.stop or requested == null:
		_music.stop()
		_music.stream = null
		_music_source = null
		_music_loop = false
		return
	# 同一首歌且仍在播放时只更新音量，避免从头重播打断循环。
	if _music_source == requested and _music.playing and _music_loop == content.loop:
		_music.volume_db = content.volume_db
		return
	_music.stop()
	_music.stream = null
	_music_source = requested
	_music_loop = content.loop
	_music.stream = requested if not content.loop else _make_looping_stream(requested)
	_music.volume_db = content.volume_db
	_music.play()


## 复制音频流并开启循环，避免修改共享资源；未知类型交给 finished 回调重播。
func _make_looping_stream(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamMP3:
		var mp3 := stream.duplicate() as AudioStreamMP3
		mp3.loop = true
		return mp3
	if stream is AudioStreamOggVorbis:
		var ogg := stream.duplicate() as AudioStreamOggVorbis
		ogg.loop = true
		return ogg
	if stream is AudioStreamWAV:
		var wav := stream.duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		return wav
	return stream


func _on_music_finished() -> void:
	if _music_loop and _music != null and _music.stream != null:
		_music.play()


func _apply_sound(content: SoundContent) -> void:
	if content.stream == null:
		return
	_ensure_audio()
	var player: AudioStreamPlayer = _sfx_pool[0]
	for candidate in _sfx_pool:
		if not candidate.playing:
			player = candidate
			break
	player.stream = content.stream
	player.volume_db = content.volume_db
	player.play()


func _play_voice(stream: AudioStream, volume_db: float) -> void:
	if stream == null:
		if _voice != null:
			_voice.stop()
		return
	if _voice == null:
		_ensure_audio()
	_voice.stop()
	_voice.stream = stream
	_voice.volume_db = volume_db
	_voice.play()


func _stop_audio() -> void:
	_music_loop = false
	if _music != null:
		_music.stop()
	if _voice != null:
		_voice.stop()
	for player in _sfx_pool:
		player.stop()

# endregion


# region 输入

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed:
			accept_event()
			advance()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		advance()

# endregion
