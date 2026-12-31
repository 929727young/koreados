# 开发与测试

[项目首页](../README.md) · [技术实践](Engineering.md) · [第三方许可](../THIRD_PARTY.md)

以下流程适用于 Windows PowerShell。安装 Python 3.10+、Go 1.24+、Git for Windows 和带 texluajit 的 TeX Live。确保 python、go、texluajit 都能从终端运行，Git Bash 位于默认安装目录。首次构建 Full 1 需要连接 GitHub 获取 KindleMTP 发行包及源码。

## 从干净的仓库构建 9.3.4

在仓库根目录执行以下命令。构建结果写到仓库**上一级**的 release 文件夹，建议在独立工作目录执行，避免覆盖旧产物。

~~~powershell
python -B build.py
python -B smoke.py
python -B test_full.py
$env:KOREADOS_TEST_FULL = '1'
try { python -B smoke.py } finally { Remove-Item Env:KOREADOS_TEST_FULL }
~~~

- build.py 按 files.txt 清单打包，交叉编译书架、云同步和传书程序，输出标准 ZIP 到 ../release/koreados-9.3.4-preview1/。
- test_full.py 会调用 make_full.py 生成全量 ZIP 和单文件脚本，输出到 ../release/koreados-9.3.4-full1/。用临时目录检查每个文件、安装保护、失败回退与首次启动。只需打包时也可以直接运行 python make_full.py。
- smoke.py 默认使用标准版。两个版本的手机端、书架和阅读流程测试使用 [dkjson 测试副本](../tests/vendor/dkjson.lua)，无需维护仓库外的引擎目录。
- make_setup.py 与 test_setup.py 仅用于历史 9.1.4 标准版，勿用于生成 9.3.4。

电脑测试替代了设备服务，无法检验图书馆识别大脚本、实体屏幕残影、休眠电流或实际 USB 枚举。发布前请在目标设备验证首次安装、空书库、阅读、睡眠唤醒、传书、退出和卸载。反馈请隐去书名、账号、设备序列号和传书链接。

## 自动化测试与发布校验

以下为本地自动化测试。在仓库根目录执行上方构建命令后，再运行以下检查。Go 测试按模块执行，需要 Go 工具链在 PATH 中。

~~~powershell
go -C src/phone test ./...
go -C src/shelf test ./...
python -B verify_release.py
~~~

| 检查 | 通过条件 |
| --- | --- |
| [smoke.py](../smoke.py) | 标准与全量模式分别检查启动、阅读、休眠和返回流程，包内项目许可、授权声明及证书许可与源码一致。 |
| [test_full.py](../test_full.py) | 临时目录中模拟首次安装，验证已有安装保护、损坏输入、写入失败回退和逐文件比对。 |
| [手机传书](../src/phone)与[书架](../src/shelf) | Go 测试通过，包括路径检查、文件操作与回收站处理。 |
| [verify_release.py](../verify_release.py) | 三个附件与清单逐项匹配，两份 ZIP 可读且无重复文件名，安装器内嵌的 ZIP 与全量 ZIP 字节一致。 |

**核对已发布的 9.3.4。** 从 [Release](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1) 下载两个 ZIP、koreados-Full.sh 和 [SHA256SUMS.txt](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/SHA256SUMS.txt)，放进同一目录。执行 `python -B verify_release.py "下载目录"`，脚本只读取文件，不运行安装器。只下载一项时，按[手动校验指南](Installation.md)核对该项即可。

**准备新版本。** 先同步更新构建脚本、校验脚本及文档中的版本号和文件名。从准备打标签的提交构建，运行两种模式的模拟测试、Go 测试和硬件检查。只上传两份 ZIP、单文件安装器及对应清单，保留同版本的构建源码与第三方许可。发布后重新下载附件核对。不要用新构建覆盖旧版本的附件或校验值。

已发布的 v9.3.4-full1 早于项目许可文件的加入。当前主分支新构建包含额外许可文件，文件数与 SHA-256 会变化。复核历史包请使用原发布清单。

## 其他测试与界面预览

执行 `python sample.py` 可生成原创注释体验册。使用 `texluajit preview84.lua home.svg calendar.svg search.svg excerpts.svg folder.svg detail.svg` 生成六张示例界面。Kindle 预览图按 1272 × 1696 渲染。`phone` 和 `manager` 是手机传书测试页面截图，使用模拟书库，仅供参考。

`v90-test.lua` 覆盖图书馆筛选、卷号识别、旧统计迁移与日历。`journey90.lua` 从实际 `reader70.lua` 入口模拟触控，覆盖图书馆、键盘、开书、章节剩余页数、跳转、睡眠、从日历续读和退出。两者都由 `smoke.py` 在临时目录中调用，切勿在有个人数据的运行目录中直接执行。

Go 测试在 `src/phone` 和 `src/shelf` 下运行 `go test ./...`。云服务只随包交叉编译，不在测试中访问用户的云盘。

`covers-test.lua` 验证同名书封面、缩放缓存和缺图回退。`phone-test.lua` 和 `smoke.py` 在临时目录中测试文件管理、旁注、划线、统计、批量回收与恢复。手机传书的局域网服务只允许 `book` 和 `documents` 内受支持的文件。书籍修改经当前 KOReadOS 前台执行，网页无永久清空入口。

本地网页联调使用 Python、Node.js、playwright-core、Chrome 和 texluajit。在 Node 可找到 playwright-core 时运行 `python webcheck.py 临时预览目录`。测试只连回环地址，使用临时书库，检查上传、下载、中文改名、移动、批量回收与磁盘记录。可用 `CHROME_PATH` 指定本地 Chrome。

---

## 项目状态与共建调试

本项目目前仍处于**初期快速迭代阶段**，主要在作者自用的 Kindle Paperwhite 12 代（PW6，固件 `5.20.1`）上实机验证，边缘场景与其他分辨率/机型的适配仍在持续完善中。

如果你有 **Vibe Coding（AI 辅助编程）经验**，或者熟悉 Lua / Go / Shell，非常欢迎一起参与调试、改造与适配：

- 仓库内置了完整的本地构建与模拟测试链路（`build.py`、`smoke.py`、`test_full.py`、`preview84.lua`、`webcheck.py`），可以直接借助 AI 工具在电脑上快速定位问题、渲染界面预览、跑完回归测试再上真机。
- 欢迎一起探索更多机型分辨率适配、阅读排版细节、书库管理交互和稳定性优化。

### 协作与反馈链接

- 演示视频（B 站）：[受够原生整理和 KOReader 复杂菜单，我给越狱 Kindle PW6 重做了中文桌面 KOReadOS（附实机演示）](https://www.bilibili.com/video/BV1xp2DzpExv/)
- 项目仓库：[https://github.com/929727young/koreados](https://github.com/929727young/koreados)
- 问题反馈 / 调试讨论 / 机型适配登记：[GitHub Issues](https://github.com/929727young/koreados/issues)
- 提交代码与改进：[Pull Requests](https://github.com/929727young/koreados/pulls)
- 全部安装包下载：[GitHub Releases](https://github.com/929727young/koreados/releases)

> 反馈实机问题时，建议附上**机型、固件版本、KOReader 版本与复现步骤**；若附带 `KIOS/reader-v4/reader.log`，分享前请先打码书名、路径、局域网地址与账号等个人隐私信息。
