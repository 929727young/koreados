# koreados

基于 KOReader 的中文阅读桌面，面向已越狱的 Kindle Paperwhite 12 代（PW6）。从原生图书馆点开，手动退出后回到 Kindle，不安装开机任务。

[全量安装](https://github.com/929727young/koreados/releases/tag/v9.1.4-full1) · [标准版指南](#安装指南) · [下载 9.1.4 标准版](https://github.com/929727young/koreados/releases/tag/v9.1.4-preview1) · [安装与卸载](install/KIOS/README.txt) · [功能介绍](分享文案.txt)

| 首页 | 阅读日历 | 摘录整理 |
| --- | --- | --- |
| ![模拟首页](qa/home.svg) | ![模拟日历](qa/calendar.svg) | ![模拟摘录](qa/excerpts.svg) |

以上为模拟书库预览。可从最近五本书和阅读日历续读，按书整理摘录，阅读 EPUB 和 MOBI 漫画。手机浏览器扫码即可传书、移动文件和从回收站还原书籍。免密码链接仅建议在可信局域网内使用，用完请结束传书。

## 全量安装 · 9.1.4 Full 1

已完成 Vera 越狱并装好 Kindle 版 KOReader 的 **PW6**，首次安装只需下载一个文件。请确认原生图书馆能运行 .sh，KOReader 能正常启动，已退出阅读器，设备密码锁已关闭。其他机型请勿安装。建议先备份书库和记录，预留 150 MB 空间。

1. 下载 [koreados-Full.sh](https://github.com/929727young/koreados/releases/download/v9.1.4-full1/koreados-Full.sh)，原样复制到 Kindle 的 **documents** 文件夹。无需解压、改名或在电脑执行。
2. 安全弹出、拔线，在原生图书馆点一次 **koreados Full**，等待自动进入首页。完成后安装器会尝试移除自身，以后点 **koreados** 启动。

全量包以 9.1.4 为基础，含字体、拼音输入界面、书架、手机传书、云同步工具及 KindleMTP 1.1.0。离线校验安装，自动创建 book 书库。USB 组件放在 KIOS/usb 中，不改 KOReader 插件，不安装开机任务。同步默认关闭，账号和网络由用户自行配置。完整安装流程通过电脑模拟，尚未在实机验证，USB 连接可能较慢。

**已有 KIOS、旧启动入口或个人自启标记时会停止。** 个人自启设备不要覆盖。若首次安装时图书馆不识别大脚本、提示缺解压工具，或不希望自动启动，请从 [全量发布页](https://github.com/929727young/koreados/releases/tag/v9.1.4-full1) 下载以 full1-PW6.zip 结尾的文件，按下方 B 方式合并。两种安装方式选一种。校验值见同页 SHA256SUMS.txt。若安装因断电中断，先备份并检查根目录 .koreados-full-914.tmp、KIOS 和 documents/KIOS.sh，再决定如何恢复，不要盲目删除。


## 安装指南

以下 A、B 是 **标准版** 安装方法。已使用全量安装器的用户直接跳到[第一次打开](#第一次打开)。

**先确认设备。** 本预览版面向已越狱的 Kindle Paperwhite 第 12 代（PW6）。开发机固件 5.20.1，竖屏 1272 × 1696。尚未在第二台设备验证，其他机型请勿试装。设备启用密码锁时不支持启动。

- [ ] **图书馆可以运行 .sh 脚本**。只看到 KUAL 菜单不能确认支持。可查阅 [Kindle Modding 的脚本说明](https://github.com/KindleModding/kindlemodding.github.io/blob/main/content/jailbreaking/whats-next/installing-homebrew.md)。
- [ ] **已装好 Kindle 版 KOReader，能独立打开并正常退出**。尚未安装请先看 [KOReader 官方安装指南](https://github.com/koreader/koreader/wiki/Installation-on-Kindle-devices)。内置存储顶层应能找到 koreader/luajit 和 koreader/reader.lua。
- [ ] **先退出阅读器并备份**。把书库、同名 .sdr 文件夹、koreader/history.lua 以及已有的 KIOS 文件夹和 documents/KIOS.sh 复制到电脑。以下的「根目录」指打开 Kindle 内部存储后能同时看到 documents 和 koreader 的那一层。

### 选一种方式即可

| 情况 | 选择 |
| --- | --- |
| 首次安装，希望少复制文件 | [单文件安装器](https://github.com/929727young/koreados/releases/download/v9.1.4-preview1/koreados-Setup.sh) · 实验版，仅通过电脑模拟测试 |
| 想用常规安装方式，或升级旧的手动版 | [完整 ZIP](https://github.com/929727young/koreados/releases/download/v9.1.4-preview1/koreados-9.1.4-preview1-PW6.zip) · 推荐 |
| 已有个人自启版 | 保留现有安装，以上两种方式都不要直接用 |

#### A · 标准版首次安装，只复制一个文件

1. 下载 **koreados-Setup.sh**。不要在电脑上运行或编辑它，也不要改名。与电脑连接后，复制到 Kindle 的 **documents** 文件夹。确认没有变成 .sh.txt 或带有 (1) 的副本。
2. 安全弹出并拔线。回到原生图书馆，搜索 **koreados Setup**，点一次。安装期间请保持设备唤醒，不要重新接线。该脚本会在用户存储暂存 ZIP、校验并解压文件，不改开机任务。需要留出临时空间，建议复制前至少有 150 MB 可用。
3. 出现 **Installed - open koreados** 后，回到图书馆，点 **koreados** 打开。确认能正常启动后，下次接电脑时可只删除 documents/koreados-Setup.sh，保留 documents/KIOS.sh。

脚本不识别硬件代际，请自行确认 PW6。它会检查 KOReader、密码锁及已知安装路径，遇到已有 KIOS 目录、启动文件或个人自启标记会停止。安装器依赖设备上的解压和校验工具，若提示缺工具、看不到 Setup 或不支持大脚本，请改用 B。

#### B · 常规安装或旧手动版升级

1. 下载 **koreados-9.1.4-preview1-PW6.zip** 并在电脑解压。不要下载 GitHub 自动生成的 Source code，也不要直接复制仓库里的 install 目录，两者都缺少编译好的程序。
2. 将解压得到的 **KIOS** 文件夹复制到根目录，再将 **documents 里的 KIOS.sh** 放进 Kindle 已有的 **documents**。升级时先备份，再合并新版程序文件，保留原有书籍与记录。不要整体替换 documents。
3. 安全弹出并拔线，等原生图书馆刷新，搜索并点开 **koreados**。若仍显示旧名称，可找 **KIOS**。两种方式安装后的结构相同。

~~~text
Kindle 内部存储/
├── documents/
│   └── KIOS.sh                 启动入口，保留原文件名
├── KIOS/
│   ├── reader-v4/reader70.lua
│   ├── BookArt/shelf
│   └── phone/receive
├── koreader/                   原有 KOReader
│   ├── luajit
│   └── reader.lua
└── book/                       首次运行自动创建
~~~

<details>
<summary>可选 · 在电脑上校验下载文件</summary>

在下载目录打开 PowerShell，只执行所选文件对应的一行。比对输出与 [安装器校验值](https://github.com/929727young/koreados/releases/download/v9.1.4-preview1/koreados-Setup.sha256) 或 [ZIP 校验值](https://github.com/929727young/koreados/releases/download/v9.1.4-preview1/SHA256SUMS.txt)。不一致时请重新下载。

~~~powershell
Get-FileHash .\koreados-Setup.sh -Algorithm SHA256
Get-FileHash .\koreados-9.1.4-preview1-PW6.zip -Algorithm SHA256
~~~

</details>

### 第一次打开

1. **试读**。空书库可先把 [注释体验册 EPUB](https://github.com/929727young/koreados/releases/download/v9.1.4-preview1/koreados-sample.epub) 放入 book，进入「图书馆」打开。翻几页再退出，点首页封面检查能否续读。
2. **手机传书**。手机与 Kindle 连到同一可信网络，打开「图书馆 → 手机传书」并扫码。链接免密码，持有者可管理书库，传完请点「结束传书」。不需要 KindleMTP。
3. **返回原生系统**。在 koreados 首页点顶部状态栏，长按「返回 Kindle」。使用原生 USB 传书前先退出 koreados。

### 常见问题与卸载

| 现象 | 处理 |
| --- | --- |
| 图书馆没有入口 | 清除筛选，检查 .sh 后缀和脚本启动支持。避免 documents/documents/KIOS.sh 或 KIOS/KIOS 两层目录。 |
| KOReader required 或点开就退出 | 先确认 KOReader 能独立启动并退出，再检查设备竖屏、目录、密码锁及文件完整性。 |
| Existing install | 安装器未覆盖已有文件。旧手动版升级用 B，自启设备不要覆盖。 |
| Bad checksum 或 Incomplete setup file | 下载不完整或文件被修改。重新下载、校验，或改用 B。 |
| Copy KIOS.sh from ZIP | 目录已放好但启动入口未写入。先检查原文件，再从同版 ZIP 单独复制 documents/KIOS.sh。 |
| 桌面里 USB 不可用 | 先退回原生系统传书，或改用手机扫码。标准版桌面内 USB 需要另装兼容的 KindleMTP，全量版已附。 |

**卸载手动版**。先退出并备份整个 KIOS 及书库。只移除根目录的 KIOS、documents/KIOS.sh 和可选的 documents/koreados-Setup.sh。保留 book、documents、koreader 和书旁 .sdr。卸载不会撤销书籍移动或还原 KOReader 历史。更多细节见 [完整手册](install/KIOS/README.txt)。

## 依赖与致谢

感谢 [KOReader](https://github.com/koreader/koreader)、[koreader-base](https://github.com/koreader/koreader-base) 和 [CREngine](https://github.com/koreader/crengine) 提供阅读运行环境。全量版已附、标准版可另装 [KindleMTP](https://github.com/danihrndzld/kindlemtp.koplugin)。安装包使用 [霞鹜文楷](https://github.com/lxgw/LxgwWenKai)、[Go](https://go.dev/) 和 [Certifi](https://github.com/certifi/python-certifi) 根证书。详见 [第三方来源、使用位置和许可](THIRD_PARTY.md)。


## 版本选择

首次希望一步安装选 **Full 1**，常规升级选 **9.1.4 标准版**。所有版本均为 PW6 手动启动预览版。手动安装请从对应的 Release 下载以 `-PW6.zip` 结尾的安装包和 `SHA256SUMS.txt`，无需逐级安装。

| 版本与下载 | 主要功能 | 适合谁 |
| --- | --- | --- |
| [9.1.4 Full 1](https://github.com/929727young/koreados/releases/tag/v9.1.4-full1) | 内含独立 USB 组件、自动校验和首次启动 | 已完成 Vera 越狱及 KOReader 安装的 PW6 新用户 |
| [9.1.4 · 标准版](https://github.com/929727young/koreados/releases/tag/v9.1.4-preview1) | 内存面板、阅读缓存清理，沿用旧数据目录 | 首次体验、从旧手动版升级 |
| [9.1 · 历史版](https://github.com/929727young/koreados/releases/tag/v9.1-preview1) | 手机网页批量整理、回收还原、摘录封面匹配 | 对比手机传书和文件管理 |
| [9.0 · 历史版](https://github.com/929727young/koreados/releases/tag/v9.0-preview1) | 按书阅读日历、离线筛选、跳转后返回原文 | 回看早期书库和阅读交互 |
| [8.4 · 历史版](https://github.com/929727young/koreados/releases/tag/v8.4-preview1) | 最近五本封面、每日时长和七日趋势 | 回看极简首页 |

**一次只安装一个版本。** 历史安装包保留 KIOS 名称与原校验值。各版共用 KIOS 和 documents/KIOS.sh。升级前备份 KIOS、书库、随书 .sdr 和 koreader/history.lua，旧手动版可原位合并新版。回退请恢复相应的完整备份，不要直接用旧包覆盖新版。个人自启设备请勿直接套用。

历史标签保存从原始发行包提取的脚本、说明和校验值，缺少当时的 Go 源码、编译产物和字体。对应 Release 的 PW6 安装包包含运行所需的工具和字体。当前 main 分支维护 9.1.4 预览版工程。

## 名称与版本

原 KIOS 公开版现更名为 koreados。安装目录仍叫 KIOS，启动脚本仍是 documents/KIOS.sh。旧版用户请原位合并，保留书库和阅读记录。本次沿用 9.1.4-preview1，不含个人设备的自启和 USB 实验功能。手机传书协议继续使用 X-KIOS 请求头。

## 本地构建

在本目录执行 python build.py 和 python smoke.py。需要 Python 3.10+ 和 Go 1.24+，测试脚本使用 Windows、Git Bash 和 texluajit。

files.txt 是发行文件白名单。build.py 另行交叉编译 src/shelf、src/cloud 和 src/phone 三个 Linux ARMv7 工具。请勿直接复制 install 目录，里面没有编译产物。校验和用于检查传输完整性。

测试使用模拟服务。公开推广前应在另一台符合条件的设备上核验脚本可见性、空书库、中文字体、EPUB、锁屏恢复、返回原生和卸载。请勿将开发机备份、日志、账号配置或自动启动脚本加入发布包。

单文件安装器使用已发布的原始 9.1.4 ZIP。将该包置于上一级 release/koreados-9.1.4-preview1，运行 python make_setup.py 和 python test_setup.py。生成脚本固定核验发行包哈希。

全量版构建需将原始标准版 ZIP 放到上述目录，执行 python make_full.py。工具从 KindleMTP 官方版本下载插件和源码，核对固定哈希后生成单文件安装器与全量 ZIP。执行 python test_full.py 检查安装和回退，设置环境变量 KOREADOS_TEST_FULL=1 后运行 python smoke.py 可测试全量版。

## 9.1.4 回归与发布

执行 python sample.py 可生成原创注释体验册。使用 texluajit preview84.lua home.svg calendar.svg search.svg excerpts.svg folder.svg detail.svg 生成六张示例界面。Kindle 预览图按 1272 × 1696 渲染。phone 和 manager 是手机传书测试页面截图，使用模拟书库，仅供参考。

v90-test.lua 覆盖图书馆筛选、卷号识别、旧统计迁移与日历。journey90.lua 从实际 reader70.lua 入口模拟触控，覆盖图书馆、键盘、开书、章节剩余页数、跳转、睡眠、从日历续读和退出。两者都由 smoke.py 在临时目录中调用，切勿在有个人数据的运行目录中直接执行。

Go 测试在 src/phone 和 src/shelf 下运行 go test ./...。云服务只随包交叉编译，不在测试中访问用户的云盘。

covers-test.lua 验证同名书封面、缩放缓存和缺图回退。phone-test.lua 和 smoke.py 在临时目录中测试文件管理、旁注、划线、统计、批量回收与恢复。手机传书的局域网服务只允许 book 和 documents 内受支持的文件。书籍修改经当前 koreados 前台执行，网页无永久清空入口。

本地网页联调使用 Python、Node.js、playwright-core、Chrome 和 texluajit。在 Node 可找到 playwright-core 时运行 python webcheck.py 临时预览目录。测试只连回环地址，使用临时书库，检查上传、下载、中文改名、移动、批量回收与磁盘记录。可用 CHROME_PATH 指定本地 Chrome。
