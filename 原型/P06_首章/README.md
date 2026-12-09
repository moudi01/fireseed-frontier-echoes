# P06 首章

用 Godot 4.7.2 编辑 `project.godot`。战斗与界面使用 GDScript，玩法状态通过 `sidecar/` 对接固定版本的 Python 运行时。

## 过场制作与回看

在 `cutscene_sequences.json` 编辑镜头顺序。正式图按表内文件名放在 `P06.exe` 同级的 `cutscenes/<id>/`，下次打开过场即生效。随包发布时放入 `assets/cutscenes/<id>/`，在 `发布维护/p06-asset-sources.txt` 登记来源与 SHA-256 后重新构建。播放器依次选外置图、包内图、`fallback` 指定的已有底图，最后使用程序化分镜板。可选的 `portrait_slot` 同样按槽位文件名查找。

- `shot_from`、`shot_to` 使用原图归一化的 `[x, y, 宽, 高]`。推拉时间 `pan_duration` 和转场时间 `fade_duration` 均为秒。转场可选 `EMBER`、`INK`、`FLASH`。低动态按统一转场时长淡化并固定取景。
- 每个镜头可直接填写 `speaker`、`lines` 字符串数组。样片用 `source` 引用既有开场行、章节记录或阿铎剧本文字。可选的 `audio_scene`、`sfx_cue` 使用 P06 音频目录中的键，关键声音另填可见的 `cue_label`。默认等玩家确认，设置 `wait_for_input: false` 和 `auto_hold` 后按秒自动翻句。
- 北门首播沿用原有演出和输入，读取同一组分镜槽。首章交档、阿铎战报首次提交后播放相应记录。在暮汀的「远征日志」中可回看；旧存档按既有剧情事实解锁。`replay_key` 为只读剧情投影中的布尔字段路径，`opening` 由开场流程提供。
- 点击画面、空格或聚焦「继续」后按 Enter 步进。← 回到上一句，H 展开对白记录，Page Up / Page Down 翻阅记录，Esc 打开设置，S 跳过整段。

先按[制作环境恢复](../../文档/制作环境恢复.md)还原输入，在本目录运行 `.\build_windows.ps1`，构建输出位于 `build/windows-*/`。使用 `.\playtest.cmd --scene book-slot-swap` 直接进入换书场景。`playtest.cmd --help` 列出启动和读档参数。
