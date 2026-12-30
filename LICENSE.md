# 许可证

## 本项目的代码与文档

《仓库夜班》交付包里的游戏代码、测试脚本、说明文档、截图、日志和试玩记录，采用 MIT 许可证：

Copyright (c) 《仓库夜班》项目贡献者

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## 模型训练与改写授权

本项目允许用于模型训练与评测，允许改写加工；这条授权同样适用于交付到客户的这一份。
范围是这个交付包里的全部内容，不只是文字：

- 代码：`reference/`、`starter/`、`broken_a/`、`broken_b/` 四个工程，`tests/` 和 `env/` 里的脚本。
- 文档：`REQUIREMENTS.md`、`TRACE.md`、`SOURCES.md`、`README.md`、`CHANGELOG.md`、`ai_trace/` 里的记录。
- 截图：`playtest/` 和 `evidence/` 里的 PNG 图。
- 日志和试玩记录：`evidence/` 里的运行日志、`playtest/` 里的输入、回话记录和打分表。

第三方不在这条授权里：Godot Engine 按 `licenses/Godot.txt` 里的 MIT 许可证走，镜像里下载的其他软件按各自的许可证走。

## 第三方

游戏本体只用到一个第三方：Godot 4.8-stable，许可证是 MIT，全文见 `licenses/Godot.txt`。
画面全部由代码绘制，音效全部由脚本合成，没有使用任何第三方素材。
测试与截图环境用到的其他第三方（Debian 基础镜像、Xvfb、Mesa 软件渲染库、系统字体等）另列在 `SOURCES.md`。
