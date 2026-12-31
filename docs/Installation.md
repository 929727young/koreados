# KOReadOS 安装与维护

[项目首页](../README.md) · [首次安装](#通用安装器) · [常见问题](#常见问题与排查) · [升级与卸载](#升级回退与卸载)

## 通用安装器

**首次安装 · 测试中**　适用于 Kindle Voyage（KV）、KPW3、KPW4、KPW5 / SE、Basic 4 / 5 和 PW6。安装器只在本机读取设备编号前六位，对照已安装 KOReader 的设备定义识别机型，不记录或上传设备编号。

1. 确认已越狱，原生图书馆可运行 .sh，对应固件的 KOReader 能正常启动和退出，已关闭设备密码锁。先备份书库、随书 .sdr、阅读记录和已有 KIOS。已有安装或开机自启请勿使用首次安装器。
2. 下载 [KOReadOS-Install.sh](https://github.com/929727young/koreados/releases/download/v9.3.4-universal01/KOReadOS-Install.sh)，对照 [SHA256SUMS.txt](https://github.com/929727young/koreados/releases/download/v9.3.4-universal01/SHA256SUMS.txt) 核验。Windows 可运行 `Get-FileHash .\KOReadOS-Install.sh -Algorithm SHA256`。不要解压、改名或编辑脚本。
3. 把这一个文件复制到 Kindle 的 documents 文件夹。复制后至少留 150 MiB 可用空间。安全弹出、拔线，在原生图书馆点 **KOReadOS Install (Testing)**，保持唤醒。
4. 安装器检查机型、内核、空间、依赖与文件校验值。PW6 使用原 Full 1，其他列出的机型使用多机型 03。成功后安装脚本自行移除并尝试打开桌面，下次从图书馆点 koreados 或「KOReadOS 测试中」。

**安装异常**　若显示 Unknown model or KOReader，请先核实 KOReader 版本与机型，勿强制绕过检查。Existing install 表示保留原有安装。缺工具、脚本不显示时，可按下方机型改用 ZIP。若启动入口写入失败，脚本会尝试撤回本次新建的 KIOS。突然断电、强制终止和首次运行异常不在自动回滚范围内。遇到残留 .koreados-universal-01.tmp 或 KIOS/.installing，先将相关目录备份到电脑再排查。

## 分机型备用方案

- **PW6（Paperwhite 第 12 代）**　使用 [9.3.4 Full 1](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1)，继续阅读下方 PW6 安装前准备。
- **KV、KPW3、KPW4、KPW5 / SE、Basic 4 / 5（测试中）**　下载[多机型测试版 03](https://github.com/929727young/koreados/releases/tag/v9.3.4-universal01)，按下一节手动安装。以上机型均待真机验证。
- 其他机型请暂缓安装。型号不明时请先在原生设置中核对设备信息，或查看 KOReader 识别的型号。

## 多机型测试版 03 手动安装（测试中）

1. 确认越狱环境可从原生图书馆启动 .sh，已关闭设备密码锁，匹配机型和固件的 [KOReader](https://github.com/koreader/koreader/wiki/Installation-on-Kindle-devices) 能在竖屏正常启动和退出。有开机自启的设备请勿试装。
2. 备份电子书、随书 .sdr、KOReader 历史和原有 KIOS 文件。若已装其他版本，先将 KIOS 文件夹与 documents/KIOS.sh 移到电脑保存，不要覆盖混装。
3. 在电脑下载 [测试 ZIP](https://github.com/929727young/koreados/releases/download/v9.3.4-universal01/KOReadOS-9.3.4-multi-testing03.zip) 和 [SHA256 校验文件](https://github.com/929727young/koreados/releases/download/v9.3.4-universal01/KOReadOS-9.3.4-multi-testing03.zip.sha256)。在下载目录运行下方命令，将结果与校验文件首列对照，一致后再解压。不要使用 GitHub 自动生成的 Source code 压缩包。
4. 将 KIOS 文件夹复制到 Kindle 根目录，将 KIOS.sh 单独复制到现有 documents 文件夹。保留原有 documents 和 koreader，向 book 文件夹放一本小 EPUB 测试。

```powershell
Get-FileHash .\KOReadOS-9.3.4-multi-testing03.zip -Algorithm SHA256
```

```text
Kindle 根目录
├── KIOS/
│   ├── BookArt/
│   └── reader-v4/
├── documents/
│   └── KIOS.sh
├── koreader/
└── book/
    └── 测试.epub
```

安全弹出并拔线，在原生图书馆点「KOReadOS 测试中」。先试开书、翻页和退出后续读。**运行期间不要接电脑。** 需要 USB 时，从控制中心长按「返回 Kindle」，确认原生首页可操作后再插线。Linux 低于 3.2 或内核版本未知时禁用网页传书与云同步。

若启动失败，请勿尝试下方的 PW6 脚本。按[测试版回退说明](../experimental/README.md#首测与回退)恢复备份。反馈时附机型、固件、KOReader 版本及脱敏后的日志片段。

---

**从这里开始仅介绍 PW6 版。**

## 安装前准备

**先确认机型。** 下方全量安装脚本仅面向已越狱的 **Kindle Paperwhite 第 12 代（PW6）**，开发机固件 `5.20.1`，竖屏分辨率 `1272 × 1696`。安装脚本**不会**自动识别硬件代际，也尚未在第二台实机完成验证，其他机型请勿试装。

### 1. 必备条件自查清单

开始复制任何文件前，请逐项确认：

- [ ] **已完成 Vera 越狱并安装 Hotfix（默认自带原生图书馆 `.sh` 脚本启动）**。只要按 Vera 完整教程刷完配套的 Universal Hotfix（内含 `sh_integration`），无需再装额外插件即可直接点开 `documents/` 中的 `.sh` 脚本；若此前忘了跑 Hotfix、系统小更新后未重跑，或用的是旧版越狱（仅含 KUAL 菜单），请先确认已安装/升级带 `sh_integration` 的 Hotfix，详情可参考 [Kindle Modding 脚本说明](https://github.com/KindleModding/kindlemodding.github.io/blob/main/content/jailbreaking/whats-next/installing-homebrew.md)。
- [ ] **已装好 Kindle 版 KOReader，且能独立启动并正常退出**。连接电脑后，在 Kindle 根目录应能直接看到 `koreader/luajit`、`koreader/reader.lua` 与 `koreader/koreader.sh`（不要多套一层 `koreader/koreader/`）。尚未安装请先看 [KOReader 官方 Kindle 安装指南](https://github.com/koreader/koreader/wiki/Installation-on-Kindle-devices)。
- [ ] **关闭设备密码锁**。进入 Kindle 原生「设置 → 设备选项 → 设备密码」，确认已关闭。开启密码锁时，安装器和启动器都会拒绝运行。
- [ ] **退出当前阅读器并保持竖屏**。确认已从 KOReader 或旧版 KOReadOS 退回原生 Kindle 界面，避免残留运行锁。
- [ ] **预留至少 150 MB 可用空间**。单文件安装器需在 Kindle 内部存储暂存、解压并逐文件校验，空间不足会导致解压失败。
- [ ] **备份原有书库与记录**。先把以下路径复制到电脑保存：`book/`、`documents/` 内原有电子书、各书籍旁同名 `*.sdr/` 文件夹、`koreader/history.lua`，以及（若曾安装过）原有的 `KIOS/` 和 `documents/KIOS.sh`。

### 2. 认识「根目录」与电脑连线方式（PW6 MTP）

PW6 使用 **MTP 媒体传输协议**（不同于旧款 Kindle 的 U 盘模式）：

- **Windows**：使用**支持数据传输的 USB-C 数据线**（勿用纯充电线）连接电脑，在「此电脑」中依次打开 `Kindle Paperwhite → 内部存储 (Internal Storage)`。能同时看到 `documents` 和 `koreader` 的这一层，就是下文所说的 **「根目录」**。
- **macOS**：访达（Finder）原生不直接挂载 MTP 设备，需借助 OpenMTP、Android File Transfer 或其他兼容的 MTP 工具访问 Kindle 内部存储。

> **安装前 4 条避坑提示**
> 1. **不要下载 GitHub 源码包**：请从 Release 页下载明确命名的 `.sh` 或 `-PW6.zip`。GitHub 页面底部的 `Source code (zip/tar.gz)` 与本仓库的 `install/` 目录均缺少交叉编译好的 ARMv7 工具，复制过去无法启动。
> 2. **不要在电脑运行、编辑或改名 `.sh`**：下载后不要双击，不要用记事本打开再保存（改动换行符或字节会触发校验失败），也不要修改文件名——特别留意浏览器重复下载时自动加上的 `(1)` 或系统补上的 `.sh.txt`。
> 3. **切勿整体替换 `documents` 文件夹**：手动解压安装或升级时，只把 `KIOS.sh` 放入 Kindle 已有的 `documents/`（或选择「合并」），避免覆盖原有书籍、词典与其他脚本。
> 4. **传完等结束再拔线**：确认电脑传输进度条完全结束后再安全退出/拔线，拔线后稍等几秒让原生图书馆刷新列表。

### 3. 选择一种安装方式

所有方式最终都会安装到相同的 `KIOS/` 和 `documents/KIOS.sh` 目录结构，**只需选一种执行**。

| 你的情况 | 推荐文件与方式 | 说明 |
| --- | --- | --- |
| **首次安装**，希望一步到位且自带桌面内 USB 传书 | [koreados-Full.sh](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-Full.sh)（**9.3.4 Full 1 单文件**） | **首选**。只需复制 1 个文件，离线校验 50 个文件并自动首次启动；内置独立 `KindleMTP 1.1.0`，不改 KOReader 插件。 |
| **首次安装全量版**，但图书馆不显示大脚本 / 缺解压工具 / 想手动放文件 | [koreados-9.3.4-full1-PW6.zip](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-9.3.4-full1-PW6.zip)（**9.3.4 Full 1 全量 ZIP**） | 电脑解压后手动复制合并，包含与 `koreados-Full.sh` 完全一致的 50 个文件。 |
| **已有旧手动版（KIOS 8.x / 9.1.4）想升级**，或只需要不含 USB 插件的标准版 | [koreados-9.3.4-PW6.zip](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-9.3.4-PW6.zip)（标准版 ZIP，亦可用上方全量 ZIP 原位升级） | 先备份，再原位合并覆盖同名程序文件，保留原有书库与统计记录。 |
| **已有个人自启版**（存在 `PW6Lab/AUTO_HOME.txt` 等开机任务） | **保留现有安装，以上方式均不要直接覆盖** | 单文件安装器检测到 `PW6Lab/AUTO_HOME.txt` 会自动中止；请勿手动强行覆盖。 |

> **Full 1 全量版与标准版的区别**：两者主体均为 **9.3.4**（现代状态栏与统一圆角控件、全局滑动与 55° 斜滑优化、新版 EPUB 菜单与滚轮快滑目录、首页隐藏漫画、EPUB 取消划线与摘录回看原文不污染进度、纯内存智能双页预读、自动+手动兜底 USB 传书，均不含内核 zRAM 写入或开机任务，云同步默认关闭）。区别仅在于 Full 1 额外将原版 [KindleMTP v1.1.0](https://github.com/danihrndzld/kindlemtp.koplugin/releases/tag/v1.1.0) 独立封装在 `KIOS/usb/` 中，无需用户自行安装 KOReader 插件即可使用桌面内 USB；标准版则依赖用户自行安装兼容的 KindleMTP 插件（手机扫码传书在两版中均已内置）。

---

## 全量安装 · 9.3.4 Full 1

适用于已完成 Vera 越狱（含 Hotfix）并装好 Kindle 版 KOReader、且尚未安装过 KIOS / KOReadOS 的 **PW6** 设备。发布页、更新亮点与校验清单见 [v9.3.4-full1](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1)。

> **9.3.4 相比 9.1.4 的核心升级（公开手动版）**：
> - **现代 UI 与跟手交互**：手机风顶部状态栏 + 统一圆角卡片、7 磁贴控制中心；PW6 300ppi 全局滑动/斜滑（最高 55°）翻页优化；精简非必要过渡动画，墨水屏响应更干脆。
> - **新版 EPUB 菜单与滚轮目录**：点正文中间呼出全新顶部文字栏与底部书名/章节/剩余页数/今日统计；目录支持上下滚轮快滑与右侧快速定位；界面字体优先使用系统 Noto Sans CJK SC，缺失回退霞鹜文楷。
> - **阅读细节打磨**：首页「最近阅读」自动隐藏漫画不挤占名额（阅读日历仍完整保留）；EPUB 点已有划线可「取消划线」（带笔记二次确认）；从「摘录整理」跳回原文采用纯预览模式，不污染本地进度 / `.sdr` / Legado，底部提供「返回进度」与「从此处读」。
> - **纯内存智能双页预读 + 稳健 USB**：可用内存 ≥ 384 MiB 时自动预绘下两页（零内核 zRAM 修改）；插线自动检测 + 首页定时防漏报巡检 + 控制中心「USB 传书」手动补检。

### 方式 1（推荐）· 单文件离线安装 `koreados-Full.sh`

1. **下载安装包**
   下载 [koreados-Full.sh](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-Full.sh)（约 26.9 MB）。建议先对照下方「下载校验」核对 SHA-256，确认文件下载完整且未被改名。
2. **复制到 Kindle 的 `documents/` 目录**
   数据线连接电脑，打开 Kindle 根目录下的 **`documents`** 文件夹，将 `koreados-Full.sh` 原样粘贴进去。确认最终路径是：
   ```text
   Kindle 内部存储/documents/koreados-Full.sh
   ```
   确认没有放进子目录，也没有变成 `koreados-Full (1).sh` 或 `koreados-Full.sh.txt`。
3. **安全拔线并在图书馆点击安装**
   等传输完成后安全弹出/拔线，回到 Kindle 原生图书馆，等待几秒刷新列表。如果看不到入口，请先清除图书馆筛选条件（切换到「全部」或「已下载」，不要只筛选「书籍」），搜索并轻点一次 **`koreados Full`**。
4. **等待自动校验并首次进入**
   点击后**保持设备唤醒，不要重新插线或长按电源键**。屏幕上方会陆续显示：
   - `koreados: Checking full package...`（正在本地离线解码，并逐个核对全部 50 个文件的 SHA-256，过程通常需要数秒至数十秒）
   - 自动创建根目录 `book/` 书库（已有 `book/` 目录时会保留其中的原有书籍），并将文件安装到 `KIOS/` 与 `documents/KIOS.sh`
   - `koreados: Installed - opening koreados`（安装成功并直接拉起 KOReadOS 首页）
5. **确认后续启动入口**
   安装成功后，安装器会在复核自身哈希无误后自动移除 `documents/koreados-Full.sh`。以后每次打开，只需在原生图书馆点击 **`koreados`**（对应文件 `documents/KIOS.sh`）。

> **说明**：全量版安装、校验与失败回滚流程已通过电脑隔离模拟与全套回归测试，尚未在第二台实机验证；桌面内首次启用 USB 连接可能较慢，如漏报插线可在控制中心点一次「USB 传书」。遇到已有 `KIOS/`、`documents/KIOS.sh` 或 `PW6Lab/AUTO_HOME.txt` 时，脚本会提示 `Existing install - no changes` 并安全退出，不会修改任何原有文件。

### 方式 2（备用 / 升级旧手动版）· 手动解压合并 `koreados-9.3.4-full1-PW6.zip`

若原生图书馆不显示 ~27 MB 的大脚本、运行提示缺少系统工具（`Missing tool` / `Missing decoder` / `Extraction failed`）、不希望安装后自动启动，或要从旧手动版（如 9.1.4）原位升级到 9.3.4 全量版，请改用全量 ZIP：

1. 从 [v9.3.4-full1 发布页](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1) 下载 [koreados-9.3.4-full1-PW6.zip](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-9.3.4-full1-PW6.zip)（约 19.9 MB）。
2. 在电脑上解压该 ZIP，打开解压目录，应能看到 **`KIOS`** 和 **`documents`** 两个文件夹（其中 `documents` 内仅含 `KIOS.sh`）。
3. 数据线连接 Kindle，打开内部存储根目录（能同时看到 `documents` 和 `koreader` 的那一层）：
   - 将解压得到的 **`KIOS`** 文件夹复制到根目录。若旧版升级弹出覆盖提示，选择**合并并替换同名程序文件**（不会删除你的 `reading84.json` 统计数据）。
   - 打开解压目录里的 `documents` 文件夹，**只把里面的 `KIOS.sh`** 复制到 Kindle 已有的 `documents/` 文件夹内。**切勿用整个 `documents` 文件夹替换 Kindle 原有的 `documents`。**
4. 若根目录还没有 `book` 文件夹，可顺手新建一个 `book` 文件夹（不建也会在首次启动 KOReadOS 时自动创建）。
5. 安全弹出并拔线，等原生图书馆刷新后，搜索并点击 **`koreados`** 启动（旧版缓存下可能仍显示为 **`KIOS`**）。

---

## 安装指南

如果你已自行在 KOReader 中装好 KindleMTP 插件（或不需要桌面内 USB），也可以直接使用不含 `KIOS/usb/` 的 **标准版 ZIP**（推荐最新 [koreados-9.3.4-PW6.zip](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-9.3.4-PW6.zip)，历史 9.1.4 见 [v9.1.4-preview1](https://github.com/929727young/koreados/releases/tag/v9.1.4-preview1)）。已完成全量安装的用户可直接跳到 [第一次打开](#第一次打开)。

### A · 历史 9.1.4 标准版单文件安装（`koreados-Setup.sh`）

> 实验版，仅对应历史 `v9.1.4-preview1`；新装建议优先使用上方 **9.3.4 Full 1**。遇到已有 `KIOS/`、`documents/KIOS.sh` 或 `PW6Lab/AUTO_HOME.txt` 时会中止且不做任何更改。

1. 下载 [koreados-Setup.sh](https://github.com/929727young/koreados/releases/download/v9.1.4-preview1/koreados-Setup.sh)，**不要在电脑运行、编辑或改名**。
2. 连接电脑，将 `koreados-Setup.sh` 原样复制到 Kindle 的 **`documents/`** 文件夹下（确认未变成 `.sh.txt` 或带 `(1)` 的副本），确保可用空间 ≥ 150 MB。
3. 安全弹出并拔线。回到原生图书馆，清除筛选后搜索并点击一次 **`koreados Setup`**。安装期间保持设备唤醒，不要重新插线。
4. 屏幕出现 **`koreados: Installed - open koreados`** 后，返回原生图书馆点击 **`koreados`** 启动。
5. 确认能正常打开并退出后，下次连接电脑时**只删除 `documents/koreados-Setup.sh`**，务必保留 `documents/KIOS.sh`。

若提示缺少工具、图书馆看不到 `koreados Setup` 或不支持大脚本，请改用下方 B 方式。

### B · 标准版手动安装或旧手动版升级（`koreados-9.3.4-PW6.zip`）

1. **先备份（升级必做）**：先退出正在运行的 KOReadOS，连电脑备份整个 `KIOS/`、`book/`、随书 `*.sdr/`、`koreader/history.lua` 及 `documents/KIOS.sh`。
2. **下载并解压**：下载 [koreados-9.3.4-PW6.zip](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-9.3.4-PW6.zip)（如想附带独立 KindleMTP，可下 `koreados-9.3.4-full1-PW6.zip`）并在电脑解压，应能看到 `KIOS` 和 `documents` 两个文件夹。
3. **分别复制/合并**：
   - 将解压出的 **`KIOS`** 文件夹复制到 Kindle 根目录（升级时选择**合并并覆盖同名程序文件**，切勿先删旧 `KIOS/`，否则会丢失 `KIOS/reader-v4/reading84.json` 与独立摘录数据）。
   - 将解压目录里 **`documents/KIOS.sh`** 单独复制到 Kindle 已有的 `documents/` 中，**不要整体替换 `documents/`**。
4. **拔线启动**：安全弹出并拔线，等原生图书馆刷新后，搜索并点击 **`koreados`**（若显示旧标题，请搜 **`KIOS`**）。

### 目录结构自查

无论使用哪一种方式，安装完成后 Kindle 根目录结构应如下：

```text
Kindle 内部存储（根目录）/
├── documents/
│   └── KIOS.sh                          ← 启动入口（保留原文件名，切勿放入子目录）
├── KIOS/
│   ├── BookArt/shelf                    ← 书架与索引程序
│   ├── fonts/LXGWWenKai-Regular.ttf     ← 霞鹜文楷字体
│   ├── phone/receive                    ← 手机扫码传书服务
│   ├── reader-v4/reader70.lua           ← 阅读与桌面主入口
│   ├── usb/                             ← 仅 Full 1 全量版包含（独立 KindleMTP 1.1.0）
│   │   └── kindlemtp.koplugin/
│   └── README.txt                       ← 随包完整使用手册
├── koreader/                            ← 原有 Kindle 版 KOReader（安装包不会改动它）
│   ├── luajit
│   ├── reader.lua
│   └── koreader.sh
└── book/                                ← EPUB 书库（Full 1 安装时或首次启动时自动创建）
```

> **最常见的三种目录错误（请对照排除）**：
> - `documents/documents/KIOS.sh`（多套了一层 `documents`）
> - `KIOS/KIOS/reader-v4/...`（多套了一层 `KIOS`）
> - `koreader/koreader/luajit`（KOReader 本身多套了一层目录）

<details>
<summary>可选 · 在电脑上核对下载文件 SHA-256 校验值（Windows / macOS / Linux）</summary>

在存放下载文件的目录中打开终端，运行所选文件对应的一行命令，核对输出的 64 位十六进制摘要（不区分大小写）。如与下方官方摘要不一致，请删除并重新下载。

**Windows PowerShell：**

```powershell
# 9.3.4 Full 1（最新推荐）
Get-FileHash .\koreados-Full.sh -Algorithm SHA256
Get-FileHash .\koreados-9.3.4-full1-PW6.zip -Algorithm SHA256
Get-FileHash .\koreados-9.3.4-PW6.zip -Algorithm SHA256
```

**macOS / Linux 终端：**

```bash
# 9.3.4 Full 1（最新推荐）
shasum -a 256 koreados-Full.sh koreados-9.3.4-full1-PW6.zip koreados-9.3.4-PW6.zip
```

**各版文件的 SHA-256 校验值**

| 文件 | SHA-256 | 校验清单 |
| --- | --- | --- |
| `koreados-Full.sh`（9.3.4 Full 1） | `6ce17c6eb8e3974feeef2d33cb79b2b8d9f6b88a8dc48cf392e6b0d7bdacc7d8` | [9.3.4 SHA256SUMS.txt](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/SHA256SUMS.txt) |
| `koreados-9.3.4-full1-PW6.zip` | `905867f7e0df23e566380f5ead5fa210eaa71f3dd447af4ebbd8c8365f5b846a` | [9.3.4 SHA256SUMS.txt](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/SHA256SUMS.txt) |
| `koreados-9.3.4-PW6.zip` | `9c732138814518653a1e4c14db28ea485d56ff0704b830e31393a6dc8a339c3b` | [9.3.4 SHA256SUMS.txt](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/SHA256SUMS.txt) |
| `koreados-Full.sh`（历史 9.1.4 Full 1） | `b2204b0e747a055a8c80f8b8c6264e270f38362a1cd48db7d235d7b10a27d337` | [9.1.4 SHA256SUMS.txt](https://github.com/929727young/koreados/releases/download/v9.1.4-full1/SHA256SUMS.txt) |
| `koreados-9.1.4-full1-PW6.zip` | `924465a790c5874282be45b8a85f2f754d2133ee4b05ed89422694c719f1d77e` | [9.1.4 SHA256SUMS.txt](https://github.com/929727young/koreados/releases/download/v9.1.4-full1/SHA256SUMS.txt) |

</details>

---

## 第一次打开

进入 KOReadOS 首页后，建议按下面 4 步做一次快速验收：

1. **放书与试读**
   如果书库为空，可先下载 [注释体验册 EPUB](https://github.com/929727young/koreados/releases/download/v9.1.4-preview1/koreados-sample.epub) 放入 `book/`，进入底部「图书馆」打开试读（可轻点正文脚注标记测试弹窗预览）。翻几页退出到首页，检查首页封面能否正常续读。
   日常放书建议：**EPUB 放在 `book/` 下**，**漫画（MOBI / CBZ）放在 `documents/漫画/` 下**。
2. **体验手机扫码传书**
   让手机与 Kindle 连入同一可信 Wi-Fi（或让 Kindle 连接手机热点），在「图书馆 → 手机传书」打开二维码，用手机扫码即可免密码上传、下载、新建文件夹、移动和从回收站还原书籍。传完请务必在 Kindle 点击 **「结束传书」**。手机传书不依赖 KindleMTP。
3. **传书与 USB 切换**
   - **Full 1 全量版**已内置独立 `KindleMTP 1.1.0`，桌面内接数据线可直接使用 USB 传书（首次响应可能偏慢）。
   - **标准版**如需桌面内 USB，需另装兼容的 KindleMTP 插件；若未安装或遇到桌面内 USB 较慢，先退回原生 Kindle 再连电脑即可使用原生 MTP。
4. **安全返回 Kindle 原生系统**
   在 KOReadOS 首页轻点屏幕**最上方状态栏**展开控制中心，**长按最右侧「返回 Kindle」**即可干净退出。使用原生 USB 传书前请先退出 KOReadOS。

---

## 常见问题与排查

### 1. 屏幕报错提示速查

安装器与启动器遇到异常时会在墨水屏上方输出 `koreados: ...` 提示。可按实际提示逐条排查：

| 屏幕提示 / 现象 | 原因 | 解决方法 |
| --- | --- | --- |
| 图书馆看不到 `koreados Full` / `koreados Setup` / `koreados` | 图书馆开了筛选、文件名后缀错误、目录套娃、缺少 `.sh` 启动支持，或原生索引忽略大脚本 | ① 在原生图书馆取消「仅看书籍」等筛选并搜 `koreados` 或 `KIOS`；② 检查文件是否在 `documents/` 一级目录且后缀是 `.sh`（不是 `.sh.txt`）；③ 确认原生图书馆支持脚本启动；④ 若是单文件大脚本未显示，改用对应的 `-PW6.zip` 手动合并。 |
| `Keep original setup filename` | 安装脚本被改名或未放在 `documents/` 一级目录 | 恢复为原文件名 `documents/koreados-Full.sh`（或 `documents/koreados-Setup.sh`），去掉 `(1)` 或 `.txt`。 |
| `KOReader required` | 根目录未找到完整可用的 KOReader（缺少 `koreader/luajit`、`koreader/reader.lua` 或 `koreader/koreader.sh`） | 先安装 Kindle 版 KOReader 并确保能独立打开与退出，确认根目录没有套成 `koreader/koreader/`。 |
| `Device passcode not supported` | Kindle 开启了设备密码锁 | 到原生 Kindle「设置 → 设备选项 → 设备密码」关闭密码锁后再试。 |
| `Exit reader first` 或 `Reader busy or locked` | 阅读器仍在运行，或上次异常退出留下了运行锁 `/var/tmp/pw6lab-reader.lock` | 先退出当前阅读器；如确已回到原生桌面仍提示，正常重启一次 Kindle 即可清掉内存临时锁。 |
| `Existing install - no changes` | 检测到已有 `KIOS/`、`documents/KIOS.sh` 或 `PW6Lab/AUTO_HOME.txt` | 单文件安装器为保护数据不会覆盖已有安装。旧手动版升级请改用 `-PW6.zip` 原位合并；个人自启设备请勿覆盖。 |
| `Check book directory` | 根目录已存在名为 `book` 的普通文件或符号链接（不是文件夹） | 连电脑重命名或移走该 `book` 文件后重试。 |
| `Missing tool - use Full ZIP` / `Missing decoder - use Full ZIP`（或 `... - use ZIP`） | 设备系统缺少 `unzip`、`sha256sum`、`base64`/`openssl` 等命令行工具 | 无需折腾系统工具，直接下载同版本的 `-PW6.zip` 在电脑解压后手动合并。 |
| `Check existing setup folder` | 上次全量安装中途意外中断，根目录残留了 `.koreados-full-934.tmp`（或旧版 `.koreados-full-914.tmp`） | 先按下方「安装中断恢复」检查并备份，确认状态清理后再试。 |
| `Incomplete package` / `Incomplete setup file` / `Bad checksum - download again` / `Incomplete extraction` | 下载不完整、文件在电脑被编辑器改过、MTP 传输中断或剩余空间不足 | 在电脑重新下载并核对 SHA-256，确认 Kindle 可用空间 ≥ 150 MB 后重新复制，或改用 `-PW6.zip`。 |
| `Extraction failed - use Full ZIP` / `Check file permissions` | 解压失败（常见于空间不足或权限异常） | 清理空间至 150 MB 以上，或直接改用 `-PW6.zip` 手动合并。 |
| `Cannot install application` / `Cannot install launcher` / `Copy KIOS.sh from ZIP` | 安装最后一步移动文件失败 | 连电脑核查根目录 `KIOS/` 与 `documents/KIOS.sh`；若 `KIOS/` 完整而缺启动脚本，从同版 `-PW6.zip` 单独复制 `documents/KIOS.sh`。 |
| `Copy the complete KIOS folder` | 手动复制遗漏了文件、下载成了 GitHub 源码包，或套成了 `KIOS/KIOS/` | 从 Release 下载正式 `-PW6.zip`，完整解压并核对目录结构后重新合并 `KIOS/`。 |
| 点开 `koreados` 立即退回原生系统，或卡住约 30 秒后退回 | KOReader 自身异常、处于横屏、文件缺失，或启动超时保护触发 | 先独立打开并退出一次 KOReader；确认竖屏与密码锁关闭；查看 `KIOS/reader-v4/reader.log` 定位原因（对外反馈前请打码书名、路径和局域网信息）。 |
| 桌面内 USB 不可用或连接很慢 | 标准版未装 KindleMTP，或全量版内置 MTP 握手较慢 | 先从顶部状态栏长按「返回 Kindle」后用原生 USB 传书，或改用「图书馆 → 手机传书」扫码传书。 |

### 2. 全量安装因断电或强退中断怎么办？

`koreados-Full.sh` 会先在根目录 `.koreados-full-934.tmp/`（9.1.4 旧版为 `.koreados-full-914.tmp/`）解压校验，移动时会在 `KIOS/` 内写入临时标记 `.full-installing`，并在异常退出时自动尝试回滚。若在安装中途遭遇彻底断电或强制重启，请连电脑**先备份**，再按现场文件状态对应处理，**不要盲目删除整个 `documents/` 或 `book/`**：

1. **只有 `.koreados-full-934.tmp/`，没有 `KIOS/` 和 `documents/KIOS.sh`**
   说明尚未开始写入正式目录。直接删除 `.koreados-full-934.tmp/`，确认剩余空间 ≥ 150 MB 后重新运行 `koreados-Full.sh` 或改用 `Full ZIP`。
2. **存在 `KIOS/.full-installing`，且没有 `documents/KIOS.sh`**
   说明在移动 `KIOS/` 过程中中断，`KIOS/` 可能不完整。备份后删除不完整的 `KIOS/` 与 `.koreados-full-934.tmp/`，改用 `koreados-9.3.4-full1-PW6.zip` 手动安装。
3. **`KIOS/`（无 `.full-installing`）与 `documents/KIOS.sh` 都已存在，仅残留 `.koreados-full-934.tmp/` 或 `documents/koreados-Full.sh`**
   说明核心文件已落盘。可先安全拔线尝试点一次 `koreados`；确认正常打开并退出后，再连电脑删除残留的 `.koreados-full-934.tmp/` 与 `documents/koreados-Full.sh`（保留 `documents/KIOS.sh`）。

---

## 升级、回退与卸载

### 从旧手动版升级

无需逐级安装，可直接升级到 **9.3.4**（标准版或 Full 1 均可使用 `-PW6.zip` 原位升级）：

1. 先退出 KOReadOS 回到 Kindle 原生界面。
2. 连电脑备份整个 `KIOS/`、`book/`、随书 `*.sdr/`、`koreader/history.lua` 与 `documents/KIOS.sh`。
3. 解压新版 `-PW6.zip`，将 `KIOS/` **合并**到根目录（覆盖同名程序文件，保留 `KIOS/reader-v4/reading84.json` 等个人数据），再把解压包中的 `documents/KIOS.sh` 复制进 Kindle 原有的 `documents/`。
4. 安全拔线，在原生图书馆点击 `koreados`（若仍显示旧缓存名称，可搜 `KIOS`）。

### 版本回退

如需退回旧版本，**不要直接用旧版 ZIP 覆盖新版目录**（可能残留新版新增文件）。正确做法是：退出 KOReadOS → 删除当前根目录的 `KIOS/` 与 `documents/KIOS.sh` → 将升级前备份的对应旧版 `KIOS/` 与 `documents/KIOS.sh` 完整还原。

### 干净卸载（全量版 / 标准版通用）

1. 在 KOReadOS 首页点顶部状态栏，长按「返回 Kindle」退出。若「回收站」里还有想保留的书籍，请先在卸载前进入回收站还原。
2. 连电脑备份整个 `KIOS/` 文件夹（特别是 `KIOS/reader-v4/reading84.json`、摘录与配置）。
3. **只删除**以下项目：
   - 根目录下的 **`KIOS/`** 文件夹（全量版附带的 `KIOS/usb/` 会一并清除，不会影响 `koreader/plugins/`）
   - **`documents/KIOS.sh`**
   - 若仍有残留，可一并删除 `documents/koreados-Full.sh` 或 `documents/koreados-Setup.sh`
4. **务必保留**：`book/`、`documents/`（及其内书籍）、`koreader/`、随书 `*.sdr/`。
   卸载不会撤回你在文件管理中移动过的书籍位置，也不会回滚 KOReader 历史记录。更多功能细节见随包 [完整手册](../install/KIOS/README.txt)。

---
