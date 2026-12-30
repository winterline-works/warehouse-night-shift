# 《仓库夜班》需求追踪

## 一、需求

证据路径都相对 `evidence/baseline/`。每行的 T 指自动测试，C 指试玩观察项。数值边界看 T，操作过程看 C。首次交付前要产出这些证据。

| 编号 | 需求与变动 | 测试 | 试玩 | 可判定条件 | 证据 |
| --- | --- | --- | --- | --- | --- |
| R01 | 仓库救人 | T01、T06 | C09、C11 | 开局三名队员和 P 都活着，应急灯亮，P 一开始被锁着，工兵救出 P，P 进 X 且有人站着才算赢 | step3_reference_test.log、run.jsonl |
| R02 | 手电一直开，后由 R22 改 | T02、T05 | C07 | 允许关灯。a 距队长 8 格时开灯可见、关灯不可见。关灯后 4 格仍可见 | step3_reference_test.log、run.jsonl |
| R03 | 医护限两次 | T07 | C10 | 每次 180 步，队友血量恢复 100，次数 2→1→0，第三次拒绝且仍是 0 | step3_reference_test.log、run.jsonl |
| R04 | 工兵开锁和拉闸 | T06、T07 | C06、C09 | 距离不超过 1.5，L 第 180 步打开，总闸第 120 步断开，队长和医护越权都拒绝 | step3_reference_test.log、run.jsonl |
| R05 | 暂停的时候我要能一个一个安排，排错了能撤 | T01、T02 | C01、C02 | 300 次步请求全部冻结，三人的队列互不影响，只撤指定队员的队尾 | step3_reference_test.log、run.jsonl |
| R06 | 闻声开枪，后由 R20 改 | T03 | C03、C05 | 只有声音时改成“查看”，目标为空，`shots_fired` 始终为 0 | step3_reference_test.log、run.jsonl |
| R07 | 安静时守岗或巡逻 | T06 | C04 | 第五局六个岗哨原地不动，c 和 h 沿路线走，没有目标、没有开火 | step3_reference_test.log、run.jsonl |
| R08 | 活着撤离 | T06、T07 | C11 | P 活着、X 上没敌人、队伍还有人站着且没超时才赢。同一步超时进 X 算输 | step3_reference_test.log、run.jsonl |
| R09 | 三种失败 | T06 | C12 | 三场分别是 `squad_down`、`trapped_down`、`timeout`，前两场没超时。第 36000 步仍 `playing`，36001 步才输 | step3_reference_test.log、run.jsonl |
| R10 | 八人，90 度，7 格 | T01、T05 | C08 | 开局八人。g 对正好 45 度的目标看得见、角度外看不见，亮灯 7 格可见，墙后不可见 | step3_reference_test.log、run.jsonl |
| R11 | 三种步声 | T03 | C03、C04 | 跑、走、蹲每步分别 0.1、0.05、0.025 格。到 6、3、1 格有反应，各多 0.01 格没反应 | step3_reference_test.log、run.jsonl |
| R12 | 隔墙衰减 | T04 | C03 | 4 格跑声隔一道墙只传 3 格，不查看。拆墙后传 6 格，当步查看 | step3_reference_test.log、run.jsonl |
| R13 | 敌人得长耳朵，跑过去跟蹲过去不能一样 | T03 | C03、C04 | 队长从五格外向东跑，10 步内 a 查看；蹲行前 10 步和全程 400 步都保持巡逻 | step3_reference_test.log、run.jsonl |
| R14 | 断闸全员看不清，后由 R21 改 | T05 | C06、C07 | 队员视野不随断闸缩小，手电开关分别是 8、4，医护工兵各 4，队员视野不看朝向 | step3_reference_test.log、run.jsonl |
| R15 | 发现、追击和开火 | T05 | C08、C12 | 试玩里从看见当步起追击且 `aim_ticks=1`，连续 48 步切入“开火”，间隔 30。开火中换人时站定重数 48 | step3_reference_test.log、run.jsonl |
| R16 | 跟丢立刻巡逻，后由 R23 改 | T08 | C08 | 丢失时转“返回”，提前到岗也不切“巡逻”，599 步仍在等，600 步才切 | step3_reference_test.log、run.jsonl |
| R17 | 站岗和来回走 | T01、T06 | C01 | a、b、d、e、f、g 六个单点，c、h 单程 900、750 步，往返 1800、1500 步 | step3_reference_test.log、run.jsonl |
| R18 | 队列容量和先后 | T02 | C02 | 收五拒六，撤后只剩四。第 20、40、60、80 步队长 x=6、7、8、9，队列清空 | step3_reference_test.log、run.jsonl |
| R19 | 门、连墙和总闸 | T04、T07 | C06、C09 | L 未开双方都过不去，开后常开。关着的门按墙算，连续两格墙后的 2.9 格跑声能听到。总闸拒绝再拉 | step3_reference_test.log、run.jsonl |
| R20 | 之前说听见就开枪，改成先过来看看，不然没法绕。替代 R06 | T03 | C05 | 新声源清零，到达后再计满 360 步，先返回再巡逻，没看见人不开火 | step3_reference_test.log、run.jsonl |
| R21 | 断闸只减敌人视距，替代 R14 | T05、T07 | C06、C07 | 关灯者 3.5 格能发现、3.51 格不能。队长开手电恢复至 7 格，另两人不跟着暴露 | step3_reference_test.log、run.jsonl |
| R22 | 手电开关，替代 R02 | T02、T05 | C01、C07 | 排队占一项，轮到时零耗时，第 21 步关灯同时走到 x=6.05。即时切换时 `tick` 不动 | step3_reference_test.log、run.jsonl |
| R23 | 限距、搜寻和回岗，替代 R16 | T08 | C08 | 追击不越锚点六格，丢失搜寻 60 步至多 1.5 格，回程每步最多 0.1，600 步时在原位巡逻 | step3_reference_test.log、run.jsonl |
| R24 | 带路者倒下后接手 | T06、T07 | C09 | 带路者倒下当步 P 停下，接手距离含 1.5 格，多人按队长、医护、工兵选，无人可接就继续停 | step3_reference_test.log、run.jsonl |

## 二、自动测试

各测试的构造和步数见 `tests/README.md`。第四节列出各版本的全部日志。八题用同一套测法独立跑：参考版全过，起始版只挂 T01 至 T04，暂停计时缺陷只挂 T01，穿墙不衰减缺陷只挂 T04。

| 编号 | 必须观察到的结果 | 证据 |
| --- | --- | --- |
| T01 | 暂停 300 次请求全部冻结，恢复后第 1 步中一弹，血量 100→60，第 2 步仍是 60 | step3_reference_test.log |
| T02 | 暂停下令期间推进 0 步，排 5 拒 6 撤 1，80 步按顺序走完四段 | step3_reference_test.log |
| T03 | 五格跑与蹲各看 10 步，跑时查看、蹲时巡逻。单独完整查看第 201 步到，561 步返回，611 步归位 | step3_reference_test.log |
| T04 | 发声点 `[20,1]`、b 在 `[20,5]` 正好 4 格，有墙时巡逻，拆墙后查看 | step3_reference_test.log |
| T05 | 距离 7、3.5、手电 7，判 `target` 和瞄准，不要求追击位移。发射时刻 48、78，换人重新计数 | step3_reference_test.log |
| T06 | 同一编号五局。胜局在第 2566、151 步。三场败局依次是全队倒地、被困者倒地、超时。五局只发即时单条 | step3_reference_test.log |
| T07 | 医护 180 步扶一次，第三次 `no_revive_left`，另验门、总闸、跟随、接手和同一步输赢 | step3_reference_test.log |
| T08 | 直接摆成刚丢失，第 60 步搜完，95 步到岗，599 步还在等，600 步原位切巡逻。异常构造整体拒绝 | step3_reference_test.log |

## 三、十二个试玩问题

每项只答是或否。状态字段都从每行响应的 `snapshot` 里读，命令收没收看外层 `ok` 和 `reason`。a 对应 `enemies[0]`，其余按顺序。第一局在阶段 1 至 6 内完成 C01 到 C11，第二局在阶段 7 至 8 内完成 C12。各阶段可以多次读数，不靠改布局完成试玩。自动测试日志不能代替本局观察。

| 编号 | 问题 | 回答是的条件 | 证据 |
| --- | --- | --- | --- |
| C01 | 暂停后能在图上看见路线吗？ | `paused=true`，lead、medic、engineer 三人的 `queue_length` 都大于 0 且都含已排的移动路线。`a.png` 里地图、三名队员、八名敌人（实影和灰影对应 `seen_by_squad`）以及三人各自颜色的三条已排路线都能看见 | run.jsonl、step5_playtest_replay.log、a.png |
| C02 | 撤回只删最后一项吗？ | 同一人 `queue_length` 依次 1 至 5，第六次 `ok=false`、`reason=queue_full`，撤后前四项保持原序 | run.jsonl、step5_playtest_replay.log |
| C03 | 跑步引起查看吗？ | a 从巡逻转查看，`sound_point` 非空，`target` 为空，`shots_fired` 不增加 | run.jsonl、step5_playtest_replay.log |
| C04 | 蹲行能安静通过吗？ | 同一走廊先蹲行，a 全程巡逻，`inspect_ticks=0`。再跑一次做 C03 | run.jsonl、step5_playtest_replay.log |
| C05 | 只听声音时按时返回吗？ | 在空出的声源处分步留下快照，能看到 `inspect_ticks` 为 0 和 359（仍是查看），再推进一步转返回，之后回原岗转巡逻，全段零开火 | run.jsonl、step5_playtest_replay.log |
| C06 | 总闸能被工兵一次拉断吗？ | engineer 做完 120 步动作时 `breaker_pulled` 从 false 变 true，断闸后保持 true | run.jsonl、step5_playtest_replay.log |
| C07 | 手电能随队列切换吗？ | `squad.lead.flashlight` 排入时不变，轮到时翻转，同一步开始下一条移动，另两人没有照明 | run.jsonl、step5_playtest_replay.log |
| C08 | 完整追击和丢失过程可重放吗？ | 某敌人从巡逻或查看转追击，`target` 非空，`aim_ticks=1`，随后向目标移动且到 `anchor` 不超 6 格。失去目标当步转返回且 `lost_elapsed=0`，分步留下快照能看到 599 时仍是返回，没有新干扰时第 600 步 `pos=anchor` 且转巡逻 | run.jsonl、step5_playtest_replay.log |
| C09 | 开锁后救人并跟随吗？ | L 从 locked 变 open，P 从 `freed=false` 变 following，`rescuer` 是救人者，沿路跟随后到 X | run.jsonl、step5_playtest_replay.log |
| C10 | 医护确实扶起队友吗？ | 同一局医护连续扶人 180 步后 `revive_left` 减 1，目标从 `down=true` 变 false 且 `hp=100` | run.jsonl、step5_playtest_replay.log |
| C11 | 第一局救人胜利吗？ | `game_index=1`，P 在 `[11,14]` 且活着，队伍有人站着，`result=win`，`win.png` 显示胜利和剩余时间 | run.jsonl、step5_playtest_replay.log、win.png |
| C12 | 重开能打出正门败局吗？ | restart 后 `game_index=2` 且 `tick=0`。正门哨开火，三人倒地，P 活着，`result=lose`、`snapshot.reason=squad_down`，`lose.png` 显示失败 | run.jsonl、step5_playtest_replay.log、lose.png |

## 四、证据文件与产出步骤

| 文件或目录 | 由哪一步产生 | 主要用途 |
| --- | --- | --- |
| `evidence/baseline/step2_smoke.log` | 第二步 | 启动自检 |
| `evidence/baseline/step3_reference_test.log` | 第三步 | 参考实现跑 T01 到 T08 |
| `evidence/baseline/step4_starter_test.log` | 第四步 | 初始仓库跑 T01 到 T08 |
| `evidence/baseline/step4_broken_a_test.log` | 第四步 | 故意缺陷 A 跑 T01 到 T08 |
| `evidence/baseline/step4_broken_b_test.log` | 第四步 | 故意缺陷 B 跑 T01 到 T08 |
| `evidence/baseline/step5_playtest_replay.log` | 第五步 | 文字入口逐条重放 |
| `evidence/baseline/run.jsonl` | 第五步 | 文字试玩重放每条命令和返回一行，供 C01 到 C12 对照（与根目录 5b 试玩留存的 `playtest/run.jsonl` 相互独立，互不覆盖） |
| `evidence/baseline/a.png` | 第五步 | C01，地图和已排路线 |
| `evidence/baseline/win.png` | 第五步 | C11，胜利结算 |
| `evidence/baseline/lose.png` | 第五步 | C12，正门失败结算 |
| `evidence/baseline/step6_docker_build.log` | 第六步 | 镜像构建 |
| `evidence/baseline/step6_layout.log` | 第六步 | 目录、禁词与文件清单检查 |
| `evidence/baseline/step6_reference_test.log` | 第六步 | 镜像内参考实现跑测试 |
| `evidence/baseline/step6_starter_test.log` | 第六步 | 镜像内初始仓库跑测试 |
| `evidence/baseline/step6_broken_a_test.log` | 第六步 | 镜像内缺陷 A 跑测试 |
| `evidence/baseline/step6_broken_b_test.log` | 第六步 | 镜像内缺陷 B 跑测试 |
| `evidence/baseline/step6_playtest_replay.log` | 第六步 | 镜像内文字入口重放 |
| `evidence/baseline/step6_verify.log` | 第六步 | 复验脚本输出 |
| `evidence/rerun/` | 第六步及之后 | 与 `evidence/baseline/` 同名的重跑结果。不写进 `SOURCES.md`，目录检查排除本目录和 `.git` |
