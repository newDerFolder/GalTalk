# GalTalk

一个**自包含**的 Godot 4 视觉小说 / 对话播放插件。零外部依赖：不依赖任何其它 addon、autoload、项目代码或项目资源，整个 `addons/gal_talk` 文件夹可直接复制到任意 Godot 4 项目使用。

- Godot 版本：4.7（4.4+ 均可）
- 插件版本：0.9.2
- 授权/作者：见 `plugin.cfg`

## 安装

1. 把整个 `addons/gal_talk` 文件夹复制到目标项目的 `addons/` 下。
2. （可选）在 `项目设置 → 插件` 中启用 **GalTalk**，菜单栏的 `工具 → Open GalTalk Demo` 可直接打开演示。
3. 不需要把任何 GalTalk 脚本注册为 autoload。

插件只引用 `res://addons/gal_talk/` 内的资源，使用 Godot 默认主题，不读写 `ProjectSettings`，只使用内置的 `ui_accept` 输入动作。

## 快速开始

```gdscript
var chapter: GalChapter = load("res://addons/gal_talk/demo/demo_chapter.tres")
var gal := GalTalk.get_scene_by_chapter(chapter)
gal.chapter_finish.connect(func(): print("播放完毕"))
add_child(gal)
```

`GalScene` 默认在加入场景树后自动播放；想手动控制可先设置 `gal.autoplay = false`。

## 内容类型

章节是一个 `GalChapter` 资源，`body` 是 `GalContent` 数组。播放时：

- **瞬时内容**（背景、角色增删、音乐、音效、Together）执行后自动继续。
- **阻塞内容**（文本、等待）会暂停自动推进，等待玩家输入或计时结束。

| 类型 | 字段 | 说明 |
|---|---|---|
| `BgContent` | `bg: Texture2D` | 切换背景，带淡入 |
| `TextContent` | `text: String`、`slot: Slot`、`speaker_override: String`、`voice: AudioStream`、`voice_volume_db: float` | 显示文本；`slot = Auto` 沿用上一个角色名，`slot = No` 强制旁白；支持 BBCode；可附带本行语音 |
| `AddCharacterContent` | `character: GalCharacter`、`slot: Slot` | 显示 / 替换指定槽位的立绘；`Auto` 依次使用 Left → Right → Center，占满后顶替 Right |
| `RemoveCharacterContent` | `slot: Slot`、`remove_all: bool` | 移除指定槽位；`No` 移除全部；`Auto` 按 Center → Right → Left 移除一个 |
| `TogetherContent` | `contents: Array[GalContent]` | 一次性执行一组内容，可嵌套 |
| `WaitContent` | `seconds: float`、`skippable: bool` | 等待指定秒数；等待期间可点击跳过 |
| `MusicContent` | `stream: AudioStream`、`volume_db: float`、`stop: bool`、`loop: bool` | 切换 / 停止 BGM；默认循环，直到另一条 MusicContent 替换或停止它 |
| `SoundContent` | `stream: AudioStream`、`volume_db: float` | 播放一次性音效 |
| `SignalContent` | `event_name: String`、`args: Array` | 触发 `GalScene.custom_event(event_name, args)`，供项目侧接入 |
| `HideTextContent` | `clear: bool` | 隐藏文本框；`clear=true` 时同时清空说话人与文本 |
| `EffectContent` | （基类，无字段） | 特效内容基类；默认不实现效果，需继承并重写 `apply()`，见下节 |
| `FadeContent` | `color: Color`、`fade_in_time`、`hold`、`fade_out_time` | 继承 `EffectContent`；全屏遮罩转场：淡入到指定颜色再淡出，整段阻塞播放 |
| `ShakeContent` | `strength: float`、`duration: float`、`frequency: float` | 继承 `EffectContent`；立绘与文本框震动；背景不动，避免露出边缘 |
| `CgContent` | `texture: Texture2D`、`fade_time: float`、`blocking: bool` | 继承 `EffectContent`；全屏 CG（显示在背景之上、立绘之下）；`texture` 为空时淡出清除 |
| `MoveCharacterContent` | `slot: Slot`、`offset: Vector2`、`duration: float`、`blocking: bool` | 继承 `EffectContent`；立绘相对槽位默认位置平移动画，偏移会在窗口缩放后保持 |
| `ScaleCharacterContent` | `slot: Slot`、`multiplier: float`、`duration: float`、`blocking: bool` | 继承 `EffectContent`；立绘缩放动画，`multiplier` 相对角色 `display_scale` |

## 特效内容（EffectContent）

所有演出 / 特效类内容统一继承 `EffectContent`（`script/content/GalEffectContent.gd`）。`EffectContent` 本身是**基类**：默认的 `apply()` 只输出警告、不产生任何效果，需要子类重写来真正实现特效。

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
scene.effect_get_layer(key, z_index, texture_layer := false) -> Control  # 获取 / 创建全屏图层；z_index <= 0 时位于立绘之下
scene.effect_set_tween(key, tween)   # 登记 Tween（替换同 key 旧 Tween），重置时统一终止
scene.effect_kill_tween(key)         # 终止并移除指定 key 的 Tween
scene.effect_wait(seconds, skippable := false) -> bool  # 阻塞等待；快进 / 静默还原时不等待
scene.effect_layout_area() -> Vector2        # 当前演出区域尺寸
scene.effect_set_slot_offset(slot, offset)   # 更新槽位偏移缓存
scene.effect_set_slot_scale(slot, multiplier) # 更新槽位缩放缓存
scene.effect_set_state(key, value) / scene.effect_get_state(key, default) / scene.effect_erase_state(key)
```

`res://addons/gal_talk/resource/effect/` 下提供了一组可直接使用的示范特效：

| 资源 | 类型 | 说明 |
|---|---|---|
| `fade_black.tres` / `fade_white.tres` | `FadeContent` | 黑色 / 白色全屏转场 |
| `shake_light.tres` / `shake_heavy.tres` | `ShakeContent` | 轻微 / 强烈震动 |
| `cg_clear.tres` | `CgContent` | 淡出清除当前 CG |
| `move_up.tres` | `MoveCharacterContent` | 左侧角色上移 |
| `scale_pop.tres` | `ScaleCharacterContent` | 左侧角色放大 |
| `flash_white.tres` | `FlashEffect` | **自定义特效示例**：全屏白色闪光（`FlashEffect.gd`） |
| `zoom_pulse.tres` | `ZoomEffect` | **自定义特效示例**：以屏幕中心为轴缩放冲击（`ZoomEffect.gd`） |

自定义新特效时，新建一个 `extends EffectContent` 的脚本并重写 `apply()` 即可；可参考 `resource/effect/FlashEffect.gd` 与 `resource/effect/ZoomEffect.gd`，再把配置好的 `.tres` 放进章节 `body` 使用。

## 槽位

`GalSlot.Slot`：

- `No = -1`：无槽位。文本中始终按旁白处理（不显示说话人名字）；移除角色时表示移除全部。
- `Auto = 0`：自动槽位。
  - 文本中：如果场景里出现过角色，沿用上一个角色（最近添加或说话）的名字；从未出现过角色时不显示名字。移除角色后名字仍保留。
  - 添加角色时：Left → Right → Center 依次选择空槽；三个都占用时顶替 Right。
  - 移除角色时：按 Center → Right → Left 的顺序移除一个。
- `Left = 1` / `Right = 2` / `Center = 3`：左 / 右 / 中立绘槽位。

三个槽位按播放区域宽度的 27% / 73% / 50% 定位，立绘底边对齐到区域高度的 92%，窗口尺寸变化时会自动重新布局。右侧槽位默认水平翻转（`GalScene.flip_right_characters`）。

## 角色资源

```gdscript
class_name GalCharacter extends Resource
var name: String          # 说话人显示名
var des: String           # 备注
var texture: Texture2D    # 立绘
var display_scale: float  # 缩放，默认 0.5
var offset: Vector2       # 底边居中基础上的像素偏移
var flip_h: bool          # 角色自身翻转
```

## 播放控制

`GalScene` 公开方法 / 信号：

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
- 自动播放与快进也可以在编辑器里直接勾选 `auto_advance` / `fast_forward`，或运行时调用 `set_auto_advance()` / `set_fast_forward()`。建议在外部按钮或快捷键中切换这两个状态。
- 历史记录只记录非空文本，`restart()` 不会清空；需要清空时调用 `clear_history()`。
- 每行语音通过 `TextContent.voice` 指定，显示该行时播放，切换行、结束或重播时停止。
- `MusicContent` 默认循环（自动处理 MP3 / OGG / WAV 的 loop，其它流类型在播放结束后重播），`loop = false` 可改为只播一遍；同一首歌再次执行只更新音量，不会从头重播。章节结束或 `restart()` 时停止。
- 所有 `EffectContent` 子类（`FadeContent` / `ShakeContent` / `CgContent` / `MoveCharacterContent` / `ScaleCharacterContent` 以及自定义特效）在快进模式下会立即跳到结束状态，不占用时间；`apply()` 会收到 `instant = true`。
- 绘制层级固定为：背景 < CG < 立绘（说话角色再高一层）< 对话框（`z_index = 10`）< 全屏转场遮罩（`z_index = 100`），立绘不会盖住对话框。

## 独立性与兼容性

- 插件内不出现 `res://asset`、`res://resource`、其它 addon 路径或项目 autoload 名称。
- 音频使用插件自己创建的 `AudioStreamPlayer`，音频总线不存在时回退到 `Master`。
- 场景使用 Godot 默认主题；名称、文本、面板均为普通 Control。
- 旧版 API 保持可用：`GalTalk.get_scene_by_chapter()`、`GalScene.chapter_finish`、`GalScene.play()`、`GalScene.run_content()`、`GalChapter.next()`、`GalSlot.get_pos()`。
- 旧资源中的 `slot = 1 / 2`、`BgContent.bg`、`TextContent.text`、`AddCharacterContent.character` 无需迁移。
- `FadeContent` / `ShakeContent` / `CgContent` / `MoveCharacterContent` / `ScaleCharacterContent` 已统一改为继承 `EffectContent`，字段与序列化格式保持不变，旧 `.tres` 无需迁移（`MoveCharacterContent` / `ScaleCharacterContent` 仍保留导出的 `slot` 字段）。

### 从 0.7 迁移

- 新增 `GalSlot.Slot.Center = 3`，`AddCharacterContent` 的 `Auto` 会在左、右都占用时使用中间槽。
- `TextContent` 的 `Auto` 语义变更：以前等同旁白，现在会沿用上一个角色名；需要旁白请显式设置 `slot = -1`（No）。默认 `slot` 仍是 Auto 的旧资源在角色登场后会开始显示名字。
- `RemoveCharacterContent` 的 `Auto` 语义变更：以前移除全部，现在按 Center → Right → Left 移除一个；需要全部移除请用 `No` 或 `remove_all = true`。

### 从 0.6 迁移

- 内容类去掉 `Gal` 前缀（`GalContent` 基类保持不变）：`TextContent`、`BgContent`、`SlotContent`、`AddCharacterContent`、`RemoveCharacterContent`、`TogetherContent`、`WaitContent`、`MusicContent`、`SoundContent`、`SignalContent`、`HideTextContent`。
- 脚本文件名仍保留 `Gal` 前缀，`.tres` / `.tscn` 按路径引用，资源无需修改；只有 GDScript 中直接写旧类名的代码需要改成新类名。
- 其它入口类名保持不变：`GalScene`、`GalChapter`、`GalTalk`、`GalSlot`、`GalCharacter`、`GalCharacterNode`。

### 从 0.5 迁移

- 新增字段全部带默认值，旧资源无需修改。
- `SignalContent` 通过 `custom_event` 信号与项目通信，插件不会调用项目里的任何方法。
- 自动播放 / 快进默认关闭。

### 从 0.4 迁移

- `GalSlotrContent.gd` 文件更名为 `GalSlotContent.gd`（`class_name` 现为 `SlotContent`）。
- `GalChapter.index` 不再参与播放；每次播放都从头开始。
- `GalCharacterNode._init()` 改为可选参数；旧的 `GalCharacterNode.new(res)` 仍可用。
- `GalTalk.character_mod_size` 标记为废弃，但保留。

## 演示

打开 `addons/gal_talk/demo/demo.tscn` 并运行（F6），或使用菜单 `工具 → Open GalTalk Demo`。演示只使用插件内的背景与图标资源，覆盖背景、双角色、说话人切换、Auto / No 槽位、震动、立绘移动与缩放、CG、全屏淡入淡出、等待、BBCode、自定义事件、隐藏文本框和结束重播。
