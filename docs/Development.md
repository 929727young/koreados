# 开发与测试

[项目首页](../README.md) · [技术实践](Engineering.md) · [第三方许可](../THIRD_PARTY.md)

以下流程适用于 Windows PowerShell。安装 Python 3.10+、Go 1.24+、Git for Windows 和带 texluajit 的 TeX Live。确保 python、go、texluajit 都能从终端运行，Git Bash 位于默认安装目录。另需 Go 1.23.12 编译旧内核书架。

## 从干净的仓库构建 9.4.0 Beta 2

按[通用构建步骤](../universal/README.md)依次生成 PW6、多机型和通用包。三个版本从同一份源代码构建。旧版 make_full.py、test_full.py 和 make_setup.py 仅供历史标签参考。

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
| [smoke.py](../smoke.py) | 检查 PW6 的启动、阅读、休眠和返回流程，包内项目许可、授权声明及证书许可与源码一致。 |
| [universal/check.py](../universal/check.py) | 临时目录中模拟首次安装，验证已有安装保护、损坏输入、写入失败回退和逐文件比对。 |
| [手机传书](../src/phone)与[书架](../src/shelf) | Go 测试通过，包括路径检查、文件操作与回收站处理。 |
| [verify_release.py](../verify_release.py) | 所有列入清单的附件逐项匹配，各 ZIP 可读且无重复文件名，安装器内两个分支分别与对应的手动包逐文件一致。 |

下载发布页的四个 ZIP（含 KUAL 入口、KPW3 专用包）、KOReadOS-Install.sh 和 SHA256SUMS.txt 放进同一目录，执行 python -B verify_release.py "下载目录" 即可离线验证。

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

## 复现 Beta 2 的 KPW3 专用包

从 [v3 发布页](https://github.com/929727young/koreados/releases/tag/v9.3.4-kpw3-community-v3) 下载 KOReadOS-KPW3-community-v3.zip，放在仓库上一级的 release/kpw3-community-v3 下。专用包的构建脚本会核对 v3 完整包的哈希。先完成通用构建，专用包请使用独立输出目录，避免覆盖通用版校验清单。

~~~powershell
$out = "../release/koreados-9.4.0-beta2"
$kp = "$out/kpw3"
python -B community/kpw3/v4/build.py ../release/kpw3-community-v3/KOReadOS-KPW3-community-v3.zip $kp
python -B community/kpw3/v4/check.py "$kp/KOReadOS-9.4.0-KPW3-beta2.zip"
Copy-Item "$kp/KOReadOS-9.4.0-KPW3-beta2.zip" $out
Get-Content "$kp/SHA256SUMS.txt" | Add-Content -Encoding ascii "$out/SHA256SUMS.txt"
python -B verify_release.py $out
~~~
