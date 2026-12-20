extends Control
## GalTalk 作家模式编辑器根节点。
## 左侧文件树选择章节文件，右侧 GalTextEditor 以剧本卡片形式编辑文本与背景。
## 仅使用 Godot 内置 API 与 addons/gal_talk 内部资源，不依赖其它插件或项目代码。

## 当前打开的章节资源
@export var cur_file: GalChapter

@onready var _top_bar: PanelContainer = $VBox/TopBar
@onready var _file_tree: GalFileTree = $VBox/HSplitContainer/FileTree
@onready var _text_editor: GalTextEditor = $VBox/HSplitContainer/GalTextEditor


func _ready() -> void:
	_top_bar.select_mode(1)
	_file_tree.file_activated.connect(_on_file_tree_file_activated)
	_text_editor.chapter_changed.connect(_on_text_editor_chapter_changed)
	_text_editor.edit_committed.connect(_on_text_editor_edit_committed)
	if cur_file != null:
		_apply_chapter(cur_file)


## 刷新顶部栏显示的章节路径
func refresh() -> void:
	if cur_file == null:
		return
	_top_bar.cur_file = cur_file
	_top_bar.refresh()


## 加载并打开指定路径的章节资源（供顶部栏切换模式后复用 / 外部调用）
func open_file(path: String) -> void:
	if _top_bar != null:
		_top_bar.flush_auto_save()
	var loaded := load(path)
	if loaded == null or not (loaded is GalChapter):
		push_warning("GalTalk: 无法加载章节文件：" + path)
		return
	cur_file = loaded
	_apply_chapter(cur_file)


func _apply_chapter(chapter: GalChapter) -> void:
	cur_file = chapter
	_text_editor.chapter = cur_file
	refresh()


func _on_file_tree_file_activated(path: String) -> void:
	if _is_character_resource(path):
		if _top_bar != null and _top_bar.has_method("open_character_in_animator"):
			_top_bar.open_character_in_animator(path)
		return
	open_file(path)


func _is_character_resource(path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var res := ResourceLoader.load(path)
	return res is GalCharacter


func _on_text_editor_chapter_changed(_chapter: GalChapter) -> void:
	_top_bar.request_auto_save()


func _on_text_editor_edit_committed(_chapter: GalChapter) -> void:
	_top_bar.flush_auto_save()
