# 《仓库夜班》来源与授权

这份文件逐个文件登记交付包的来历。`evidence/baseline/` 里的留档由脚本实跑生成，已经逐件登记在表里；
`evidence/rerun/`、引擎自己生成的 `.godot/`、`*.uid`、`*.import` 不登记。

来历照实说：目录里的代码和文档文字由 DeepSeek（deepseek-flash，版本
DeepSeek-V4.1-Flash-1214）编写；日志由脚本实跑生成，截图由游戏引擎渲染生成。
题目、说明书样稿、挑错意见、画面样子都记在`ai_trace/`，想看就翻。

模型版本的依据：DeepSeek 官方接口文档 2026-12-14 的更新说，`deepseek-flash` 由
`DeepSeek-V4.1-Flash-1214` 提供，所以这里按 `deepseek-flash` 就是 `DeepSeek-V4.1-Flash-1214` 来写。

授权：本项目代码和文档允许用于模型训练与评测，允许改写加工，这条授权可以一路给到客户。

## 文件清单

每行一个文件，第一格是相对路径。

| 路径 | 谁做的 | 模型或工具 | 许可证 |
| --- | --- | --- | --- |
| `REQUIREMENTS.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `TRACE.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `CHANGELOG.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `README.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `SOURCES.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `LICENSE.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `tests/README.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `playtest/PLAN.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `playtest/feedback.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `playtest/rubric.json` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `playtest/inputs.jsonl` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `.gitignore` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `.dockerignore` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `ai_trace/step1.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `ai_trace/step2.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `ai_trace/step3.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `ai_trace/step4.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `ai_trace/step5.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `ai_trace/step5b.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `ai_trace/step6.md` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `playtest/run.jsonl` | 三局试玩经 env/play.sh 逐行收发生成 | Godot 4.8-stable、bash | 本项目 MIT |
| `playtest/a.png` | 照 run.jsonl 里的输入重放，第 5 行的截图，事后补截的 | Godot 4.8-stable | 本项目 MIT |
| `playtest/win.png` | 照 run.jsonl 里的输入重放，第 87 行的截图，事后补截的 | Godot 4.8-stable | 本项目 MIT |
| `playtest/lose.png` | 照 run.jsonl 里的输入重放，第 106 行的截图，事后补截的 | Godot 4.8-stable | 本项目 MIT |
| `licenses/Godot.txt` | 从引擎的 Engine.get_license_text() 原样取出 | Godot 4.8-stable | MIT（Godot Engine） |
| `reference/main.tscn` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/project.godot` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/sim/constants.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/sim/inspect_chase.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/sim/order_queue.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/sim/sim.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/sim/sound.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/audio.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/audio_synth.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/avatar.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/brush.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/buttons.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/cards.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/cast_art.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/field.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/figure.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/game.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/glow.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/help_panel.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/help_toggle.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/icons.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/look.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/look_art.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/look_panels.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/modal.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/orders.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/paint.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/pathfind.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/result_panel.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/room_map.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/route_draw.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/sound_toggle.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/squad_art.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/toast.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/top_sign.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/vision.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/warehouse.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/warehouse_fixtures.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/warehouse_pipes.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `reference/ui/words.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/main.tscn` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/project.godot` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/sim/constants.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/sim/inspect_chase.gd` | 在 reference/ 上改：查看与追击这一层掏成空壳，`enter_inspect`、`tick_inspect`、`enter_return`、`pick_sound`、`walk_toward`、`advance_along`、`cut_to_circle` 删掉，`enter_chase`、`listen`、`move_inspect`、`move_chase` 只剩接口说明和 `pass`，签名照留 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/sim/order_queue.gd` | 在 reference/ 上改：暂停和指令队列这一层掏成空壳，`frozen` 恒返回 false，`queued` 恒返回 false，`set_paused`、`enqueue`、`withdraw_last` 返回写死的失败结果，`clear` 只剩 `pass`，`take_next` 恒返回 null | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/sim/sim.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/sim/sound.gd` | 在 reference/ 上改：脚步声这一层掏成空壳，`step_radius` 和 `reach` 恒返回 0.0，`crossed_cells` 恒返回空数组，`wall_count` 恒返回 0，`heard` 恒返回 false，`_closer_first` 删掉 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/audio.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/audio_synth.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/avatar.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/brush.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/buttons.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/cards.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/cast_art.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/field.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/figure.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/game.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/glow.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/help_panel.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/help_toggle.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/icons.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/look.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/look_art.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/look_panels.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/modal.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/orders.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/paint.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/pathfind.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/result_panel.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/room_map.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/route_draw.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/sound_toggle.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/squad_art.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/toast.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/top_sign.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/vision.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/warehouse.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/warehouse_fixtures.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/warehouse_pipes.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `starter/ui/words.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/main.tscn` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/project.godot` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/sim/constants.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/sim/inspect_chase.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/sim/order_queue.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/sim/sim.gd` | 在 reference/ 上改一处：`step()` 里暂停那一支不再直接返回，照样给每名敌人累加 `inspect_ticks`、`aim_ticks`、`fire_cooldown`、`lost_elapsed`、`search_ticks`，暂停时敌人计时仍在走（只挂 T01） | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/sim/sound.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/audio.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/audio_synth.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/avatar.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/brush.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/buttons.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/cards.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/cast_art.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/field.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/figure.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/game.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/glow.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/help_panel.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/help_toggle.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/icons.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/look.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/look_art.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/look_panels.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/modal.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/orders.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/paint.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/pathfind.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/result_panel.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/room_map.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/route_draw.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/sound_toggle.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/squad_art.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/toast.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/top_sign.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/vision.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/warehouse.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/warehouse_fixtures.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/warehouse_pipes.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_a/ui/words.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/main.tscn` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/project.godot` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/sim/constants.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/sim/inspect_chase.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/sim/order_queue.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/sim/sim.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/sim/sound.gd` | 在 reference/ 上改一处：`reach()` 直接返回 `step_radius(gait)`，不再按穿了几道墙折半，声音穿墙不衰减（只挂 T04） | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/audio.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/audio_synth.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/avatar.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/brush.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/buttons.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/cards.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/cast_art.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/field.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/figure.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/game.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/glow.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/help_panel.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/help_toggle.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/icons.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/look.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/look_art.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/look_panels.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/modal.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/orders.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/paint.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/pathfind.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/result_panel.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/room_map.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/route_draw.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/sound_toggle.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/squad_art.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/toast.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/top_sign.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/vision.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/warehouse.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/warehouse_fixtures.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/warehouse_pipes.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `broken_b/ui/words.gd` | 照 `reference/` 原样复制 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `tests/check.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `tests/run.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `tests/t01.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `tests/t02.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `tests/t03.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `tests/t04.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `tests/t05.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `tests/t06.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `tests/t07.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `tests/t08.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/Dockerfile` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214）；基础镜像 Debian 12 | 本项目 MIT |
| `env/check_layout.sh` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/demo.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/demo.sh` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/play.sh` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/playtest_judge.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/playtest_pixels.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/shot.gd` | DeepSeek 编写，第六步改了一处停时钟的时机 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/shot.sh` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/smoke.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/test.sh` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/text_main.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/ui_check.gd` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/verify.sh` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `env/verify_playtest.sh` | DeepSeek 编写 | deepseek-flash（DeepSeek-V4.1-Flash-1214） | 本项目 MIT |
| `evidence/baseline/step2_smoke.log` | 由 `env/smoke.gd` 实跑生成的启动自检日志 | Godot 4.8-stable | 本项目 MIT |
| `evidence/baseline/step3_reference_test.log` | 由 `env/test.sh reference` 实跑生成的跑题日志 | Godot 4.8-stable、bash | 本项目 MIT |
| `evidence/baseline/step4_starter_test.log` | 由 `env/test.sh starter` 实跑生成的跑题日志 | Godot 4.8-stable、bash | 本项目 MIT |
| `evidence/baseline/step4_broken_a_test.log` | 由 `env/test.sh broken_a` 实跑生成的跑题日志 | Godot 4.8-stable、bash | 本项目 MIT |
| `evidence/baseline/step4_broken_b_test.log` | 由 `env/test.sh broken_b` 实跑生成的跑题日志 | Godot 4.8-stable、bash | 本项目 MIT |
| `evidence/baseline/step5_playtest_replay.log` | 由 `env/verify_playtest.sh` 实跑生成的重放日志 | Godot 4.8-stable、bash、Xvfb、Mesa | 本项目 MIT |
| `evidence/baseline/run.jsonl` | 由文字入口 `env/play.sh` 实跑生成的三局逐行收发记录 | Godot 4.8-stable、bash | 本项目 MIT |
| `evidence/baseline/a.png` | 由游戏引擎按文字入口输入渲染生成的截图 | Godot 4.8-stable、Xvfb、Mesa | 本项目 MIT |
| `evidence/baseline/win.png` | 由游戏引擎按文字入口输入渲染生成的结算截图 | Godot 4.8-stable、Xvfb、Mesa | 本项目 MIT |
| `evidence/baseline/lose.png` | 由游戏引擎按文字入口输入渲染生成的失败结算截图 | Godot 4.8-stable、Xvfb、Mesa | 本项目 MIT |
| `evidence/baseline/step6_docker_build.log` | 由 `env/verify.sh` 第 1 步实跑生成的镜像构建日志 | Docker、bash | 本项目 MIT |
| `evidence/baseline/step6_layout.log` | 由 `env/verify.sh` 第 2 步实跑生成的目录自检日志 | Docker、bash、Godot 4.8-stable | 本项目 MIT |
| `evidence/baseline/step6_reference_test.log` | 由 `env/verify.sh` 第 3 步实跑生成的容器内跑题日志 | Docker、Godot 4.8-stable、bash | 本项目 MIT |
| `evidence/baseline/step6_starter_test.log` | 由 `env/verify.sh` 第 4 步实跑生成的容器内跑题日志 | Docker、Godot 4.8-stable、bash | 本项目 MIT |
| `evidence/baseline/step6_broken_a_test.log` | 由 `env/verify.sh` 第 4 步实跑生成的容器内跑题日志 | Docker、Godot 4.8-stable、bash | 本项目 MIT |
| `evidence/baseline/step6_broken_b_test.log` | 由 `env/verify.sh` 第 4 步实跑生成的容器内跑题日志 | Docker、Godot 4.8-stable、bash | 本项目 MIT |
| `evidence/baseline/step6_playtest_replay.log` | 由 `env/verify.sh` 第 5 步实跑生成的容器内重放日志 | Docker、Godot 4.8-stable、bash | 本项目 MIT |
| `evidence/baseline/step6_verify.log` | 由 `env/verify.sh` 实跑生成的总复验日志 | Docker、bash | 本项目 MIT |

## 游戏本体用到的第三方

随本包带着的第三方只有一份许可证原文：`licenses/Godot.txt`，是 Godot 4.8-stable 的 MIT 全文。
引擎本体不随包带，要自己装；画面全部由代码绘制，音效全部由脚本合成，没有别的第三方素材。

## 测试与截图环境用到的第三方

建镜像时联网下载的，都写进 `env/Dockerfile`：

- Debian 基础镜像（Debian 12 bookworm-slim），镜像的底子。
- Godot 4.8-stable 官方 Linux 版压缩包，解出可执行文件放进 PATH。
- curl、unzip、ca-certificates：下载引擎压缩包和解压用的工具。

跑的时候要用的，同样在建镜像时装进镜像：

- Xvfb，虚拟显示；没有显示器时靠它跑界面和截图。
- xauth，`xvfb-run` 开虚拟屏幕时要用的授权。
- Mesa 软件渲染库（llvmpipe、mesa-utils），没有显卡时靠它软件渲染。
- 系统字体（fonts-noto-cjk、fonts-dejavu-core），画中文和英文。
- 引擎依赖的库：libgl1、libglx-mesa0、libegl1、libgles2、libfontconfig1、libfreetype6，
  libx11-6、libxcursor1、libxinerama1、libxi6、libxrandr2、libxext6、libasound2、libpulse0。
