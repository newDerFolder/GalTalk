extends Control

@export var cur_file:GalChapter


func _ready() -> void:
	$VBox/HSplitContainer/LeftTabs.set_tab_title(0,"文件树")
	$VBox/HSplitContainer/LeftTabs.set_tab_title(1,"章节内容")
	$VBox/HSplitContainer/LeftTabs/ChapterBodyItems.chapter_changed.connect(_on_body_chapter_changed)
	$VBox/HSplitContainer/LeftTabs/ChapterBodyItems.content_edited.connect(_on_body_content_edited)
	$VBox/HSplitContainer/LeftTabs/ChapterBodyItems.content_commit_requested.connect(_on_body_content_commit_requested)
	$VBox/HSplitContainer/ChapterBodyItemEditor.content_committed.connect(_on_item_content_committed)
	$VBox/HSplitContainer/ChapterBodyItemEditor.writer_mode_requested.connect(_on_writer_mode_requested)
	if cur_file != null:
		_apply_chapter(cur_file)


func refresh():
	if cur_file==null:
		return
	$VBox/TopBar.cur_file=cur_file
	$VBox/TopBar.refresh()


## 加载并打开指定路径的章节资源（供顶部栏切换模式后复用 / 外部调用）
func open_file(path: String) -> void:
	_flush_auto_save()
	var loaded := load(path)
	if loaded == null or not (loaded is GalChapter):
		push_warning("GalTalk: 无法加载章节文件：" + path)
		return
	cur_file = loaded
	_apply_chapter(cur_file)


func _apply_chapter(chapter: GalChapter) -> void:
	cur_file=chapter
	$VBox/HSplitContainer/RunPreview.chapter=cur_file
	$VBox/HSplitContainer/LeftTabs/ChapterBodyItems.chapter=cur_file
	$VBox/HSplitContainer/ChapterBodyItemEditor.content=null
	$VBox/HSplitContainer/LeftTabs.current_tab=1
	refresh()


func _on_file_tree_file_activated(path: String) -> void:
	if _is_character_resource(path):
		var top := get_node_or_null("VBox/TopBar")
		if top != null and top.has_method("open_character_in_animator"):
			top.open_character_in_animator(path)
		return
	open_file(path)


func _is_character_resource(path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var res := ResourceLoader.load(path)
	return res is GalCharacter


func _on_body_item_selected(index: int) -> void:
	var item_editor=$VBox/HSplitContainer/ChapterBodyItemEditor
	var preview=$VBox/HSplitContainer/RunPreview
	if cur_file==null or index<0 or index>=cur_file.body.size():
		item_editor.content=null
		return
	item_editor.content=cur_file.body[index]
	if preview.chapter==cur_file:
		preview.jump_to_content(index)


func _on_item_content_changed(_content: GalContent) -> void:
	$VBox/HSplitContainer/LeftTabs/ChapterBodyItems.update_summary()
	_request_auto_save()


func _on_item_content_committed(_content: GalContent) -> void:
	_flush_auto_save()


func _on_body_chapter_changed() -> void:
	_request_auto_save()


## 章节内容列表内联编辑（双击文本输入 / 双击背景选图）时实时同步摘要、预览与自动保存
func _on_body_content_edited(index: int) -> void:
	if cur_file == null or index < 0 or index >= cur_file.body.size():
		return
	$VBox/HSplitContainer/LeftTabs/ChapterBodyItems.update_summary()
	var content := cur_file.body[index]
	if content is BgContent:
		var preview := $VBox/HSplitContainer/RunPreview
		if preview.chapter == cur_file:
			preview.jump_to_content(index)
	_request_auto_save()


## 内联编辑完成：同步右侧属性面板并立即保存
func _on_body_content_commit_requested() -> void:
	var item_editor := $VBox/HSplitContainer/ChapterBodyItemEditor
	if item_editor.content != null and item_editor.has_method("refresh"):
		item_editor.refresh()
	_flush_auto_save()


func _on_writer_mode_requested() -> void:
	$VBox/TopBar.switch_mode(1)


func _request_auto_save() -> void:
	var top := get_node_or_null("VBox/TopBar")
	if top != null:
		top.request_auto_save()


func _flush_auto_save() -> void:
	var top := get_node_or_null("VBox/TopBar")
	if top != null:
		top.flush_auto_save()
