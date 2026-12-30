# 《仓库夜班》

一个可暂停的即时战术小游戏，做成给答题者的 Godot 4.8-stable 题：带三名队员（队长、医护、工兵）潜入一座停电的仓库，
救出被困的人并带到撤离点。规则、地图和接口写在 `REQUIREMENTS.md`，逐个需求的追踪表在 `TRACE.md`，
每个文件的来历、模型和许可证在 `SOURCES.md`，没工夫全看，就先看这三个文件。

## 目录概览

- `REQUIREMENTS.md`：需求对话、最终规则、地图、规则层接口、构局接口和文字试玩入口。
- `TRACE.md`：R01 到 R24 每条需求对上的自动测试（T01 到 T08）和试玩观察（C01 到 C12）。
- `reference/`：参考实现，能直接玩，也是八道自动测试全过的版本。
- `starter/`：给答题者的起始工程，规则层的排队、声音和查看追击是空壳。
- `broken_a/`：只挂 T01 的故意缺陷版本（暂停时敌人计时仍然前进）。
- `broken_b/`：只挂 T04 的故意缺陷版本（声音穿墙不衰减）。
- `tests/`：八道自动测试和跑题脚本，构造与判定见 `tests/README.md`。
- `playtest/`：文字试玩方案、打分表，一行一行的指令、状态和反馈（`run.jsonl` 里每行是一对请求和回话，不是对话式的往来），
  和玩的三局记录、三张截图（`a.png`、`win.png`、`lose.png`）。
- `env/`：镜像、跑题、文字入口、截图、试玩重放和复验脚本。
- `evidence/baseline/`：定下来的一整套留档；`evidence/rerun/` 放每次重跑的结果，与基线对照用。
- `ai_trace/`、`CHANGELOG.md`：每一步的做法、走错的地方和改动记录。
- `LICENSE.md`、`licenses/Godot.txt`：本项目代码与文档的 MIT 许可证、允许用于模型训练与评测并允许改写加工的授权，以及 Godot Engine 的 MIT 许可证全文。

## 一条命令复验

只支持 x86_64 的 Linux（引擎和镜像里的软件包都是 x86_64 的）。准备一台 2 核 4G、没有显卡的机器，装好 Docker，在交付包根目录运行：

```bash
bash env/verify.sh
```

脚本一次跑完六步：在宿主机建镜像；在断外网容器里做交付包自检；参考实现跑 T01 到 T08；起始工程和两个坏版本跑题并核对失败编号；
文字试玩重放并核对 C01 到 C12；每一步的命令、退出码和版本写进 `evidence/rerun/step6_verify.log`。
头一回建镜像要联网：第 1 步下载 Godot 4.8-stable 引擎和系统包。断网说的是第 2 到 5 步，那几步都在
`--network none` 的容器里跑，镜像建好以后不联网也能跑完。
第 5 步会在证据目录里产出 `run.jsonl`、`a.png`、`win.png`、`lose.png` 四件产物（地图与已排路线、胜利结算、正门失败结算）。
重跑结果默认进 `evidence/rerun/`，可以和 `evidence/baseline/` 对照；带 `--baseline` 就按固定文件名覆盖基线里的第六步日志和那四件产物。
还没跑过第一遍、`evidence/baseline/` 不齐的时候可以加 `--first`，它会跳过基线文件相关的检查。
想自己把试玩那份照记录从头判一遍。没装 Godot 的机器，先在交付包根目录跑：
```bash
bash env/verify.sh
```
再跑：
```bash
docker run --rm --init --network none night-shift bash env/verify_playtest.sh --judge playtest
```
装了 Godot 4.8-stable、Xvfb 和 Mesa 的机器，直接在交付包根目录跑：
```bash
bash env/verify_playtest.sh --judge playtest
```

## 人怎么上手玩

- 用 Godot 4.8-stable 打开 `reference/` 工程，按 F5 直接玩。键盘 1、2、3 选队员，W / S / C 切换走、跑、蹲
  （W 走、S 跑、C 蹲），点地图上的格子下移动令，E 开门、R 扶人、Q 开锁、B 拉总闸、F 开关手电，M 开关声音；
  回车收起开场说明，空格暂停，Z 撤最后一条，T 弹出重开确认（Esc 关掉），结算板上按回车重开。
  暂停时排的指令每人最多五条，能撤队尾；开场和结算都有板子，顶上牌子写的是状态（已暂停 / 进行中）和剩余时间，没有步数。
- 想用文字试玩，在交付包根目录运行 `bash env/play.sh`（默认打开 `reference/`，也可以跟 `starter`、`broken_a`、`broken_b`），
  标准输入一行一条 JSON 指令，标准输出一行一条 JSON 回话，规则见 `REQUIREMENTS.md` 3.4；
  没有显示器时会自动套 `xvfb-run` 并走 Mesa 软件渲染。没装 Godot 的机器要先在交付包根目录跑 `bash env/verify.sh` 生成 `night-shift` 镜像，再用 `docker run --rm --init -i --network none night-shift bash env/play.sh`（想换工程就在这条命令末尾跟名字，比如 `starter`）；装了 Godot 4.8-stable、Xvfb 和 Mesa 的机器可以直接跑上面的 `bash env/play.sh`。照着 `playtest/PLAN.md` 一行一行打，就是方案里的两局；
  试玩的人实际玩了三局，收发都留在 `playtest/run.jsonl` 里。
- 想跑自动演示，先在交付包根目录跑 `bash env/verify.sh` 生成 `night-shift` 镜像，再运行 `docker run --rm --init --network none night-shift xvfb-run -a bash env/demo.sh`；
  程序会自己点界面上的按钮和地图，从开局打两局，头一局赢，第二局全队倒下，约 12 秒。这条的 `--init` 不能省，省了会一直等着不退出。
