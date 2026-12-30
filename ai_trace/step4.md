# 第四步 AI 使用记录（起始工程和两个坏版本）

## 范围

从做好的 `reference/` 里拆出三份独立工程：`starter`、`broken_a`、`broken_b`。没有下载代码和素材，没有随机数。`reference/`、`tests/`、`env/`、`REQUIREMENTS.md`、`tests/README.md`、`TRACE.md` 一个字没改。

## 做了哪些事

1. 用 `cp` 把 `reference/` 的 `project.godot`、`main.tscn`、`ui/*.gd`、`sim/*.gd` 拷进三份工程；引擎生成的 `.uid` 和 `.godot/` 不拷。
2. `starter/sim/order_queue.gd`：只留 `sim.gd` 调到的七个公开静态方法（`frozen`、`set_paused`、`queued`、`enqueue`、`withdraw_last`、`clear`、`take_next`），私有辅助删掉，空壳下不冻结、不改 `paused`、不入队、取令返回 `null`。
3. `starter/sim/sound.gd`：留 `step_radius`、`crossed_cells`、`wall_count`、`reach`、`heard` 五个公开方法，删掉排序用的 `_closer_first`；空壳下半径 0、穿格空、墙数 0、听见为假。
4. `starter/sim/inspect_chase.gd`：只留 `enter_chase`、`listen`、`move_inspect`、`move_chase` 四个入口，内部拆分的小函数全删，空壳下什么都不做。
5. 三个文件的注释写职责、对应的需求章节、参数形状、返回结构、要改的状态字段，以及 `sim.gd` 上能直接调的工具名，不写算法步骤和公式。
6. `broken_a`：只改 `sim/sim.gd` 的 `step()` 暂停分支，暂停且未结算时返回 `false`、`tick` 和位置子弹都不动，每名敌人的查看计时、瞄准计时、开火冷却、丢目标返回计时各走一步。
7. `broken_b`：只改 `sim/sound.gd` 的 `reach()`，穿墙不打折。

## 哪儿错了、怎么改的

- 起先想给 `sound.gd` 只留 `sim.gd` 直接调到的那几个，`grep` 一看 `sim.gd` 里 `Sound` 只有一行 `preload`，真正的调用在 `inspect_chase.gd` 的听声里。这几个方法属于这个文件的公开面（需求 3.2 写明了它的职责），照原样五个都留，空壳各自返回安全值。
- `broken_a` 第一版只把 `OrderQueue.frozen(_state)` 那一条拆开，没把已结算的情况摘出去，已结算时也会把敌人计时推一步。改成先判 `result != "playing"` 直接返回 `false`，剩下的才是暂停分支。
- 存 starter 那份日志时发现引擎的脚本报错栈会把考题脚本的绝对路径原样打出来，等于在交付文件里留了本机路径。把那三份日志里的绝对路径前缀抹成了相对路径，并在文件头写了一句说明，其余输出一字未改。
- 每跑一次 Godot 都会在工程里生出 `.godot/` 和 `*.gd.uid`，做完检查、跑完考题之后得再清一遍，不然交付目录里会带着缓存。这两个都在 `.gitignore` 里，git 不会收，但目录里清干净才符合要求。

## 复查后改的一处：起始工程让考题报引擎错

- 现象：四个版本的失败条目都对，可是 `starter` 那趟考题里冒出六条 `SCRIPT ERROR`（`T01` 三次取 `bullets[0]`，`T02` 三次取 `queue[i]` 和 `order_log[1]`）。
- 原因：起始工程原本是彻底的空壳，暂停设不上，`T01` 那 300 步就真的往前走了，飞行子弹当步命中后从数组里没了；队列也不进不出，`T02` 里的队列和指令日志一直是空的。考题那几处是照着“有内容”直接按下标取的，空数组一取就报引擎错。考题不能动。
- 怎么改的：只改 `starter/sim/order_queue.gd`。暂停请求仍然记下来、`frozen()` 认它，队列的进队、撤回、清空、取令（含移动首项 `null` 换成当下坐标）照做，那几个数组就不会空；但整局状态里对外的 `paused` 一直不动，队员的 `queue_length` 也一直不记，快照读出来还是“进行中”和 `0/5`，`T01`、`T02` 照旧挂在这两处，只是不再抛引擎错。
- 副作用：起始工程里点一次暂停，时间其实会停住，可牌子上仍写“进行中”，这时下的指令会留在队里不执行，再点一次暂停才走。这是“暂停只在里面记、不对外”的直接后果，一并记在这里。
- 确认：`bash env/test.sh starter` 一条 `SCRIPT ERROR` 都没有，失败项仍是 `T01`、`T02`、`T03`、`T04`，退出码 1；三份 `evidence/baseline/step4_*.log` 已按新输出重写；`env/ui_check.gd` 在 `starter` 上 49 条过 45 条，4 条不过的都是暂停、排队、撤回，没有脚本报错。

## 怎么确认的

- 三份工程各起两次 headless 主场景（`timeout 30 godot --headless --path <版本> --quit-after 20`，再用 300 帧），都没有解析报错和运行时报错；`starter` 上跑 `env/ui_check.gd` 没有脚本报错，只报出暂停点不上、队列排不进这些预期里的失败（顶上牌子“进行中”、队列 `0/5`），即时单条指令照旧能下。
- `bash env/test.sh reference`：八道全过、退出码 0。
- `bash env/test.sh starter`：只挂 T01、T02、T03、T04，T05 到 T08 通过，退出码 1。
- `bash env/test.sh broken_a`：只挂 T01，退出码 1。
- `bash env/test.sh broken_b`：只挂 T04，退出码 1。
- 三份原始输出连同实际命令、环境（Debian 12，Linux 6.8，headless）、引擎版本（4.8.stable.official.6b1d9928d）和退出码，存进 `evidence/baseline/step4_starter_test.log`、`step4_broken_a_test.log`、`step4_broken_b_test.log`；命令写的是 `bash env/test.sh <版本>`，没有本机路径。第三步那份 `step3_reference_test.log` 没有被覆盖。
- 逐字比过：三份的 `ui/`、`main.tscn`、`project.godot`、`sim/constants.gd` 与 `reference/` 相同；`starter/sim/sim.gd` 与 `reference/` 相同；三份 `sim/` 里都没有出现 `reference` 字样。

## 再改一处：答案不该留在起始工程里

- 原先那版 `starter/sim/order_queue.gd` 把进队、撤回、清空、取令和暂停记账照常写着，只把对外的 `paused` 和 `queue_length` 按住不说。这么做只是为了绕开考题在空数组上按下标取值报错，实际等于把这一层的答案留在了起始工程里，得改回来。
- 根子在考题。`T01` 有三处直接取 `bullets[0]`（飞行子弹的位置和速度各一处，暂停时子弹不动一处），`T02` 有八处直接取 `queue[i]` 和 `order_log[i]`（被拒后沿用五条、撤回后剩四条两次循环，外加错起点、移动头一步、移动做完、排队手电几段日志），`T05` 有两处取飞行子弹，`T07` 有一处取 `order_log[0]`。这些题在空壳上会抛引擎的取值错误，把整道题的脚本打断。
- 改法：这四处取数组前先看长度，不够就把这一条记成不过，实测写数组里几条（例如“子弹 0 条”“队列 0 条”“日志 1 条”），要求写至少几条（“子弹至少 1 条”“队列至少 2 条”），然后接着往下跑。检查条数没增减，`reference` 跑出来每道题的总条数、实测和要求与改之前一字不差。`T05` 的 `index == 48` 只是给下一段存个基准，那里没有检查行可以顶替，就只加了一层“有才取”的判断，不添新条；对应的两条检查挪到 `index == 49` 那一处改成不够长就记不过。
- `starter/sim/order_queue.gd` 退回真空壳：七个公开静态方法只留一句安全的默认返回（`clear` 是 `pass`），不碰传进来的整局状态字典和队员字典，也不另找地方记标记。`sound.gd`、`inspect_chase.gd` 本来就空，这回把注释里“眼下是空壳”这类点出还差哪一步的话删掉，接口、参数、返回结构、要改的字段和能用的工具名照旧留着。
- 副作用没了：上一版“点暂停其实会停住、牌子还写进行中”的别扭行为跟着消失，现在起始工程点暂停什么都不发生，时间照走、牌子一直是“进行中”，排队和撤回也没反应；单条指令、看见人满 48 步开火照旧。

### 怎么确认的

- `bash env/test.sh reference`：八道全过、退出码 0，每道题总条数仍是 139、230、131、54、137、129、140、197。
- `bash env/test.sh starter`：只挂 `T01` 到 `T04`（`T05` 到 `T08` 过），退出码 1，输出里没有一处脚本错。
- `bash env/test.sh broken_a`：只挂 `T01`，退出码 1；`bash env/test.sh broken_b`：只挂 `T04`，退出码 1；都没有脚本错。
- 三份 `evidence/baseline/step4_*.log` 按新跑的输出重写；`broken_a`、`broken_b` 两份和上次逐字相同，`starter` 那份换了新结果（失败条数从 2/32/37/8 变成 24/89/37/8，多出来的是原先被取值错误打断、没跑到的那些条目）。
- `starter` 上跑 `env/ui_check.gd`：49 条过 44 条，5 条不过全是暂停、排队和撤回（上一版是 45 条过，多出来的那一条正是暂停能停住的假象）；`timeout 30 godot --headless --path starter --quit-after 20` 起主场景没有报错。

## 补注释：起始工程三个空壳文件

- 对着做好的实现把 `starter/sim/inspect_chase.gd`、`sound.gd`、`order_queue.gd` 的注释逐条核过，补清听声起点为 null 不计数、转返回清的字段、同近次序与同处重听重计时、堵人先绕后等、两个寻路工具的差别、一步剩余移动量接下一段、锚点六格圈的容差和截断、穿格按格归并与同格为空、先备阻断格表、入队深抄、成功原因为空串和取出起点为小数；代码一行没动。`REQUIREMENTS.md` 3.2 的表里 `set_paused` 返回补成：成功时`ok, paused`；已结束另有`reason`。
- 核对时有两处跟要求里的说法对不上，按做好的实现为准写：`set_paused` 成功时只回 `ok` 和 `paused`，没有 `reason`；`heard` 用半径加容差比距离，不认识的走法半径是 0，但听者正好在声源上时仍会算听见，不是一律听不见。
- 四个版本各跑一遍：`reference` 八道全过，`starter` 只挂 T01 到 T04，`broken_a` 只挂 T01，`broken_b` 只挂 T04；三份 `evidence/baseline/step4_*.log` 和这次输出逐字相同，没有换。
