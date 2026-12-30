# 第六步 AI 使用记录（来源、核查、一条命令复验）

## 范围

这一小份只做交付收尾：`env/check_layout.sh`、`env/verify.sh`、`.dockerignore`、`README.md`、
`LICENSE.md`、`licenses/Godot.txt`、`SOURCES.md` 初版，`env/shot.gd` 改了一处停时钟的时机，
以及这份记录和 `CHANGELOG.md` 的第六步。规则层、画面层、四个版本、`tests/`、`playtest/`、
`REQUIREMENTS.md`、`TRACE.md`、`evidence/baseline/` 里原有的六个日志和第五步四件产物一个字没动；
没有下载代码和素材，没有用 python 或 jq。

## 做了哪些事

1. `env/check_layout.sh`：排除 `.git/`、`evidence/rerun/` 和引擎自己生成的 `.godot/`、`*.uid`、`*.import`，逐项查：
   必备文件和目录齐全且非空、四个工程都有 `project.godot` 和 `main.tscn`、`tests/` 下八道题和脚本齐全；
   `TRACE.md` 的 R01 到 R24 每行都有 T 或 C 以及达标条件，T01 到 T08、C01 到 C12 连同 `playtest/rubric.json` 齐全；
   `SOURCES.md` 与目录双向核对，文内有训练评测与改写加工授权、有两栏第三方说明；
   `evidence/baseline/` 十八个固定文件非空、`TRACE.md` 提到的证据文件都在；
   逐文件扫禁词、人名、邮箱、本机绝对路径（放行 `/work` 和 `/tmp`）、密钥和网址里的钥匙，跳过二进制图。
   带 `--first` 时只跳过基线的十八文件检查、来源表里 `evidence/baseline/` 的登记检查和 `TRACE.md` 证据存在检查。
   禁词和几个示例人名在脚本里拆成相邻字符串拼起来，脚本本身也在扫描范围里，不整份跳过。
2. `env/verify.sh`：只收 `--baseline` 和 `--first`，默认写 `evidence/rerun/`，别的参数报用法退出 2。
   没有 docker 时先往标准错误说清缺什么、退出 1，不建目录也不写任何文件。
   第 1 步在宿主机 `docker build -f env/Dockerfile -t night-shift .`；第 2 到 5 步都在 `--network none` 容器里跑，
   不传交互终端参数、不透传 `DISPLAY` 和 X11，只把当前证据输出目录挂到 `/evidence`，把宿主 UID/GID 传进去，
   容器里用 `trap ... EXIT` 在退出前（出错也执行）把挂载目录改回宿主属主。
   第 3 步核对参考实现退出 0 且汇总为空；第 4 步核对 `starter`、`broken_a`、`broken_b` 退出非零，
   汇总里的失败编号分别正好是 T01–T04、T01、T04；第 5 步调 `env/verify_playtest.sh /evidence`，核对退出 0、
   十二条全“是”、目录里有非空的 `run.jsonl`、`a.png`、`win.png`、`lose.png`，不逐字节比 PNG。
   跑题默认 `TEST_TIMEOUT=120`，外部环境变量可以盖。每一步的命令和退出码、宿主 Docker 版本和容器 Godot 版本
   都写进 `step6_verify.log`，前头失败也留下前面已经跑过的日志。带 `--baseline` 时从不清空 `evidence/baseline/`。
3. `.dockerignore`：把 `.git/`、`evidence/rerun/`、`**/.godot/`、`*.import`、`*.uid` 挡在镜像外头。
4. `LICENSE.md` 写本项目代码与文档的 MIT 许可证和允许用于模型训练与评测、允许改写加工的授权，注明游戏本体第三方只有
   Godot 4.8-stable；`licenses/Godot.txt` 是从引擎 `Engine.get_license_text()` 原样取出的 MIT 全文，没有凭记忆写。
5. `README.md` 一页说清这是什么、怎么一条命令复验、人怎么上手玩（Godot 打开 `reference/` 按 F5，以及 `env/play.sh` 文字试玩）。
6. `SOURCES.md` 初版：除 `evidence/baseline/` 以外的每个普通文件占一行，路径一格都用反引号括起来；
   游戏本体第三方和测试与截图环境第三方分成两栏；附授权声明。`evidence/baseline/` 等第一遍复验跑完再补。
7. `env/shot.gd` 只改一处：原先在 `viewport.add_child(game)` 之前调 `game.set_process(false)`，进树时被重新打开，
   截图那几帧里时间自己走了四十来步。改成进树后先 `await process_frame`，再关掉按真实时钟推步，然后 `pump(0.0)`。
   六张图照样截得出来。

## 哪儿错了、怎么改的

- 生成 `SOURCES.md` 的第一版在 `find ... | while read` 的管道里往文件追加，循环落在子壳里，结果表一行没写进去，
  只剩表头。改成用进程替换喂循环、行直接追加到文件，重跑得到 207 行文件登记（不含 `evidence/baseline/`）。
- `env/check_layout.sh` 带 `--first` 时会跳过证据文件检查，但结尾还是照常打了一句“证据文件齐全且非空”。
  改成只有真查过才打通过，跳过时只说跳过了。
- 一开始写 `env/verify.sh` 的容器里改属主那段，想用单引号把 `$HOST_UID` 留到容器里展开，转义太绕；
  改成在双引号里把 `$` 转义，脚本字符串在容器里还是 `trap 'chown -R "$HOST_UID:$HOST_GID" /evidence' EXIT`。
- `env/shot.gd` 这一处是第五步就记下来的、别人写错的地方，这一回按 `ai_trace/step5.md` 的办法改了。

## 怎么确认的

- 本机没有 docker，所以镜像构建和容器里那五步没有在这里真跑过，不假装跑过；等外面的人跑第一遍
  `bash env/verify.sh --baseline --first` 把结果带回来。
- 没有 docker 时跑 `bash env/verify.sh`：标准错误说清缺 docker，退出 1，`evidence/rerun/` 没有建出来，目录里没多文件；
  给个不认识的参数退出 2。
- `bash env/check_layout.sh --first` 退出 0、五节全通过（此时 `evidence/baseline/` 还没有第六步那批文件）。
- 故意弄坏三处各跑一遍：删 `tests/t08.gd`、把 `TRACE.md` 的 R13 那行改成别的编号、从 `SOURCES.md` 删掉 `env/verify.sh` 那行；
  三回都点名报出对应的文件或编号并返回非零，事后照原样还原，`git diff` 干净。
- `env/shot.gd` 改完在虚拟显示和 Mesa 软件渲染下跑 `bash env/shot.sh /tmp/shottest`，六张 1280×720 的图都出来了；
  另起一小段在关时钟前后各读一次 `tick`，都是 0，十帧后还是 0。
- `bash env/test.sh reference` 八道全过，最后一行是 `总失败：[]`。
- `licenses/Godot.txt` 是 `Engine.get_license_text()` 的原文，20 行 1149 字节。

## 一条命令复验改成不挂目录、认镜像编号、没跑完不算过

这一小份只改了 `env/verify.sh`、`env/verify_playtest.sh`、`env/play.sh`、`env/test.sh`，加上这份记录和 `CHANGELOG.md`。
规则层、画面层、四个版本、`tests/`、`playtest/`、`REQUIREMENTS.md`、`TRACE.md`、`SOURCES.md`、
`evidence/baseline/` 里原有的文件、`env/` 里别的脚本和 `Dockerfile` 一个字没动；没有下载代码和素材，没有用 python 或 jq。

### 原来是哪儿不对

- `env/verify.sh` 原来把当前证据输出目录挂进容器，还传宿主 UID/GID、在容器里 `trap ... chown -R` 改回属主。
  既多一层挂载，又把属主一起搅了；容器里跑出来的东西直接写进 `evidence/rerun/` 或 `evidence/baseline/`，
  半道失败时目标目录已经被改动，原来留着的文件保不住。
- 后头几步只认 `night-shift` 这个名字，不认这一回构建出来的镜像编号；也没有同一份工程同时只许跑一趟的拦法。
- 没装 docker 只查了 `command -v docker`，连不上、没权限、服务没起、构建时下不动都没分开说，也不把最要紧的几行报错打出来。
- 没接 TERM、INT：半道被掐断时自己起的容器留在那儿，也不知道停在哪一步。
- 建目录、进目录、建临时目录、写日志哪一下没成都没当场停；要写进去的目录和要覆盖的文件是不是链接也没看。
- 查引擎版本只记了一行，取不到或版本不是 4.8-stable 不停；第 2 步只看退出码，不看检查脚本最后那句 `全部通过`。
- 第 3、4 步只看最后一行 `总失败`，不看八道题每道那一行收尾；三个对照版只要退出非零就算对，
  `broken_a` 要是超时挂在 T01 也当答对。
- `env/test.sh` 的时限默认 30 秒，慢机器上 T06 一道就五十来秒；而且超时、没跑到收尾、脚本报错跟断言没过都退出 1，分不开。
- 第 5 步只认每条编号有一行，不查是不是正好十二行、是不是多出 C13；判“是”用的是行尾匹配 `是`，
  写着 `C07 不是` 也算过。
- `env/verify_playtest.sh` 在文字入口退出非 0 时只打一句警告就照旧判分，判分给 0 就报过；回话比发的多了少了也不看；
  临时目录和重放图目录建不起时照样拿空路径往下写。
- `env/play.sh` 的临时目录建不起时也没停，`$tmp` 是空串还接着往下写。

### 怎么改的

- `env/verify.sh`：
  - 容器一律不挂目录、不传属主；第 2 到 5 步的 `docker run` 都带 `--network none`，标准输出和标准错误直接落进这一趟的日志。
    第 1 步仍打 `night-shift` 这个名字，随后用 `docker image inspect -f '{{.Id}}'` 取这一回的镜像编号，后头每一步都只认这个编号。
  - 每一趟先写进自己新建的临时目录；六步全过了才把八个日志和第五步四件产物一件一件 `mv` 进 `evidence/rerun/` 或 `evidence/baseline/`。
    没过、被打断都不动原来留着的文件，这一趟的日志留在临时目录里并把路径打在终端上。
  - 第 5 步在容器里把结果写到 `.verify-out`，跑完用 `docker cp 容器:/work/.verify-out/.` 搬到临时目录，再 `docker rm -f` 删掉自己起的那个容器。
  - 同一份工程用 `flock` 锁在 `evidence` 目录的文件描述符上（没有 flock 时退到按工程真实路径算出的临时锁目录），第二趟说一声就退。
  - 接 TERM、INT：收掉自己起的容器（只删这一个编号）、退出 143/130，原来留着的文件不动；第 1 步构建也放到台后等，掐断能立刻停。
  - 动手前先看 `evidence`、`evidence/rerun`、`evidence/baseline` 和十二个要覆盖的目标文件，是链接就点名停下；
    再核对目标目录确实是这份工程里的真目录。建目录、进目录、建临时目录、写日志没成都在当场停下。
  - 先 `docker info` 探一下，没装、没权限、服务没起、别的错分开说，都带上最要紧的几行报错；
    构建失败时把网络下不动（解析不了域名、拉不到包）和别的失败分开，并打印错误行。
  - 查引擎版本没起来、或者版本不是 4.8-stable 就停；第 2 步要退出 0 且日志最后一行是 `全部通过`。
  - 第 3、4 步逐题核对：八道题 `T01` 到 `T08` 各正好一行收尾，`总失败` 正好一行，两边失败编号一致；
    参考实现退出 0 且失败编号为空，三个对照版只认退出 1 且挂的题一条不差。
  - 第 5 步要十二行 C 结论（C01 到 C12 各一行，不多不少），每行最后是一个单独的 `是`（`不是` 不算），还要四件产物非空。
  - 总日志写全：系统和处理器、docker 版本、镜像编号、引擎版本、每一步的命令和退出码、停在哪一步为什么；
    带 `--first` 时结尾写明这是头一遍收日志、还没全查。日志里不写本机路径。
- `env/test.sh`：每道题时限默认 120 秒，`TEST_TIMEOUT` 照旧能改；把每题输出先落到这一趟的临时目录再看，
  超时、没跑到收尾、脚本报错、意外退出码另成一类，退出 3；断言没过照旧退出 1；全过退出 0。
- `env/verify_playtest.sh`：临时目录和重放图目录建不起就停；文字入口退出非 0 或回话条数跟发的不一致时，
  判分那十二条照样打出来给人看，最后一律退出非 0。
- `env/play.sh`：临时目录建不起、请求或回话文件写不了就当场停。

### 发现的错和改法

- 旧 `env/verify.sh` 的挂目录、直接写目标、认名字不认编号、不限并发、不管信号、不看版本和第 2 步收尾、
  第 4 步认非零、第 5 步认 `是` 结尾等毛病，都是照这一份的做法逐条读旧脚本对着看出来的；改完一条一条用假 docker 试。
- 新写的“六步全过再换文件”那段，头一版把四件产物的分支写成 `lose.jsonl`，自己读了一遍发现，改成统一的 `case` 分支后才跑。
- `check_test_log` 里“各题失败编号”一开始想用管道抓 `grep -c` 的结果，`pipefail` 下没有命中会带回非零；
  改成用 `awk` 直接挑行首，空结果也是 0。

### 怎么确认的

- **这台机器没有 docker**，所以 `env/verify.sh` 对着真 docker 的那一趟仍然没有真跑过，不假装跑过；
  下面关于 `env/verify.sh` 的结论都是拿假的 `docker`（放在 `/tmp`，搁在 PATH 最前头，跑完不留在工程里）试出来的，是假的。
- 假 docker 试了这些（一共 107 处逐项对上）：
  - 参数写错退出 2；`docker` 不在 PATH、`docker info` 报没权限、服务没起、别的错，四种都退出 1 并说清，缺 docker 时不建目录、不多文件。
  - 构建网络下不动、别的构建失败、拿不到镜像编号、查引擎版本起不来、版本是 4.7，各自退出 1 并带上最要紧的报错行。
  - 第 2 步退出非 0、日志没有最后那句 `全部通过`，都停；临时目录建不起也停。
  - 第 3 步退出非 0、少一行收尾、`总失败` 多一行、`总失败` 跟各题收尾对不上，都停。
  - 第 4 步挂的题不对、退出 3（超时/没跑完/脚本报错）、意外退出 0、日志少收尾行，都停并说清。
  - 第 5 步 `C07 不是`、多出 C13、少了 C05、文字入口退出非 0、`docker cp` 失败、产物少一件，都停并点名。
  - 全过的那一趟：十二件换进 `evidence/rerun/` 和 `evidence/baseline/`，旧文件被换掉、目录里别的文件不动；
    日志里系统和处理器、docker 版本、镜像编号、引擎版本、每一步命令和退出码都在，没有本机路径，`--first` 结尾那句也在；
    自己起的容器都删了；临时目录收干净。带 `--baseline` 但不带 `--first` 时不写头一遍那句。
  - 半道失败时原来留着的 `step6_verify.log`、`run.jsonl` 一个字没动，这一趟的日志留在临时目录里并有路径；
    `evidence`、`evidence/rerun`、要覆盖的目标文件是符号链接时都点名停下。
  - 同时起两趟，第二趟说一声就退；第一趟在容器里跑时发 TERM 退出 143、发 INT 退出 130，都把自己起的容器删了、原来留着的没动。
- 假入口试 `env/verify_playtest.sh`（把 `env/play.sh` 换成抄 canned 回话和图的假脚本）：正常那趟十二条全“是”、退出 0；
  文字入口退出 3 时十二条照样打出来但退出 1；多一条空行（102 条对 101 条）时判分本来给 0，现在按条数对不上退出 1；
  少一条、临时目录建不起都退出 1。
- 真的跑过的：
  - `bash env/test.sh reference`：八道全过、退出 0，最后一行 `总失败：[]`。
  - `bash env/test.sh starter`：只挂 T01 到 T04、退出 1；`broken_a` 只挂 T01、退出 1；`broken_b` 只挂 T04、退出 1；跟原来一样。
  - `TEST_TIMEOUT=1 bash env/test.sh reference`：超时的题报出来，退出 3（跟断言没过分开）。
  - `bash env/verify_playtest.sh` 往两个临时目录各重放一遍：都是十二条全“是”、退出 0，`run.jsonl` 和三张图逐字节相同，也跟 `evidence/baseline/` 里那四件逐字节相同。
  - `bash env/verify_playtest.sh --judge evidence/baseline`：退出 0、十二条全“是”，证据没被改动。
  - `TMPDIR` 指到不存在的目录时 `bash env/play.sh` 退出 1，说建不起临时目录。
  - `bash env/check_layout.sh --first` 退出 0、五节全过。

## 目录自检和看图这两处：原来是漏的、改了什么、验了什么

这一小份只动了 `env/check_layout.sh`、`.dockerignore`、`env/playtest_pixels.gd`，加上 `CHANGELOG.md` 和这一节。
规则层、画面层、四个版本、`tests/`、`playtest/`、`REQUIREMENTS.md`、`TRACE.md`、`SOURCES.md`、
`evidence/baseline/` 和 `env/` 里别的脚本一个字没动；没有下载代码和素材，没有用 python 或 jq。

### 原来是哪儿漏的

- `env/check_layout.sh` 的必备文件只在来源表里双向查：把 `env/play.sh`、`reference/ui/game.gd`、`ai_trace/step5b.md`
  连文件和登记一块删掉，两边照样对得上，一声不响就过了。它自己也没有一张必交清单。
- 只查 `-s`（文件在、不是零字节），`REQUIREMENTS.md`、`README.md` 清成零字节才报，`ai_trace/step5.md` 只剩一个空格照样过；
  `LICENSE.md` 只剩一个字母也过。
- 追踪表用 `grep -m1`，R01 写了两个 `| R01 |` 行也只认头一行；引到的编号不查存在与否，写 `T99` 也不报；
  C 行只看有没有达标条件，问题、证据空着不报。
- `playtest/rubric.json`、`playtest/inputs.jsonl`、`playtest/run.jsonl` 只看有没有那个编号的字样，不解析 JSON：
  文件截断、某行不是 JSON、某行少 `input` 或 `output` 都看不出来。
- 来源表只看路径能不能在目录里找到：后三栏空着不报，同一个文件写两行不报，`../` 开头或绝对路径不报；
  授权那句改成“不允许用于模型训练与评测”时，`grep` 找“允许用于模型训练与评测”照样命中，等于没查。
- 目录里混进符号链接没人看；`find -type f` 本来就不列链接，等于放过。
- `evidence/baseline/` 只看 `-s`：`a.png`、`run.jsonl` 换成一个字母也过；`TRACE.md` 里点到的日志名只在带反引号时才认，
  不带反引号或者写错名字都发现不了。带 `--first` 时又把十件已经有的留档一起放过。
- 禁词扫描里 `grep -qF ... 2>/dev/null` 把读不了的文件当“没命中”，等于把没权限读的文件当成干净；
  Windows 盘符加反斜杠那种本机路径不在认得的那几个里。
- 英文人名只用定长子串找，`Bobbing` 这种正文里的正常词也拦；查询参数 `[?&]key=` 不看值，`?key=left` 这种平常参数也拦。
- `.dockerignore` 里 `*.import`、`*.uid` 只在最上头那一层生效，子目录里的引擎缓存还会进镜像，跟检查脚本跳过的不是同一套。
- `env/playtest_pixels.gd` 的 `same_picture` 要求“单像素三个通道最大差超过 40 的点不到 1%”。换台机器字体不一样、
  笔画粗细不一样，字的笔画那一圈就全算“变了”，赢和输那两张能到 1% 上下，于是 C11、C12 判“否”。

### 怎么改的

- 必交清单在脚本里自己列：根上的文档、`licenses/`、`ai_trace/step1..6` 和 `step5b`、`tests/` 十一件、
  `playtest/` 五件、`env/` 十五件，再加四份工程各自的 `project.godot`、`main.tscn`、五个 `sim/*.gd` 和三十四个 `ui/*.gd`。
  每个都在、是普通文件、读得了、有非空白正文。`LICENSE.md` 另查 MIT、训练评测和改写加工那两句，且不许出现“不允许”。
- 追踪表整段交给一趟 `awk`：逐行认 `| Rxx |` 这样的行，统计每号几行（要正好一行），把全文按非字母数字切开逐个认
  `Rxx`/`Txx`/`Cxx` 是否真有，再逐格看该填的有没有填。
- 来源表也交给 `awk`：认每行第二格是不是反引号括起来的路径，查上级路径和绝对路径、重号、后三栏空；授权那句正反都查。
- 留档：十件固定文件一直查，八个第六步日志只在带 `--first` 时放过（`--first` 顺带放过来源表里指向 `evidence/baseline/`
  的登记）；图片认 PNG 文件头，日志要有正文；`TRACE.md` 全文里抓 `xxx.log`/`xxx.jsonl`/`xxx.png` 的名字，带不带反引号都算。
- JSON 交给引擎：脚本把一小段 GDScript 写进这一趟的临时目录，用 `godot --headless --script` 查整份文档、逐行 JSON，
  以及试玩记录每行是否有非空的 `input` 和 `output`；临时目录收尾删掉，跑的时候把缓存目录也指到临时目录里。
- 禁词和敏感信息整段改成一趟 `awk`：禁词用 `index`，英文人名前后得不是字母数字（`Bobbing` 不算），
  邮箱、网址里的用户名、私钥头、Windows 盘符路径、几种常见密钥按长度卡，查询参数的值要 16 位以上且有数字才算。
  禁词、人名、本机路径在脚本里拆成几节字符串拼起来，脚本本身也在扫描范围里。读不了的文件在扫描前就点名报出。
- 符号链接在 `find -type l` 里点名。
- `.dockerignore` 的两行改成 `**/*.import`、`**/*.uid`。
- `same_picture` 改成看两样：整张图逐像素最大通道差的平均值（上限 8），和 8×8 小块里一半以上像素变了的块所占比例
  （上限 2%）。字体换过只动笔画，平均差 2.7 以内、成片小块 1.5% 以内；换成别的画面成片颜色不一样，平均差 20 以上。

### 怎么确认的

- 真跑过的：`bash env/check_layout.sh --first` 六节全过、退出 0，一趟 1.8 秒；把第六步那八个日志各写一行占位再跑
  不带 `--first` 的，也六节全过、退出 0（占位跑完就删了）。
- 逐样弄坏各跑一遍，都点名报错、退出 1，事后照原样还原、`git status` 干净：
  - `REQUIREMENTS.md`、`README.md` 清空、`ai_trace/step5.md` 只剩一个空格：三个都报“必交文件是空的”。
  - `env/play.sh`、`reference/ui/game.gd`、`ai_trace/step5b.md` 连文件和来源表那行一起删：三个都报“缺少必交文件”。
  - `TRACE.md` 的 R01 写两行 / 引 `T99` / C01 只剩编号：分别报“写了 2 行”“引了不存在的编号：T99”“缺问题/缺达标条件/缺证据”。
  - `playtest/rubric.json` 截断、`inputs.jsonl` 第 5 行写成 `{oops}`、`run.jsonl` 第 7 行去掉 `output`、第 9 行去掉 `input`：
    分别报解析不了、第 5 行不是 JSON、第 7 行少了 output、第 9 行少了 input。
  - `SOURCES.md` 后三栏空 / 同一文件写两行 / 授权改成“不允许用于模型训练与评测” / 加 `../README.md` 和 `/etc/passwd` 两行：
    四种都点名报出。
  - `LICENSE.md` 只剩一个字母：报没有 MIT 和那两句授权。
  - 根上放一个符号链接：点名报出。
  - 带 `--first` 把 `evidence/baseline/a.png`、`run.jsonl` 各换成一个字母：报“证据图片不是 PNG”和“第 1 行不是 JSON”。
  - `TRACE.md` 里把 `step3_reference_test.log` 改成 `step3_refernce_test.log`（不带反引号）：报“证据文件缺失”。
  - `README.md` 改成 `chmod 000`：报“必交文件读不了”和“这个文件读不了，查不了里头有没有敏感信息”。
  - `README.md` 里加一行 Windows 盘符开头的本机路径：报“不该出现的内容”和“Windows 本机路径”两条。
  - `README.md` 里加 `Bobbing` 和 `?key=left`：六节全过、退出 0；换成带一长串字母数字的钥匙参数就报“查询参数里的钥匙”。
  - 另外抽查：邮箱、家目录那种本机路径、两个英文人名、私钥头、`sk-` 开头的串、请求头里的令牌，各报各的。
- 看图这一处是真渲染出来试的：
  - 用 `xvfb-run` 加 Mesa 软件渲染，照 `reference/` 正常出一套图（拷到临时目录里的副本），
    `evidence/baseline/` 的 `a.png`、`win.png`、`lose.png` 跟它是同一画面，`same_picture` 判“是”。
  - 把临时副本里 `reference/ui/look.gd` 的字体依次改成思源宋体、同族细一号（400）、只留 DejaVu 兜底，
    各重放一遍文字试玩截一套图，跟留档比：三套九张全判“是”（平均差 2.7 以内、成片小块 1.5% 以内）。
  - 拿 `evidence/baseline/` 里几张互相比：`win` 对 `lose`、`win` 对 `a`、`lose` 对 `a`，还有 `win` 对开场板子、
    `a` 对五种敌人状态那张，全判“否”（平均差 20 以上、成片小块 18% 以上）。
  - 端到端：`bash env/verify_playtest.sh --judge <思源宋体那套图>` 十二条全“是”、退出 0；
    把 `win.png` 换成 `lose.png` 再判，C11 报“win.png 跟重放截的不是同一画面”判“否”、退出 1。
- 没有 docker，这一小份没碰 `env/verify.sh`，也没有再拿假 docker 试它。
- 顺带说明：不带 `--first` 时第六步那八个日志是必须有的，所以现在这份交付件在它们还没生成时要用 `--first` 才过；
  外面跑完第一遍复验把这八个日志带回来以后，带不带 `--first` 都过。

## 试玩补图、来源照实登记、说明和授权对准

这一小份只改给人看的文件：`playtest/` 里新添 `a.png`、`win.png`、`lose.png` 三张图，`playtest/PLAN.md` 头一条示范命令那一处，
`SOURCES.md`、`LICENSE.md`、`README.md`、`CHANGELOG.md` 和这一节。规则层、画面层、四个版本、`tests/`、
`env/` 里的脚本、`playtest/feedback.md`、`playtest/run.jsonl`、`playtest/inputs.jsonl`、`ai_trace/step5b.md`、
`evidence/baseline/` 一个字没动；没有下载代码和素材，没有用 python 或 jq。

### 原来是哪儿不对

- 试玩的三张图没交。`playtest/run.jsonl` 里第 5 行、第 87 行、第 106 行各截过一张 `a.png`、`win.png`、`lose.png`，
  图没跟着记录放，十二条只过九条——差的正好是要图的三条：C01 要 `a.png`、C11 要 `win.png`、C12 要 `lose.png`，缺图就判否。
- `playtest/PLAN.md` 开头头一条示范命令写的是 `bash env/verify_playtest.sh evidence/baseline`，照它一跑就把留档盖了。
- `SOURCES.md` 里 `starter/`、`broken_a/`、`broken_b/` 的 120 个文件全写成改过，实际有 115 个跟 `reference/` 一字不差；
  `playtest/run.jsonl` 那一行写的是“两局试玩”，实际试玩的人玩了三局；三张图没登记；
  模型版本只写了 `DeepSeek-V4.1-Flash-1214`，没写凭什么这么认；第三方只分了两栏，没把随包带着的和建镜像下载的、跑时用的分开。
- `LICENSE.md` 的授权只写了“本项目代码与文档”，截图、日志、试玩记录算不算没写。
- `README.md` 有六处跟实际对不上：没写只支持 x86_64 的 Linux；没说清楚联网只在头一回建镜像、断网是第 2 到 5 步；
  把 `playtest/` 里的逐行收发说成“聊天记录”；没写怎么自己判一遍试玩那份；键没列全；顶上牌子写成“写着步数和剩余时间”，
  其实写的是状态和剩余时间；“每最多五条”是笔误。

### 怎么改的

- 图是**事后照原来的输入重放截的**，不是试玩当下截的那张：用 `env/playtest_judge.gd --extract` 抽出 `playtest/run.jsonl`
  每行的 `input`（130 行），`SHOT_DIR` 指到一趟临时目录，`bash env/play.sh reference` 从头重放一遍，拿到重放的
  `a.png`、`win.png`、`lose.png`，拷进 `playtest/`。重放截的图跟试玩当天那张在整张平均差和成片小块上都算同一画面，
  `--judge` 里的 `same_picture` 也认。
- `playtest/PLAN.md` 那一处改成 `bash env/verify_playtest.sh evidence/rerun`，加一句“`evidence/baseline/` 里的留档别动”。
  方案别的字没动（它写的“两局”是方案自己的两局，试玩的人另玩了三局，记录在 `run.jsonl` 里）。
- `SOURCES.md`：把三个版本的每个文件跟 `reference/` 逐个 `cmp`，37+39+39=115 个一样的改写成“照 `reference/` 原样复制”；
  真改过的五个写清改了什么：`starter/sim/inspect_chase.gd`（查看与追击这一层掏成空壳）、
  `starter/sim/order_queue.gd`（暂停与队列这一层掏成空壳）、`starter/sim/sound.gd`（脚步声这一层掏成空壳）、
  `broken_a/sim/sim.gd`（暂停时敌人计时照样走，只挂 T01）、`broken_b/sim/sound.gd`（`reach` 不再按墙数折半，只挂 T04）。
  `playtest/run.jsonl` 那一行改成三局，三张新图各登记一行；模型版本补上依据（DeepSeek 官方接口文档 2026-12-14 的更新，
  `deepseek-flash` 由 `DeepSeek-V4.1-Flash-1214` 提供）；第三方重写为随包带的一份 Godot 许可证原文、
  建镜像时联网下载的（Debian、Godot 引擎、curl、unzip、ca-certificates）、跑的时候要用的（Xvfb、xauth、Mesa、系统字体、引擎依赖的库）。
- `LICENSE.md`：授权范围逐项写全（代码、文档、截图、日志、试玩记录），第三方不在内。
- `README.md`：六处照上面对准；键是对着 `reference/ui/game.gd` 的 `SELECT_KEYS`、`GAIT_KEYS`、`ACTION_KEYS`、
  `_on_key` 和 `reference/ui/top_sign.gd` 核过才写的：1/2/3 选人，W/S/C 走跑蹲，E/R/Q/B/F 五个动作，M 开关声音，
  回车（或 Esc、空格）收起开场说明，空格暂停，Z 撤最后一条，T 弹出重开确认（Esc 关掉），结算板上回车重开；
  顶牌只有“已暂停 / 进行中”和剩余时间；队列上限 `Constants.MAX_QUEUE` 是 5，排满时的话是“一个人最多排五条”。
- `CHANGELOG.md`：早先那条“示范命令换成 `evidence/baseline`”“授权只写代码与文档”“来源表两栏”的说法都注明了后来改成什么样，
  并在末尾补了这一段收尾的记录。

### 怎么确认的

真跑过的：

- 抽 130 行输入、重放（`real 21.5s`，退出 0，回话 130 行），临时目录里截出三张 1280×720 的图，`a.png`、`lose.png` 跟
  `evidence/baseline/` 里同名的两张逐字节相同（`cmp` 过），`win.png` 是 100003 字节，跟基线的 99978 不同——
  基线那份是 `inputs.jsonl` 两局的赢（第 81 行、第 4409 步），这份是三局记录里第一局的赢（第 87 行）。
- 三张图拷进 `playtest/` 后 `bash env/verify_playtest.sh --judge playtest`：退出 0，C01 到 C12 十二条全“是”，
  其中 C11 报“win.png 绿底 88% 红底 0% 绿条 100% 红条 0% 白字 2080 像素”，C12 报“lose.png 绿底 0% 红底 88% 绿条 0% 红条 100% 白字 2095 像素”。
- 逐个 `cmp` 数过三个版本跟 `reference/` 一样的文件：37、39、39，共 115，跟来源表里写“照 `reference/` 原样复制”的 115 行对得上。
- `bash env/check_layout.sh --first`：六节全过、退出 0；改动每落一处就提交了一回，最后工作区干净。
- `bash env/test.sh reference`：八道全过、退出 0，最后一行 `总失败：[]`。

没跑的：这一小份没碰 `env/` 里的脚本，也没有 docker，镜像构建和容器里那五步还是没在这台机器上真跑过，不假装跑过。

## 把真跑那条命令剩下的几处补齐

这一小份只改 `env/verify.sh`、`env/verify_playtest.sh`，加上 `CHANGELOG.md` 和这一节。
`env/test.sh` 逐行看过，没有要改的地方：时限、输出先落临时目录、超时和断言没过分开，前一小份已经做好，这一份没碰它。
规则层、画面层、四个版本、`tests/`、`playtest/`、`REQUIREMENTS.md`、`TRACE.md`、`SOURCES.md`、`evidence/`、
`env/` 里别的脚本一个字没动；没有下载代码和素材，没有用 python 或 jq。

### 原来是哪儿错

- `env/verify.sh` 起容器前先 `: > "$cf"` 把编号文件建出来。真 docker 的规矩是编号文件由它自己新建，
  看见已经在了就拒绝、退出 125；所以**头一个容器就会起不来**，整条命令一步都走不下去。
  而且每一趟都重用同一个 `$tmp/cidfile`，就算头一个侥幸起了，后头也会撞上。
- `drop_container` 里 `docker rm -f "$cid" >/dev/null 2>&1 || true` 把结果全吞了：容器删不掉照样往下走，最后照报六步全过。
- `log()` 只是一句 `printf ... >> "$vlog"`，写不进去（盘满、写到大小上限）返回非 0 也没人看，日志少了半截照样报全过。
- 第 6 步一件一件 `mv -f "$src" "$out/$name"`。换到一半失败就是新的旧的混在一块儿，
  而 `leave` 张口就说“原来留着的文件一个字没动”，说的不是实情。
- 第 3、4 步的 `check_test_log` 只看每道题那一行有没有、`总失败` 有没有，不看：
  每道题断言总数是不是大于零、`实测=失败0` 跟“过”对不对得上、有失败是不是写的“不过”；
  `总失败` 那行的写法也不查，`sed 's/[[:space:]]//g'` 一洗，`["T 01",,]` 拆出来还是 `T01`，等于认了这种不成样的写法。
- `docker --version 2>&1 | head -n1` 连退出码都不看，`docker --version` 报错的时候把报错那行当成版本号记进总日志。
  第 5 步记的“取产物退出码”是照 `cp_ok` 算出来的 `$((cp_ok == 1 ? 0 : 1))`，不是 docker cp 真正的退出码；
  取镜像编号那一下也没记退出码。总日志里没有内存。
- 没有 `flock` 的机器上，锁是靠 `mkdir` 锁目录拿的，可 `trap on_exit EXIT` 排在拿锁**之后**：
  拿锁以后到装好 trap 之间，建临时目录、写总日志这两处 `exit 1` 都会把锁目录留下，下一趟就再也进不来。
- `env/verify_playtest.sh` 的 `run_judge` 只认“判分脚本退出码 + 有没有 `C[0-9][0-9] ` 行”：
  判分脚本只打一条“是”、或者十二条里有一条“不是”而自己退出 0，都算过。
  `--judge` 给的目录是符号链接不拦；重放那趟的输出目录是符号链接也不拦，`mkdir -p` 之后顺着链接写到别处去了
  （`playtest/` 那个特例是按 `pwd` 比出来的，链接指到别处就比不出来了）。
  写 `run.jsonl`、搬图那两处 `: >`、`printf >>`、`rm -f`、`cp` 都没看返回码。

### 怎么改的

- `env/verify.sh`：
  - 编号文件改成每起一个容器换一个新名字（`cid_seq` 加一，`$tmp/cidfile.$cid_seq`），**不预先建**，
    起之前先看这个名字还没被占；用完 `rm -f` 删掉。
  - `drop_container` 把 `docker rm -f` 的退出码看住，删不掉就把容器编号打到终端、返回 1；
    `remove_container` 收到 1 就按“自己起的容器删不掉”停下，退出非 0。收尾和被打断时也一样报编号。
  - `log()` 每写一句都看返回，写不进去就 `echo` 说清停在哪一句并退出 1。
  - 第 6 步改成两步：先 `mktemp -d "$out/.stage.XXXXXX"` 在目的地旁边（同一块盘）把所有件 `cp` 进去、逐个查非空，
    齐了才动目的地；换的时候旧的先挪进暂存目录里的 `.old`，新的再挪到位。半道失败就按名字倒着还原
    （还没换进去的只把旧的放回，已经换进去的先撤掉再放回旧的）；还原成功说“$out 已经恢复成换之前的样子”，
    还原也失败就照实说“半新半旧，别当结果用”，并把备好的一整套留在那里、把路径打出来。
  - 顺手补了一处：`step6_verify.log` 自己也在那十二件里，备齐的时候它还没有收尾那句，
    换成“备齐再换”以后目的地那份日志会缺最后一句。改成换完以后再把收尾那句追加进 `$out/step6_verify.log`，
    追加不成也停（这时候结果是换进去了，所以只说收尾没写成）。
  - `check_test_log`：每道题那一行拆出失败数、总数、结论，`总` 得大于零，`失败0` 配“过”、有失败配“不过”，
    对不上就点名；`总失败` 那行单独交给 `parse_total_line`，只认 `总失败：[]` 和 `总失败：["T01", "T04"]` 两种写法
    （正则卡住格式，另外查同一编号写两遍），不认的就说“写法不规矩”。
  - `docker --version` 看退出码和空输出，出错就停、把最要紧几行打出来，不再往下记成版本；
    取镜像编号那下补记退出码；第 5 步的 `docker cp` 直接取 `$?` 记进去；总日志开头加一行内存（读 `/proc/meminfo` 的 `MemTotal`）。
  - 变量声明、`on_exit`、`trap on_exit EXIT` 都挪到拿锁之前，锁目录的 `rmdir` 留在 `on_exit` 里，
    所以拿锁以后不管停在哪一步都放开。`interrupted` 里顺手把这一趟自己新建的空目录也 `rmdir` 掉。
- `env/verify_playtest.sh`：
  - `run_judge` 加 `check_judge_lines`：`C01` 到 `C12` 每条正好一行、总共正好十二行、每条最后一个词是单独的“是”，
    少一条、多一条、重一条、写着“不是”都算不过；判分脚本自己退出非 0 时也补一句话说清楚为什么不算过。
  - `--judge`：给的目录是符号链接就停（还是打完十二条“否”、退出 1）；非 `--judge`：输出目录是符号链接就停，一个字节都不写。
  - 写 `run.jsonl`（建空文件、逐行追加）、清旧图、搬图，每一处都看返回码，不成当场停并说清是哪一步。

### 怎么确认的

**这台机器仍然没有 docker**，`env/verify.sh` 对着真 docker 的那一趟没有真跑过，不假装跑过。
下面关于 `env/verify.sh` 的结论都是拿放在 `/tmp` 的假 `docker` 试出来的，**是假的**；
假 `docker` 照真 docker 学了两条规矩：`--cidfile` 指的文件已经在了就拒绝并退出 125（这一条单独试过，确实退出 125），
容器起起来以后才把编号写进那个文件。跑题和判分用的料是**真跑**收下来的输出：
四个版本的 `env/test.sh` 各跑一遍（`reference` 退出 0、`starter` 挂 T01 到 T04、`broken_a` 只挂 T01、`broken_b` 只挂 T04，
后三个退出 1，跟原来一样），文字试玩真重放一遍收下十二条和四件产物。

- 假 docker 逐项试过的（一共 106 处对上，另加备料失败和假 docker 自己那两条）：
  - 全过那一趟：退出 0，十二件换进 `evidence/rerun/`，四件产物跟取出来的一件不差；
    总日志里有系统、处理器、内存（GiB）、docker 版本、镜像编号、引擎版本、各步命令和退出码（取镜像编号、取产物那两行也在），
    换完以后收尾那句也在；日志里没有本机路径（`/work/.verify-out` 是容器里的路径，不是本机的）；
    七个容器各用各的编号文件、都删了；暂存目录和这一趟的临时目录都收干净。
    带 `--baseline` 那趟写基线、不带 `--first` 就不写头一遍那句、也不传 `--first`、不碰 `rerun`。
  - 容器删不掉：退出 1，终端和日志里点名 `fakecid...`，`evidence/rerun` 也不留（这一趟自己建的空目录收掉了）。
  - `docker --version` 自己出错：退出 1、说清、不建目录、没把报错当版本号。
  - `docker cp` 没成：退出 1，日志里记的真退出码是 1（不是算出来的），原来留着的日志和产物一个字没动。
  - 总日志写不进去（忽略 SIGXFSZ 加 `ulimit -f 1` 让它写出错）：当场停，点名写不进去的是哪一句，不报全过，也不再往后跑。
  - 换到一半失败：目的地原来没有这十二件时，换进去的撤掉、目录收掉；原来有整套旧文件时逐件 `cmp` 一样、没多出文件；
    连还原也失败时照实说半新半旧、指出备好的那一整套还在哪儿、不说“恢复好了”。
    备料那一步失败（`cp` 半道失手）也说清是哪个文件、旧的十二件一字未动、暂存目录收掉。
  - 第 3、4 步：断言总数 0、失败 0 却写“不过”、有失败却写“过”、`总失败：["T 01",,]`、`总失败` 写两行、
    同一编号写两遍、少一道题的收尾行、`总失败` 跟各题对不上、`总失败` 那行没有、对照版挂的题不对、对照版退出 3，
    十一种都点名报出并退出 1。
  - 没有 `flock`（把 `flock` 从 PATH 里拿掉）：第 2 步挂掉后锁放开；头一趟在容器里跑时第二趟被拦住说清；
    给头一趟发 TERM 退出 143、容器删掉、锁放开、不留空目录。
- `env/verify_playtest.sh`（假判分脚本放在工程副本里，回话和十二条从文件里念）：
  只打一条“是”、十二条里一条“不是”、写“不是”而不是“是”、多出 C13、同一条写两遍、十二条全是但判分脚本自己退出 1，
  六种都退出 1 并说清；十二条全是、退出 0 才过；
  `--judge` 给的目录是符号链接时退出 1、说清、链接后头不多东西；输出目录是符号链接时退出 1、一个文件没写；
  输出目录写不了时点名 `run.jsonl`；`a.png` 位置上摆个目录、清不掉旧图时点名停车。
- 真的跑过的：
  - `bash env/test.sh reference`：八道全过、退出 0，最后一行 `总失败：[]`。
  - `bash env/verify_playtest.sh`（输出到临时目录，前后三遍）：每遍十二条全“是”、退出 0，四件产物三遍逐字节相同。
  - `bash env/verify_playtest.sh --judge playtest`、`bash env/verify_playtest.sh --judge evidence/baseline`：
    都退出 0、十二条全“是”，留档没被改动。
  - `bash env/check_layout.sh --first`：六节全过、退出 0。

## 自检脚本再补六处

这一小份只改 `env/check_layout.sh`，加上 `CHANGELOG.md` 和这一节。别的文件一个字没动：四个版本、`tests/`、
`playtest/`、`evidence/`、`env/` 里别的脚本、`REQUIREMENTS.md`、`TRACE.md`、`SOURCES.md` 都原样；
没有下载代码和素材，没有用 python 或 jq。开工前先看了 `git log --oneline -20` 和 `git status`，工作区是干净的，
前头几小份留下的话一律接着写，没有重写。

### 原来是哪儿错

1. 必交清单只列了 `playtest/` 里的文字文件，`a.png`、`win.png`、`lose.png` 没列；来源表又只查“目录里有的文件有没有登记”。
   于是三张图连同来源表里那三行一起删掉，第一节、第三节都说通过。
2. `TRACE.md` 的表格用 awk 读，`for (i = 2; i <= NF; i++) f[i] = trim($i)` 只写不删：这一行比上一行短时，
   后几栏还是上一行 `R01` 的值，所以 `| R02 | xx` 也过。引编号那条正则写的是 `^[RTC][0-9][0-9]$`，
   三位数的 `T101` 根本不匹配这条正则，也就不进“不存在的编号”那句报错。
3. 数据文件只看“解析得了、有没有 `input`/`output`、是不是空值”：十二个光秃秃的 `"C01"` 到 `"C12"` 的数组
   没有编号以外的内容也过（原来第二节只是 `grep` 十二个 `"C0x"` 在不在）；`inputs.jsonl` 里一行只有数字也过；
   `run.jsonl` 里 `{"input":0,"output":false}` 里两个字段都“有、不是空值”，也过。
   查 JSON 的引擎自己退出非 0（超时 124、脚本报错 1）时，只要它还是打出了四条结果行（或者 `-r` 判不过就干脆跳过），
   没人看 `rc`。
4. 来源表的方向是：`evidence/baseline/` 在“目录里有的文件”那一支被无条件 `continue`，登记一支带 `--first` 时也
   跳过目标在不在。结果是不管带不带 `--first`，十八件留档一行都不登记也过，多放一件没登记的也过。
   要求是只有带 `--first` 才许放过。
5. 路径只拦 `^\.\.\/` 和 `^\//` 两种，`env/../../extra.txt` 这种中间带 `..` 的写进去，只会在“找不到文件”那处被顺带撞上，
   没当成路径违规；虽然这次撞上了，可换成一个真能解析到的目标就漏了。
   `LICENSE.md` 只 `grep` 了 `MIT` 和两句授权，把正文全删成这三行也过。
   图片只用 `head -c 8` 比头八字节，截剩 8 个字节、或者写到一半的 PNG 也是“真 PNG”。
6. 查询参数里的钥匙要“够长又带数字”（`length(m) >= 16 && m ~ /[0-9]/`），`?token=` 后面挂一长串纯字母就漏了；
   报错也只说到文件，不说第几行。

### 怎么改的

- 必交清单加 `playtest/a.png playtest/win.png playtest/lose.png`；必交文件循环里，`*.png` 改走 `is_png`，不再只看有没有正文。
- `is_png` 改成整张看：文件大小不小于 100 字节，头八字节是 `89504e470d0a1a0a`，第 13 到 16 字节是 `IHDR`，
  末尾 12 字节是 `0000000049454e44ae426082`（`IEND` 块）。留档图报错那句也跟着改成“不是完整的 PNG”。
- 追踪表的 awk：`if ($0 !~ /^\|/) next` 之后先 `delete f` 再填格子（mawk 1.3.4 也认这句，试过）；
  引编号的正则改成 `^[RTC][0-9]+$`，`want` 里还是 `R01` 到 `R24`、`T01` 到 `T08`、`C01` 到 `C12`，
  所以 `T101`、`R25`、`C13` 这种都点名。改完先拿正常 `TRACE.md` 过了一遍 awk，确认里面的 `R/T/C` 记号没有一个被误报。
- 第二节里那段 `grep '"C0x"' rubric.json` 删掉，交给第五节的内容查，不再重复。
- 第五节：四份文件不再用 `-r` 筛掉，都送进去；`rubric` 改成查结构（十二个对象、编号 `C01` 到 `C12` 各一次、
  问题与判定条件是非空文字、对应需求与证据是非空文字数组）；`lines` 每行要是非空对象；`record` 每行 `input`、
  `output` 都得是非空对象。`out=$(...)` 之后看 `rc`：非 0 就点名“查 JSON 的引擎自己退出 $rc”，
  并把引擎的 stderr 头几行打出来；`rc` 是 0 但回话条数对不上，另说“只回了 N 条”。
- 第三节：路径改成先拦绝对路径，再拦任何一级是 `..` 的；目录里有的文件那一支改成
  `if [[ $first -eq 1 && "$f" == evidence/baseline/* ]]; then continue; fi`，不带 `--first` 就得在表里。
  登记一支本来就已经是“带 `--first` 才 `continue`”，这次没动，配起来两个方向就都严了。
- 第一节的 `LICENSE.md` 检查加四句必须在：`Permission is hereby granted, free of charge`、
  `THE SOFTWARE IS PROVIDED "AS IS"`、`WITHOUT WARRANTY OF ANY KIND`、`Copyright`；原来那四条（有 `MIT`、没有“不允许”、
  两句授权都在）保留。
- 第六节：`report` 里带上 `ln`（主循环 `{ ln = FNR; scan($0) }`），所有报错都多了“第几行”；
  查询参数那条去掉 `m ~ /[0-9]/`，够 16 个字符就报，报的仍然只是“敏感信息（查询参数里的钥匙）在哪个文件第几行”，不印值。
  改完先在整个目录里搜过 `[?&](...)=` 这类写法，只有四处 `?key=left`（4 个字符），不会被误伤。

### 怎么确认的

全都是真跑 `env/check_layout.sh` 试的，没有假的东西；这一小份没碰 `env/verify.sh`，也就没用到假 docker。

做法：把整包（去掉 `.git`）铺一份副本到临时目录，每次只弄坏一处，跑 `bash env/check_layout.sh --first`
（第 4 条的两种跑法是故意不带 `--first`），看退出码、报错文字和耗时。逐条结果：

| 弄坏的地方 | 退出码 | 报错头一句 | 耗时 |
| --- | --- | --- | --- |
| 删 `playtest/` 三张图连同来源表那三行 | 1 | 缺少必交文件：playtest/a.png | 2s |
| `TRACE.md` 的 `R02` 只写两格 | 1 | TRACE.md 的 R02 没有对应的 T 或 C | 1s |
| 某行的 `T` 编号写成 `T101` | 1 | TRACE.md 引了不存在的编号：T101 | 1s |
| `rubric.json` 换成十二个光秃秃的编号 | 1 | 数据文件 playtest/rubric.json：第 1 项不是对象 | 2s |
| `inputs.jsonl` 第 7 行只写数字 | 1 | 数据文件 playtest/inputs.jsonl：第 7 行不是对象 | 2s |
| `run.jsonl` 第 3 行写 `{"input":0,"output":false}` | 1 | 数据文件 playtest/run.jsonl：第 3 行的 input 不是对象 | 2s |
| 不带 `--first` 跑（留档一件没登记） | 1 | 来源表漏了文件：evidence/baseline/a.png（共点了 10 个名） | 2s |
| 十八件登记齐了再多放一件 `evidence/baseline/extra.log`（不带 `--first`） | 1 | 来源表漏了文件：evidence/baseline/extra.log | 2s |
| 来源表里写 `env/../../extra.txt` | 1 | SOURCES.md 的路径不能往上跳（带 ..）：env/../../extra.txt | 2s |
| `LICENSE.md` 只剩三个字母和两句授权 | 1 | LICENSE.md 里缺 MIT 许可证正文这句：Permission is hereby granted, free of charge | 1s |
| `playtest/win.png` 截剩开头 8 个字节 | 1 | 必交图片不是完整的 PNG：playtest/win.png | 2s |
| `evidence/baseline/win.png` 截到 4000 字节 | 1 | 证据图片不是完整的 PNG：evidence/baseline/win.png | 2s |
| `README.md` 里添一句带长纯字母 `token` 的链接 | 1 | 敏感信息（查询参数里的钥匙）在 README.md 第 50 行里 | 2s |

- 那串值确实没印出来：把那一趟的输出整份 `grep` 过那串字母，命中 0 次。
- 假 `godot`（放在 `/tmp` 的一个只会往 stderr 写一行、退出 3 的壳，`PATH` 顶到前面）那一趟：退出 1，
  报“查 JSON 的引擎自己退出 3，这一节没查完”，并把它那句原样打出来。**这个是假的**，只是试脚本看没看 `rc`。
- 十八件都登记齐、留档也在的副本，不带 `--first` 跑：退出 0，六节全过（这些登记行是临时拼上去试的，没写进本目录的 `SOURCES.md`）。
- 好好的本目录：`bash env/check_layout.sh --first` 六节全过、退出 0，`time` 量到 1.8 秒（每处弄坏那一趟也是 1 到 2 秒，都在 20 秒内）。
- 收尾前 `bash env/test.sh reference` 八道全过、退出 0，最后一行 `总失败：[]`；`git status` 干净。

## 拿到真跑的日志，收尾

这一小份只动了 `SOURCES.md`、`tests/README.md` 末尾那一句、这本记录和 `CHANGELOG.md`；
`evidence/baseline/` 里第一遍真跑出来的八个日志原样提交，一个字没改；别的东西一个字没动。
没有下载代码和素材，没有用 python 或 jq。

### 第一遍真跑的结果

在一台 2 核、3.6 GiB 内存的 Ubuntu 24.04.4 机器上真跑了 `bash env/verify.sh --baseline --first`，
六步全部通过，用了 175 秒。每一步的退出码照 `evidence/baseline/step6_verify.log` 记的：

| 步骤 | 命令要点 | 退出码 |
| --- | --- | --- |
| 1 建镜像 | `docker build -f env/Dockerfile -t night-shift .` | 0 |
| 取镜像编号 | `docker image inspect -f {{.Id}} night-shift` | 0 |
| 查引擎版本 | 断网容器里 `godot --version`，版本 4.8.stable.official.6b1d9928d | 0 |
| 2 目录自检 | 断网容器里 `bash env/check_layout.sh --first` | 0 |
| 3 参考实现 | 断网容器里 `bash env/test.sh reference` | 0 |
| 4 初始仓库 | 断网容器里 `bash env/test.sh starter` | 1 |
| 4 缺陷 A | 断网容器里 `bash env/test.sh broken_a` | 1 |
| 4 缺陷 B | 断网容器里 `bash env/test.sh broken_b` | 1 |
| 5 文字入口重放 | 断网容器里 `bash env/verify_playtest.sh .verify-out`，再 `docker cp` 出来 | 0 |

第 6 步把这一趟的八个日志和四件重放产物整批换进 `evidence/baseline/`；日志结尾写明这是头一遍收日志。
这八个日志是 `step6_docker_build.log`、`step6_layout.log`、`step6_reference_test.log`、
`step6_starter_test.log`、`step6_broken_a_test.log`、`step6_broken_b_test.log`、
`step6_playtest_replay.log`、`step6_verify.log`，连同第五步那四件，`evidence/baseline/` 一共十八件固定文件。

### 来源表和重跑说明

- `SOURCES.md` 补上 `evidence/baseline/` 十八个固定文件各一行，按实际来历写明：日志由脚本实跑生成、
  重放记录由文字入口实跑生成、三张截图由游戏引擎渲染生成；开头那句改成留档已经登记在表里。
- `tests/README.md` 第四节末尾那一句改掉：重跑只出十二件（第六步八个日志加四件重放产物），
  另外六个日志是前几步留下的，只在 `evidence/baseline/` 里有。

### 目录自检和三次破坏

本地不带 `--first` 跑 `bash env/check_layout.sh`：退出 0，六节全过。再故意弄坏三样，每次都点名报错并退出 1，
验完照原样还原：

- 删掉 `licenses/Godot.txt`：退出 1，报“缺少必交文件：licenses/Godot.txt”和“来源表这一行在目录里找不到：licenses/Godot.txt”。
- `TRACE.md` 删掉 `R13` 那一行：退出 1，报“TRACE.md 缺少 R13 这一行”。
- `SOURCES.md` 删掉 `env/verify.sh` 那一行：退出 1，报“来源表漏了文件：env/verify.sh”。

三处都还原后再跑一遍 `bash env/check_layout.sh`：退出 0、六节全过；目录里没有残留 `.godot/`、`*.uid`、`*.import`，
`git status` 干净。
