# koreados

基于 KOReader 的中文阅读桌面，面向已越狱的 Kindle Paperwhite 12 代（PW6）。从原生图书馆点开，手动退出后回到 Kindle，不安装开机任务。

[下载 9.1.4 预览版](https://github.com/929727young/koreados/releases/tag/v9.1.4-preview1) · [安装与卸载](install/KIOS/README.txt) · [功能介绍](分享文案.txt)

| 首页 | 阅读日历 | 摘录整理 |
| --- | --- | --- |
| ![模拟首页](qa/home.svg) | ![模拟日历](qa/calendar.svg) | ![模拟摘录](qa/excerpts.svg) |

以上为模拟书库预览。可从最近五本书和阅读日历续读，按书整理摘录，阅读 EPUB 和 MOBI 漫画。手机浏览器扫码即可传书、移动文件和从回收站还原书籍。免密码链接仅建议在可信局域网内使用，用完请结束传书。

## 版本选择

首次安装选 **9.1.4**。所有版本均为 PW6 手动启动预览版。请从对应的 Release 下载以 `-PW6.zip` 结尾的安装包和 `SHA256SUMS.txt`，无需逐级安装。

| 版本与下载 | 主要功能 | 适合谁 |
| --- | --- | --- |
| [9.1.4 · 推荐](https://github.com/929727young/koreados/releases/tag/v9.1.4-preview1) | 内存面板、阅读缓存清理，沿用旧数据目录 | 首次体验、从旧手动版升级 |
| [9.1 · 历史版](https://github.com/929727young/koreados/releases/tag/v9.1-preview1) | 手机网页批量整理、回收还原、摘录封面匹配 | 对比手机传书和文件管理 |
| [9.0 · 历史版](https://github.com/929727young/koreados/releases/tag/v9.0-preview1) | 按书阅读日历、离线筛选、跳转后返回原文 | 回看早期书库和阅读交互 |
| [8.4 · 历史版](https://github.com/929727young/koreados/releases/tag/v8.4-preview1) | 最近五本封面、每日时长和七日趋势 | 回看极简首页 |

**一次只安装一个版本。** 历史安装包保留 KIOS 名称与原校验值。四版共用 KIOS 和 documents/KIOS.sh。升级前备份 KIOS、书库、随书 .sdr 和 koreader/history.lua，旧手动版可原位合并新版。回退请恢复相应的完整备份，不要直接用旧包覆盖新版。个人自启设备请勿直接套用。

历史标签保存从原始发行包提取的脚本、说明和校验值，缺少当时的 Go 源码、编译产物和字体。对应 Release 的 PW6 安装包包含运行所需的工具和字体。当前 main 分支维护 9.1.4 预览版工程。

## 安装前

开发机固件为 5.20.1，竖屏 1272 × 1696。仅供 PW6 小范围测试，尚未在第二台设备验证。需要已安装 Kindle 版 KOReader，能从原生图书馆运行 .sh，且未启用设备密码。备份书库和阅读记录后，下载 Release 中以 PW6.zip 结尾的安装包，按说明合并目录。GitHub 自动生成的源码包缺少编译产物。

## 名称与版本

原 KIOS 公开版现更名为 koreados。安装目录仍叫 KIOS，启动脚本仍是 documents/KIOS.sh。旧版用户请原位合并，保留书库和阅读记录。本次沿用 9.1.4-preview1，不含个人设备的自启和 USB 实验功能。手机传书协议继续使用 X-KIOS 请求头。

## 本地构建

在本目录执行 python build.py 和 python smoke.py。需要 Python 3.10+ 和 Go 1.24+，测试脚本使用 Windows、Git Bash 和 texluajit。

files.txt 是发行文件白名单。build.py 另行交叉编译 src/shelf、src/cloud 和 src/phone 三个 Linux ARMv7 工具。请勿直接复制 install 目录，里面没有编译产物。校验和用于检查传输完整性。

测试使用模拟服务。公开推广前应在另一台符合条件的设备上核验脚本可见性、空书库、中文字体、EPUB、锁屏恢复、返回原生和卸载。请勿将开发机备份、日志、账号配置或自动启动脚本加入发布包。

## 9.1.4 回归与发布

执行 python sample.py 可生成原创注释体验册。使用 texluajit preview84.lua home.svg calendar.svg search.svg excerpts.svg folder.svg detail.svg 生成六张示例界面。Kindle 预览图按 1272 × 1696 渲染。phone 和 manager 是手机传书测试页面截图，使用模拟书库，仅供参考。

v90-test.lua 覆盖图书馆筛选、卷号识别、旧统计迁移与日历。journey90.lua 从实际 reader70.lua 入口模拟触控，覆盖图书馆、键盘、开书、章节剩余页数、跳转、睡眠、从日历续读和退出。两者都由 smoke.py 在临时目录中调用，切勿在有个人数据的运行目录中直接执行。

Go 测试在 src/phone 和 src/shelf 下运行 go test ./...。云服务只随包交叉编译，不在测试中访问用户的云盘。

covers-test.lua 验证同名书封面、缩放缓存和缺图回退。phone-test.lua 和 smoke.py 在临时目录中测试文件管理、旁注、划线、统计、批量回收与恢复。手机传书的局域网服务只允许 book 和 documents 内受支持的文件。书籍修改经当前 koreados 前台执行，网页无永久清空入口。

本地网页联调使用 Python、Node.js、playwright-core、Chrome 和 texluajit。在 Node 可找到 playwright-core 时运行 python webcheck.py 临时预览目录。测试只连回环地址，使用临时书库，检查上传、下载、中文改名、移动、批量回收与磁盘记录。可用 CHROME_PATH 指定本地 Chrome。
