# GalTalk

一个**自包含**的 Godot 4 视觉小说 / 对话播放插件（含独立可视化编辑器套件）。零外部依赖：不依赖任何其它 addon、autoload、项目代码或项目资源，整个 `addons/gal_talk` 文件夹可直接复制到任意 Godot 4 项目使用。

- Godot 版本：4.4+（开发环境 4.8，推荐 4.7+）
- 插件版本：0.9.2
- 作者：derFolder（见 `addons/gal_talk/plugin.cfg`）

> 设计约束：插件只引用 `res://addons/gal_talk/` 内的资源，使用 Godot 默认主题与内置 API，不读写 `ProjectSettings`，只使用内置的 `ui_accept` 输入动作。

---

## 目录

1. [安装](#安装)
2. [快速开始](#快速开始)
3. [运行时体系（GalScene）](#运行时体系galscene)
4. [内容类型一览](#内容类型一览)
5. [特效内容（EffectContent）](#特效内容effectcontent)
6. [槽位与角色](#槽位与角色)
7. [播放控制与信号](#播放控制与信号)
8. [可视化编辑器套件](#可视化编辑器套件)
9. [编辑器节点说明](#编辑器节点说明)
10. [资源目录结构与示范资源](#资源目录结构与示范资源)
11. [演示场景](#演示场景)
12. [目录结构](#目录结构)
13. [兼容性与迁移](#兼容性与迁移)

---

## 安装

1. 把整个 `addons/gal_talk` 文件夹复制到目标项目的 `addons/` 下。
2. （可选）在 `项目设置 → 插件` 中启用 **GalTalk**，菜单栏的 `工具 → Open GalTalk Demo` 可直接打开演示场景。
3. 不需要把任何 GalTalk 脚本注册为 autoload。

插件自带完整编辑器场景，可以直接运行 `res://addons/gal_talk/scene/editor/main_gal_editor.tscn` 作为独立编辑器使用，也可以在项目内嵌入这些节点。

---

## 快速开始

```gdscript
var chapter: GalChapter = load("res://addons/gal_talk/demo/demo_chapter.tres")
var gal := GalTalk.get_scene_by_chapter(chapter)
gal.chapter_finish.connect(func(): print("播放完毕"))
add_child(gal)
```

`GalScene` 默认在加入场景树后自动播放；想手动控制可先设置 `gal.autoplay = false`。

---

## 运行时体系（GalScene）

章节是一个 `GalChapter` 资源，`body: Array[GalContent]` 按顺序播放：

- **瞬时内容**（背景、角色增删、音乐、音效、Together、非阻塞特效等）执行后自动继续。
- **阻塞内容**（文本、等待、阻塞特效等）会暂停自动推进，等待玩家输入或计时结束。

```gdscript
class_name GalChapter extends Resource
@export var body: Array[GalContent] = []
func get_size() -> int
func get_content(i: int) -> GalContent
func next() -> GalContent   # 兼容旧接口
func reset() -> void
```

```gdscript
class_name GalContent extends Resource
```

`GalScene` 绘制层级固定为：**背景 < CG < 立绘（说话角色更高一层）< 对话框（z_index = 10）< 全屏转场遮罩（z_index = 100）**，立绘不会盖住对话框。

---

## 内容类型一览

| 类型 | 脚本文件 | 字段 | 说明 |
|---|---|---|---|
| `BgContent` | `GalBgContent.gd` | `bg: Texture2D` | 切换背景，带淡入 |
| `TextContent` | `GalTextContent.gd` | `text`、`slot`、`speaker_override`、`voice`、`voice_volume_db` | 显示文本；`slot = Auto` 沿用上一个角色名，`slot = No` 强制旁白；支持 BBCode；可附带本行语音 |
| `AddCharacterContent` | `GalAddCharacterContent.gd` | `character: GalCharacter`、`slot` | 显示 / 替换指定槽位立绘；`Auto` 依次使用 Left → Right → Center，占满后顶替 Right |
| `RemoveCharacterContent` | `GalRemoveCharacterContent.gd` | `slot`、`remove_all: bool` | 移除指定槽位；`No` 移除全部；`Auto` 按 Center → Right → Left 移除一个 |
| `TogetherContent` | `GalTogetherContent.gd` | `contents: Array[GalContent]` | 一次性执行一组内容，可嵌套 |
| `WaitContent` | `GalWaitContent.gd` | `seconds`、`skippable` | 等待指定秒数；等待期间可点击跳过 |
| `MusicContent` | `GalMusicContent.gd` | `stream`、`volume_db`、`stop`、`loop` | 切换 / 停止 BGM；默认循环，直到另一条 MusicContent 替换或停止它 |
| `SoundContent` | `GalSoundContent.gd` | `stream`、`volume_db` | 播放一次性音效 |
| `SignalContent` | `GalSignalContent.gd` | `event_name`、`args` | 触发 `GalScene.custom_event(event_name, args)`，供项目侧接入 |
| `HideTextContent` | `GalHideTextContent.gd` | `clear: bool` | 隐藏文本框；`clear=true` 时同时清空说话人与文本 |
| `SlotContent` | `GalSlotContent.gd` | 槽位相关基类 | 槽位内容基类（`AddCharacterContent` / `RemoveCharacterContent` 等继承） |
| `EffectContent` | `GalEffectContent.gd` | （基类） | 特效内容基类，见下节 |
| `FadeContent` | `GalFadeContent.gd` | `color`、`fade_in_time`、`hold`、`fade_out_time` | 全屏遮罩转场：淡入到指定颜色再淡出，整段阻塞播放 |
| `ShakeContent` | `GalShakeContent.gd` | `strength`、`duration`、`frequency` | 立绘与文本框震动；背景不动，避免露出边缘 |
| `CgContent` | `GalCgContent.gd` | `texture`、`fade_time`、`blocking` | 全屏 CG（背景之上、立绘之下）；`texture` 为空时淡出清除 |
| `MoveCharacterContent` | `GalMoveCharacterContent.gd` | `slot`、`offset`、`duration`、`blocking` | 立绘相对槽位默认位置平移动画，偏移窗口缩放后保持 |
| `ScaleCharacterContent` | `GalScaleCharacterContent.gd` | `slot`、`multiplier`、`duration`、`blocking` | 立绘缩放动画，`multiplier` 相对角色 `display_scale` |

---

## 特效内容（EffectContent）

所有演出 / 特效类内容统一继承 `EffectContent`（`script/content/GalEffectContent.gd`）。`EffectContent` 本身是**基类**：默认 `apply()` 只输出警告、不产生效果，需要子类重写来真正实现特效。

```gdscript
class_name EffectContent extends GalContent

# 真正执行特效。instant=true 表示快进或跳转预览还原，
# 应立即到达最终状态、不阻塞并返回 false。
# 返回 true 表示该特效会阻塞剧情推进（实现里需调用 scene.effect_wait()）。
func apply(scene: GalScene, instant: bool) -> bool

# 场景重置 / 重新开始时还原特效留下的持久状态（如修改过的节点变换）。
func reset(scene: GalScene) -> void
```

`GalScene` 为特效实现提供的辅助接口（不依赖任何外部插件或项目代码）：

```gdscript
scene.effect_get_layer(key, z_index, texture_layer := false) -> Control  # 获取 / 创建全屏图层
scene.effect_set_tween(key, tween)     # 登记 Tween（替换同 key 旧 Tween），重置时统一终止
scene.effect_kill_tween(key)           # 终止并移除指定 key 的 Tween
scene.effect_wait(seconds, skippable := false) -> bool  # 阻塞等待；快进 / 静默还原时不等待
scene.effect_layout_area() -> Vector2  # 当前演出区域尺寸
scene.effect_set_slot_offset(slot, offset)    # 更新槽位偏移缓存
scene.effect_set_slot_scale(slot, multiplier) # 更新槽位缩放缓存
scene.effect_set_state(key, value) / scene.effect_get_state(key, default) / scene.effect_erase_state(key)
```

`res://addons/gal_talk/resource/effect/` 下提供一组可直接使用的示范特效：

| 资源 | 类型 | 说明 |
|---|---|---|
| `fade_black.tres` / `fade_white.tres` | `FadeContent` | 黑色 / 白色全屏转场 |
| `shake_light.tres` / `shake_heavy.tres` | `ShakeContent` | 轻微 / 强烈震动 |
| `cg_clear.tres` | `CgContent` | 淡出清除当前 CG |
| `move_up.tres` | `MoveCharacterContent` | 左侧角色上移 |
| `scale_pop.tres` | `ScaleCharacterContent` | 左侧角色放大 |
| `flash_white.tres` | `FlashEffect` | **自定义特效示例**：全屏白色闪光（`FlashEffect.gd`，字段 `color`、`duration`、`blocking`） |
| `zoom_pulse.tres` | `ZoomEffect` | **自定义特效示例**：以屏幕中心为轴缩放冲击（`ZoomEffect.gd`，字段 `scale_multiplier`、`duration`、`blocking`） |

自定义新特效时，新建一个 `extends EffectContent` 的脚本并重写 `apply()` 即可；可参考 `resource/effect/FlashEffect.gd` 与 `resource/effect/ZoomEffect.gd`，再把配置好的 `.tres` 放进章节 `body` 使用。使用到的特效会自动出现在编辑器的特效列表中。

---

## 槽位与角色

### 槽位 `GalSlot.Slot`

- `No = -1`：无槽位。文本中始终按旁白处理（不显示说话人名字）；移除角色时表示移除全部。
- `Auto = 0`：自动槽位。
  - 文本中：如果场景里出现过角色，沿用上一个角色（最近添加或说话）的名字；从未出现过角色时不显示名字。移除角色后名字仍保留。
  - 添加角色时：Left → Right → Center 依次选择空槽；三个都占用时顶替 Right。
  - 移除角色时：按 Center → Right → Left 的顺序移除一个。
- `Left = 1` / `Right = 2` / `Center = 3`：左 / 右 / 中立绘槽位。

三个槽位按播放区域宽度的 27% / 73% / 50% 定位，立绘底边对齐到区域高度的 92%，窗口尺寸变化时自动重新布局。右侧槽位默认水平翻转（`GalScene.flip_right_characters`）。

### 角色资源

```gdscript
class_name GalCharacter extends Resource
var name: String          # 说话人显示名
var des: String           # 备注
var texture: Texture2D    # 立绘
var display_scale: float  # 缩放，默认 0.5
var offset: Vector2       # 底边居中基础上的像素偏移
var flip_h: bool          # 角色自身翻转
```

---

## 播放控制与信号

```gdscript
func start()            # 重置并从头播放
func restart()          # 同 start()
func advance()          # 前进一步；打字中则先补全文本
func play()             # 兼容入口：未播放则 start()，否则 advance()
func set_auto_advance(enabled)  # 自动播放：打字完成后等 auto_delay 秒前进
func set_fast_forward(enabled)  # 快进：立即完成打字并连续推进（跳过可跳过的等待）
func get_history()      # 历史记录副本 [{"speaker": ..., "text": ...}]
func clear_history()

signal chapter_finish   # 章节结束（只发一次）
signal chapter_started
signal content_started(content: GalContent)
signal text_shown(content: TextContent)
signal text_typed
signal character_added(character: GalCharacterNode)
signal character_removed(slot: int)
signal auto_advance_changed(enabled: bool)
signal fast_forward_changed(enabled: bool)
signal history_added(speaker: String, text: String)
signal custom_event(event_name: String, args: Array)
```

- 鼠标左键点击任意位置推进；空格 / 回车（`ui_accept`）同样可以推进。
- 打字机速度由 `characters_per_second` 控制，`<= 0` 表示立即显示。
- 自动播放与快进也可以在检查器中勾选 `auto_advance` / `fast_forward`，或运行时调用对应方法。建议在外部按钮或快捷键中切换。
- 历史记录只记录非空文本，`restart()` 不会清空；需要清空时调用 `clear_history()`。
- 每行语音通过 `TextContent.voice` 指定，显示该行时播放，切换行、结束或重播时停止。
- `MusicContent` 默认循环（自动处理 MP3 / OGG / WAV 的 loop，其它流类型在播放结束后重播），`loop = false` 可改为只播一遍；同一首歌再次执行只更新音量，不会从头重播。章节结束或 `restart()` 时停止。
- 所有 `EffectContent` 子类在快进模式下会立即跳到结束状态，不占用时间；`apply()` 会收到 `instant = true`。

---

## 可视化编辑器套件

插件内含一套独立的、类似 IDE 的可视化编辑器，顶部工具栏 **TopBar** 提供：

- **保存**按钮（立即保存当前资源到原路径）
- 当前编辑资源的 `res://` 路径显示
- **编辑模式切换**下拉框：`通用`（主编辑器）、`作家`（WriterEditor）、`动画师`（AnimatorEditor）
- **自动保存**：修改内容后约 0.5 秒防抖保存；一次编辑操作完成（失焦 / 提交）时立即落盘；切换模式或退出场景前会先把待保存改动写入磁盘

三种模式共享同一个章节上下文：切换模式时会把当前 `cur_file` 传给新编辑器，不会丢失正在编辑的章节。在文件树中双击角色资源，可以从任意模式直接跳转到动画师模式编辑该角色。

### 1. 通用模式（主编辑器 `main_gal_editor.tscn`）

面向章节结构的精细编辑，整体为三栏布局：

- **左侧 TabContainer（LeftTabs）**：`文件树` / `章节内容` 两个标签页
- **中间**：`RunPreview` 运行预览（嵌入播放当前章节，随左侧选中的条目跳转）
- **右侧**：`ChapterBodyItemEditor` 当前条目的属性面板

#### 章节内容列表（`ChapterBodyEditor.tscn`，节点名 `ChapterBodyItems`）

- 顶部 **＋ 添加内容** 菜单：文本、换背景、添加角色、移除角色、等待（基础内容）
- 工具按钮：上移、下移、复制、删除
- 列表条目显示类型图标 + 类型名 + 内容摘要
- **双击文本条目**：直接在列表中展开内联输入框编辑文本；`Ctrl+Enter` 完成，`Esc` 取消；失焦也会提交
- **双击背景条目**：直接弹出 `ImagePicker` 图片选择器更换背景（带「浏览其他文件…」回退到 FileDialog）
- 其它条目双击仅选中，由右侧属性面板编辑
- `allow_effect_contents` 开关（默认 `false`）：开启后在添加菜单的基础内容下方追加分隔线及特效类内容：转场（FadeContent）、震动（ShakeContent）、CG（CgContent）、移动角色（MoveCharacterContent）、缩放角色（ScaleCharacterContent）、闪光（FlashEffect）、缩放冲击（ZoomEffect）。**仅动画师模式开启**。

#### 条目属性面板（`ChapterBodyItemEditor.tscn`）

- 根据条目的导出属性动态生成控件（文本、槽位下拉、图片贴图选择、SpinBox 数值、CheckBox、颜色、音频流、子内容列表等）
- 文本条目下方提供 **「去作家模式编辑」** 按钮，一键切换到作家模式
- 内联编辑提交后会自动刷新面板

#### 运行预览（`RunPreview.tscn`）

- 将章节嵌入 `GalScene` 播放，按面板大小等比缩放（虚拟设计分辨率 1152×648）
- 控制按钮：重播、下一步、自动播放
- `jump_to_content(index)`：静默还原并跳到指定条目，与左侧列表选中保持同步（用于选中条目 / 修改背景时的实时预览）

### 2. 作家模式（`WriterEditor.tscn`）

面向剧本文字的精简编辑，左侧文件树 + 右侧 `GalTextEditor` 剧本卡片流：

- **文本卡片**：点击说话角色按钮可切换 自动 / 旁白 / 左侧 / 右侧 / 中间 / 自定义名称；下方 `TextEdit` 直接编辑台词，支持实时自动保存
- **背景卡片**：点击「更改背景」使用 `ImagePicker` 选择图片，支持清除背景
- **其它内容**：以只读摘要提示行显示，需回到「通用」模式编辑
- 工具栏提供 **添加文本** / **添加背景** 按钮
- `edit_committed` 信号在失焦等提交时机触发，立即自动保存

### 3. 动画师模式（`AnimatorEditor.tscn`）

面向演出 / 角色 / 动画调试的双模式编辑器：

**左侧 TabContainer（LeftTabs）**：
- `文件树`：显示 `resource_root`（默认 `res://resource/gal/`）下的**完整资源树**（角色 + 章节等 `.tres`）
- `章节内容`：`ChapterBodyItems`，`allow_effect_contents = true`

**点击角色 → 角色编辑模式**（自动切到「文件树」标签）：
- **CharacterPreview**：按 1152×648 等比显示立绘，带槽位锚点 / 地面参考线，可切换 左 / 右 / 中 槽位预览；**直接拖拽立绘调整 `offset`**，支持重置偏移；右侧槽位默认自动翻转
- **角色属性面板**：角色名称、备注、立绘贴图（文本路径 + 浏览按钮调起 `ImagePicker` + 清空）、显示缩放 `display_scale`、偏移 X/Y、水平翻转 `flip_h`
- 拖拽 / 修改实时同步并自动保存

**点击章节 → 章节编辑模式**（自动切到「章节内容」标签，界面与主编辑器一致并增强）：
- **左侧「章节内容」**：Body Items 列表，支持添加效果类内容（见上文 `allow_effect_contents`），以及上移 / 下移 / 复制 / 删除、双击文本内联编辑、双击背景选图
- **中间偏上**：`RunPreview` 运行预览
- **中间偏下**：**章节特效面板**（位于运行预览下方），标题行显示「章节特效　共 N 个特效」，列表完整列出章节中使用的所有特效（递归收集 `TogetherContent` 内嵌套特效，格式如 `[3.1] 转场（0.70 秒）`），点击条目会选中所属顶层条目并在右侧直接编辑该特效（包括嵌套特效）
- **右侧**：`ChapterBodyItemEditor` 条目 / 特效属性面板

### 文件树（`FileTree.tscn`）

- 递归扫描 `root_path`，以可折叠的树状列表显示文件夹和资源文件
- `extensions` 过滤文件后缀（默认 `.tres`），`show_hidden`、`expand_all_by_default` 可配置
- 单击发出 `file_selected(path)`，双击发出 `file_activated(path)`
- 支持 `select_path(path)` 高亮当前编辑资源；刷新时保留展开状态

### 图片选择器（`ImagePicker.tscn`，`GalImagePicker extends Window`）

- 网格缩略图快速预览，支持按文件名 / 路径搜索
- 为避免图片过多卡顿：打开时优先加载 GalTalk 自带素材（`builtin_root = res://addons/gal_talk/asset/`），其余目录（`search_roots`，默认含 `res://asset/`）的图片在后续帧分批慢慢加载
- 点击缩略图即选中并发出 `image_selected(path)`；「浏览其他文件…」可打开 FileDialog 选择任意项目图片
- 在章节内容、作家模式背景、条目属性贴图、动画师角色贴图等多处统一复用

---

## 资源目录结构与示范资源

```
addons/gal_talk/
├── plugin.cfg                  # 插件配置（名称 GalTalk / 版本 0.9.2 / 作者 derFolder）
├── gal_talk.gd                 # EditorPlugin：工具菜单 Open GalTalk Demo
├── README.md                   # 插件说明
├── asset/                      # 自带素材：图标、背景、示例音效等
├── script/
│   ├── GalTalk.gd              # 静态入口 GalTalk.get_scene_by_chapter()
│   ├── GalChapter.gd           # 章节资源
│   ├── GalSlot.gd              # 槽位枚举与定位
│   ├── character/GalCharacter.gd
│   └── content/                # 所有 GalContent 内容脚本
├── scene/
│   ├── gal_scene.tscn/.gd      # 运行时播放器 GalScene
│   ├── node/gal_character_node.gd
│   └── editor/                 # 编辑器套件
│       ├── main_gal_editor.tscn/.gd   # 通用模式主编辑器
│       ├── WriterEditor.tscn / writer_editor.gd
│       ├── AnimatorEditor.tscn / animator_editor.gd
│       └── node/               # 编辑器组件（TopBar、FileTree、RunPreview、
│                               #   ChapterBodyEditor、ChapterBodyItemEditor、
│                               #   GalTextEditor、ImagePicker、CharacterPreview）
├── resource/
│   ├── GalTalk0.4Theme.tres    # 编辑器主题
│   └── effect/                 # 示范特效资源与自定义特效示例（FlashEffect / ZoomEffect）
└── demo/                       # 演示场景、章节与角色
```

---

## 演示场景

打开 `addons/gal_talk/demo/demo.tscn` 并运行（F6），或使用菜单 `工具 → Open GalTalk Demo`。演示只使用插件内的背景与图标资源，覆盖背景、双角色、说话人切换、Auto / No 槽位、震动、立绘移动与缩放、CG、全屏淡入淡出、等待、BBCode、自定义事件、隐藏文本框和结束重播。

---

## 兼容性与迁移

### 独立性与兼容性

- 插件内不出现 `res://asset`、`res://resource`、其它 addon 路径或项目 autoload 名称（编辑器默认资源根目录等通过导出变量配置，可在检查器修改）。
- 音频使用插件自己创建的 `AudioStreamPlayer`，音频总线不存在时回退到 `Master`。
- 场景使用 Godot 默认主题；名称、文本、面板均为普通 Control。
- 旧版 API 保持可用：`GalTalk.get_scene_by_chapter()`、`GalScene.chapter_finish`、`GalScene.play()`、`GalScene.run_content()`、`GalChapter.next()`、`GalSlot.get_pos()`。
- 旧资源中的 `slot = 1 / 2`、`BgContent.bg`、`TextContent.text`、`AddCharacterContent.character` 无需迁移。
- `FadeContent` / `ShakeContent` / `CgContent` / `MoveCharacterContent` / `ScaleCharacterContent` 已统一改为继承 `EffectContent`，字段与序列化格式保持不变，旧 `.tres` 无需迁移。

### 从 0.7 迁移

- 新增 `GalSlot.Slot.Center = 3`，`AddCharacterContent` 的 `Auto` 会在左、右都占用时使用中间槽。
- `TextContent` 的 `Auto` 语义变更：以前等同旁白，现在会沿用上一个角色名；需要旁白请显式设置 `slot = -1`（No）。
- `RemoveCharacterContent` 的 `Auto` 语义变更：以前移除全部，现在按 Center → Right → Left 移除一个；需要全部移除请用 `No` 或 `remove_all = true`。

### 从 0.6 迁移

- 内容类去掉 `Gal` 前缀（`GalContent` 基类保持不变）：`TextContent`、`BgContent`、`SlotContent`、`AddCharacterContent`、`RemoveCharacterContent`、`TogetherContent`、`WaitContent`、`MusicContent`、`SoundContent`、`SignalContent`、`HideTextContent`。
- 脚本文件名仍保留 `Gal` 前缀，`.tres` / `.tscn` 按路径引用，资源无需修改；只有 GDScript 中直接写旧类名的代码需要改成新类名。
- 其它入口类名保持不变：`GalScene`、`GalChapter`、`GalTalk`、`GalSlot`、`GalCharacter`、`GalCharacterNode`。

### 从 0.5 / 0.4 迁移

- 新增字段全部带默认值，旧资源无需修改。
- `SignalContent` 通过 `custom_event` 信号与项目通信，插件不会调用项目里的任何方法。
- 自动播放 / 快进默认关闭。
- `GalSlotrContent.gd` 文件更名为 `GalSlotContent.gd`（`class_name` 现为 `SlotContent`）。
- `GalChapter.index` 不再参与播放；每次播放都从头开始。
- `GalCharacterNode._init()` 改为可选参数；旧的 `GalCharacterNode.new(res)` 仍可用。
- `GalTalk.character_mod_size` 标记为废弃，但保留。
