# KOReadOS

**专为已越狱 Kindle Paperwhite 12 代（PW6）打造的独立中文阅读桌面。**

KOReadOS 复用设备上已安装的 KOReader 排版与运行引擎（LuaJIT + CREngine），但从首页、书架、EPUB 与漫画阅读交互、手机端文件管理到摘录和阅读日历，全部围绕**中文沉浸阅读与本地书库整理**重新设计。

从 Kindle 原生图书馆一键点开，手动退出即可完整回到原系统；**不改系统分区、不安装开机任务、不改动已有 KOReader 插件与书籍文件**，装得安心、退得无痕。

> **1 分钟视频看懂 KOReadOS（附 PW6 原速实机演示）**：[B 站宣传片 · BV1xp2DzpExv](https://www.bilibili.com/video/BV1xp2DzpExv/)

[视频演示](https://www.bilibili.com/video/BV1xp2DzpExv/) · [与传统插件区别](#与传统-koreader-插件有什么不同) · [核心优势](#核心优势) · [安装前准备](#安装前准备) · [全量安装 9.3.4（推荐新装）](#全量安装--934-full-1) · [标准版与手动合并](#安装指南) · [常见问题](#常见问题与排查) · [升级与卸载](#升级回退与卸载)

## 从传书到续读

<p align="center">
  <strong>手机扫码传书</strong><br>
  ↓<br>
  文件夹与封面书架<br>
  ↓<br>
  EPUB / 漫画阅读<br>
  ↓<br>
  划线、摘录与笔记<br>
  ↓<br>
  阅读统计与阅读日历<br>
  ↓<br>
  <strong>锁屏展示与继续阅读</strong>
</p>

## 界面预览

| 首页 · 最近五本与七日统计 | 阅读日历 · 按日按书续读 | 摘录整理 · 分书封面归档 |
| --- | --- | --- |
| ![模拟首页](qa/home.svg) | ![模拟日历](qa/calendar.svg) | ![模拟摘录](qa/excerpts.svg) |

以上为基于模拟书库按 PW6 竖屏分辨率（`1272 × 1696`）渲染的界面预览。

<details>
<summary>查看更多界面预览（离线搜书、摘录详情与手机浏览器书库管理）</summary>

**Kindle 端：离线搜书与摘录浏览**

| 离线多关键词搜书 | 摘录分书目录 | 摘录详情与摘要 |
| --- | --- | --- |
| ![离线搜书](qa/search.svg) | ![摘录目录](qa/folder.svg) | ![摘录详情](qa/detail.svg) |

**手机浏览器端：免 App 扫码传书与全功能书库管理**

| 扫码直接传书 | 浏览与管理书库 | 批量多选移动 / 回收 | 回收站一键还原 |
| --- | --- | --- | --- |
| ![手机传书](qa/phone.png) | ![手机文件管理](qa/manager.png) | ![手机多选操作](qa/multi.png) | ![回收站还原](qa/recycle.png) |

</details>

---

## 为什么选择 KOReadOS

Kindle 原生系统封闭且本地整理弱，而标准 KOReader 功能强大但更偏通用工具箱、界面繁复。KOReadOS 取两者之长——保留 CREngine 强大的本地排版能力与开放数据格式，再补齐一套**开箱顺手、克制省电、中文优先**的日常阅读桌面：

| 体验维度 | Kindle 原生系统 | 标准 KOReader | **KOReadOS** |
| --- | --- | --- | --- |
| **首页与续读** | 商店推荐多，本地书库层级深 | 文件浏览器风格，缺少中文书桌看板 | **极简中文书桌**：最近 5 本大封面轮播 + 七日柱状图 + 按书日历，点封面或日历直达续读 |
| **中文 EPUB 体验** | 依赖转格式或云端推送，原版 EPUB 支持弱 | 选项丰富但菜单层级多，需逐项折腾 | **开箱即读中文排版**：内置霞鹜文楷与中文正文样式，支持**脚注弹窗预览**、本章剩余页数、跳转后**一键返回原文** |
| **漫画阅读** | 依赖特定封装，系列分卷整理麻烦 | 通用看图翻页，跨卷续看不够连贯 | **专用 MOBI 漫画阅读器**：续读直达上次页、自然卷号排序、末页自动提示「下一卷」、闲置预绘下一页 |
| **无线传书与整理** | 依赖邮件/客户端，难以整理本地目录 | 偏重单向传输，缺少移动端文件管理 | **内置免 App 手机网页工作台**：扫码上传/下载/建文件夹/改名/批量移动/回收还原，**移动时同步迁移进度与摘录** |
| **摘录与笔记复盘** | 混杂在 `My Clippings.txt`，难按书回顾 | 散落在各书 `.sdr`，缺少统一书架视图 | **可视化分书摘录库**：按完整路径匹配封面，支持收藏、写摘要、设为锁屏海报、跳回原文 |
| **中文输入与搜书** | 原生键盘无本地多维目录检索 | 默认键盘在墨水屏选词与字体体验一般 | **重构墨水屏中文拼音键盘**（大 8 词候选栏、无乱码、点空白关闭）+ 文件夹/书名多关键词离线搜书 |
| **资源与续航控制** | 后台常驻多服务与推荐任务 | 插件增多后缓存管理需手动留意 | 启动时暂停原生书架减负，控制中心一键清缓存，低内存自动停预读，**零后台定时唤醒** |
| **系统安全与退路** | 系统锁定 | 插件直接写入 KOReader 目录 | **不碰系统分区、不装开机任务、不改 KOReader 插件**；随时退出回原生，删两项即无痕卸载 |

### 与传统 KOReader 插件有什么不同

很多折腾 Kindle 的朋友会问：**KOReadOS 和常见的 KOReader 插件（`.koplugin`）或用户补丁（`patches/`）有什么区别？** 简而言之，KOReadOS **不是往 KOReader 菜单里外挂一个新功能，而是一套完全独立的前端中文阅读桌面**：

| 对比项 | 传统 KOReader 插件 / 用户补丁 | **KOReadOS** |
| --- | --- | --- |
| **架构形态** | 挂载在 KOReader 原有文件浏览器与多级菜单之上，受限于既有交互框架 | 仅复用设备上 `koreader/` 的底层运行时（LuaJIT + CREngine 引擎），从首页到阅读器**独立构建完整中文桌面** |
| **安装与隔离** | 需写入 `koreader/plugins/` 或 `koreader/patches/`，主程序升级时易冲突、难排查 | **全量隔离在根目录 `KIOS/`**（连 Full 1 内置的 KindleMTP 也独立放在 `KIOS/usb/`），**零修改原版 KOReader 插件目录**，原版 KOReader 照常独立运行 |
| **跨模块联动** | 单一功能各自为战（传书、统计、书架分属不同插件），挪动书籍后进度/封面/摘录易脱节 | Lua 桌面与 3 个原生 ARMv7 Go 伴生工具（书架索引 `shelf`、手机网页 `receive`、云同步 `pwcloud63`）一体化联动——手机改名/批量移动时由前台同步迁移进度与摘录 |
| **系统与资源接管** | 在原 KOReader 进程内叠加运行，装多后易互相抢资源或拖慢启动 | 独立启动入口（`documents/KIOS.sh`）运行时主动暂停原生书架减负，统一管理封面/预读内存与超时子进程，退出时完整恢复 Kindle 原生桌面 |
| **卸载与退路** | 需逐一核对并清理散落在插件/补丁/配置里的残留文件 | 删除 `KIOS/` 与 `documents/KIOS.sh` 即彻底无痕移除，原版 KOReader、书籍与 `.sdr` 毫发无损 |

同时，KOReadOS **不把用户锁死在封闭格式里**：阅读记录仍兼容书籍旁的 `.sdr` 与 `koreader/history.lua`，遇到 PDF、CBZ 等复杂版式文档可无缝交回完整 KOReader 打开，兼顾「一体化顺手体验」与「随时平滑退回」。

---

## 核心优势

### 1. 打开即读的中文书桌：聚焦在读、可追溯的阅读记录
- **只看真正在读的书**：首页仅展示最近读过且仍可访问的 5 本书封面，左右滑动或点圆点切换、不自动轮播打扰墨水屏，点封面直达上次位置，长按即可管理。
- **真实克制的本地统计**：内置 EPUB 与 MOBI 漫画阅读时长按日、按书完整留存在本机 `reading84.json` 中——自动剔除菜单、控制中心与休眠时段，连续无交互最多计入 3 分钟，不靠挂机凑时长。
- **从阅读日历直接续读**：点击首页七日柱状图进入月历，点任意日期展开当天读过的所有书籍，点书名就能从当前进度接着读。
- **离线多关键词检索**：在图书馆点「搜索」，可用空格组合文件夹名与书名（如「文学 夜」），叠加「全部 / 在读 / 未读 / 已读完」筛选及排序，快速定位大书库里的书。

### 2. 为中文 EPUB 与漫画深度打磨的阅读器
- **中文排版开箱即美**：内置霞鹜文楷字体（`LXGWWenKai-Regular.ttf`）与专门调校的中文正文样式（首行缩进、段距、标题与引文层级清晰），不破坏目录与分页结构。
- **脚注弹窗与跳转回退**：阅读 EPUB 时轻点脚注标记即可在原位弹出注释预览窗（长注释支持窗内翻页），不打乱阅读进度；经目录、书签、搜索或章节链接跳转后，左下角出现 **「返回原文」** 一键回到刚才的位置；轻触左下角可循环显示页码、本章剩余页数、章节名或隐藏。
- **连贯顺手的漫画阅读**：内置 MOBI 漫画阅读器续读时优先解码上次所在页，减少开书等待；自动按自然卷号排序（如「第 9 卷」正确排在「第 10 卷」之前）；翻到末页时若同目录有唯一匹配的下一卷，直接提示打开「下一卷」；从漫画页开启传入还可自动按系列整理 KoXmoe 分卷。
- **智能闲置预绘，兼顾流畅与省电**：插图 EPUB 与 MOBI 漫画页在页面停稳约 0.75 秒后，仅在内存中预绘下一页（单页上限约 2.1 MiB，纯文字页自动跳过，休眠或退出即释放），快速连翻或低内存时自动退回原流程。
- **全格式兜底**：EPUB 与 MOBI 漫画由轻量内置阅读器承接，PDF、CBZ 等复杂格式无缝交给设备上完整的 KOReader 打开，互不冲突。

### 3. 免装 App 的手机扫码传书与网页书库工作台
- **一部手机搞定传书与整理**：无需数据线、无需安装手机 App、也不依赖 KindleMTP。在「图书馆 → 手机传书」扫码，手机浏览器直接进入工作台，支持上传 **EPUB、MOBI、AZW、AZW3、PDF、CBZ**（单文件上限 1 GB），也支持将 Kindle 里的书下载回手机。
- **真正的跨端文件管理**：可直接在手机端浏览 `book/` 与 `documents/`、搜索当前目录、新建文件夹、中文改名、多选批量移动、移入回收站及还原。
- **整理不丢进度**：所有书籍移动与改名都经由前台 KOReadOS 执行，**同步迁移本地阅读进度与摘录**，告别「一整理文件夹进度全丢」的痛点。
- **安全边界清晰**：每次开启生成临时局域网链接（免密码，仅建议在可信 Wi-Fi 或手机热点使用）；网页自动隐藏系统目录、脚本与旁注文件，**不提供永久清空入口**，并在结束传书、休眠或闲置约 3 分钟后自动关闭服务。

### 4. 可沉淀的摘录整理与防误删回收站
- **按书归档的摘录书架**：每本书自动聚合为独立文件夹，按最近摘录时间排序并严格依据完整文件路径匹配书架封面（同名书也能清晰区分）；支持写摘要、收藏筛选、一键设为锁屏，或直接跳回原文上下文。
- **不怕误删的双端回收站**：在 Kindle 文件管理或手机网页删除书籍时，均先移入本地回收站，可单选或批量一键还原到原路径（同名不覆盖）；彻底清空需跨页核对总数并长按二次确认。
- **可控的自动维护**：回收站内可按需开关「每 7 天 / 超 64 KiB 清理运行日志」与「自动清理满 7 天回收书籍」，分享版默认全部关闭，且只在日常使用期间执行，绝不定时唤醒 Kindle。

### 5. 为墨水屏与续航量身克制的底层工程
- **干净顺手的中文拼音键盘**：基于 KOReader 拼音词库重构的墨水屏中/英/符号输入法，彻底消除私用区符号乱码，提供 8 词大候选栏、密码遮罩与点击空白关闭。
- **实时可控的内存管理**：启动时暂停原生书架与窗口管理器释放资源；下拉顶部状态栏可直观查看全机可用内存并点 **「一键清理」** 释放封面与预读缓存；可用内存低于 96 MB 自动暂停预读（回升至 128 MB 恢复），闲置约 60 秒自动回收缩略图缓存；超时子进程按内核启动时间与可执行路径双重核验防误杀。
- **不破坏原机续航**：自动休眠策略完全交由 Kindle 系统原生控制，不安装常驻守护进程，也不设后台唤醒闹钟。
- **数据安全与开放兼容**：阅读状态、配置与 `.sdr` 均使用临时文件原子落盘（写入 → 刷盘 → 原子重命名），降低意外断电损坏风险；沿用 KOReader `.sdr` 与 `history.lua` 生态，并内置可选的坚果云（WebDAV）同步与 Legado 进度互通（默认全部关闭，零强制联网）。

### 6. 零侵入架构：一步离线全量安装，随时无痕退回
- **零系统改动**：不写入系统分区，不修改启动链，不安装开机自启任务；随时在顶部状态栏长按 **「返回 Kindle」** 干净退回原生系统，重启设备也稳进原生首页。
- **Full 1 全量离线安装与隔离 USB**：单文件 `koreados-Full.sh` 内置 50 个文件的逐项 SHA-256 校验与异常自动回滚，自动创建 `book/` 书库并在完成后自动拉起首页；内附原版 `KindleMTP 1.1.0` 独立封装在 `KIOS/usb/` 中，**绝不改动用户的 `koreader/plugins/` 目录**。
- **卸载彻底无残留**：只需删除 `KIOS/` 与 `documents/KIOS.sh` 即可彻底移除，原有书籍、`koreader/` 与 `.sdr` 完好保留。

> 更多日常操作细节与参数说明，可参阅随包 [完整功能手册](install/KIOS/README.txt) 与 [简版分享文案](分享文案.txt)。

---

## 安装前准备

**先确认机型。** 本预览版仅面向已越狱的 **Kindle Paperwhite 第 12 代（PW6）**，开发机固件 `5.20.1`，竖屏分辨率 `1272 × 1696`。安装脚本**不会**自动识别硬件代际，也尚未在第二台实机完成验证，其他机型请勿试装。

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

### 3. 先选一种安装方式（对号入座）

所有方式最终都会安装到相同的 `KIOS/` 和 `documents/KIOS.sh` 目录结构，**只需选一种执行**。

| 你的情况 | 推荐文件与方式 | 说明 |
| --- | --- | --- |
| **首次安装**，希望一步到位且自带桌面内 USB 传书 | [koreados-Full.sh](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-Full.sh)（**9.3.4 Full 1 单文件**） | **首选**。只需复制 1 个文件，离线校验 50 个文件并自动首次启动；内置独立 `KindleMTP 1.1.0`，不改 KOReader 插件。 |
| **首次安装全量版**，但图书馆不显示大脚本 / 缺解压工具 / 想手动放文件 | [koreados-9.3.4-full1-PW6.zip](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-9.3.4-full1-PW6.zip)（**9.3.4 Full 1 全量 ZIP**） | 电脑解压后手动复制合并，包含与 `koreados-Full.sh` 完全一致的 50 个文件。 |
| **已有旧手动版（KIOS 8.x / 9.1.4）想升级**，或只需要不含 USB 插件的标准版 | [koreados-9.3.4-PW6.zip](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-9.3.4-PW6.zip)（标准版 ZIP，亦可用上方全量 ZIP 原位升级） | 先备份，再原位合并覆盖同名程序文件，保留原有书库与统计记录。 |
| **已有个人自启版**（存在 `PW6Lab/AUTO_HOME.txt` 等开机任务） | **保留现有安装，以上方式均不要直接覆盖** | 单文件安装器检测到 `PW6Lab/AUTO_HOME.txt` 会自动中止；请勿手动强行覆盖。 |

> **Full 1 全量版与标准版的区别**：两者主体均为最新稳定的 **9.3.4**（现代状态栏与统一圆角控件、全局滑动与 55° 斜滑优化、新版 EPUB 菜单与滚轮快滑目录、首页隐藏漫画、EPUB 取消划线与摘录回看原文不污染进度、纯内存智能双页预读、自动+手动兜底 USB 传书，均不含内核 zRAM 写入或开机任务，云同步默认关闭）。区别仅在于 Full 1 额外将原版 [KindleMTP v1.1.0](https://github.com/danihrndzld/kindlemtp.koplugin/releases/tag/v1.1.0) 独立封装在 `KIOS/usb/` 中，无需用户自行安装 KOReader 插件即可使用桌面内 USB；标准版则依赖用户自行安装兼容的 KindleMTP 插件（手机扫码传书在两版中均已内置）。

---

## 全量安装 · 9.3.4 Full 1

适用于已完成 Vera 越狱（含 Hotfix）并装好 Kindle 版 KOReader、且尚未安装过 KIOS / KOReadOS 的 **PW6** 设备。发布页、更新亮点与校验清单见 [v9.3.4-full1](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1)。

> **9.3.4 相比 9.1.4 的核心升级（实机验证最稳基线）**：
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
│   ├── usb/                             ← 仅 9.1.4 Full 1 全量版包含（独立 KindleMTP 1.1.0）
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

**官方发布摘要对照：**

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
   卸载不会撤回你在文件管理中移动过的书籍位置，也不会回滚 KOReader 历史记录。更多功能细节见随包 [完整手册](install/KIOS/README.txt)。

---

## 依赖与致谢

感谢 [KOReader](https://github.com/koreader/koreader)、[koreader-base](https://github.com/koreader/koreader-base) 和 [CREngine](https://github.com/koreader/crengine) 提供阅读运行环境。全量版已附、标准版可另装 [KindleMTP](https://github.com/danihrndzld/kindlemtp.koplugin)。安装包使用 [霞鹜文楷](https://github.com/lxgw/LxgwWenKai)、[Go](https://go.dev/) 和 [Certifi](https://github.com/certifi/python-certifi) 根证书。详见 [第三方来源、使用位置和许可](THIRD_PARTY.md)。

## 版本选择

首次安装推荐最新稳定的 **[9.3.4 Full 1](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1)**，旧手动版升级可直接用同页的 `-PW6.zip` 原位合并。所有版本均为 PW6 手动启动预览版，无需逐级安装。

| 版本与下载 | 主要功能 | 适合谁 |
| --- | --- | --- |
| **[9.3.4 Full 1（推荐）](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1)** | 现代状态栏与统一圆角 UI、PW6 滑动/斜滑优化、新版 EPUB 菜单与滚轮快滑目录、首页隐藏漫画、取消划线与摘录预览不改进度、纯内存双页预读、自动+手动兜底独立 USB | **所有 PW6 新用户与旧手动版升级（最稳后期版）** |
| [9.1.4 Full 1](https://github.com/929727young/koreados/releases/tag/v9.1.4-full1) | 9.1.4 基础版 + 内含独立 USB 组件、自动校验和首次启动 | 保留经典 9.1.4 交互的用户 |
| [9.1.4 · 标准版](https://github.com/929727young/koreados/releases/tag/v9.1.4-preview1) | 内存面板、阅读缓存清理，沿用旧数据目录 | 对比 9.1.4 标准版 |
| [9.1 · 历史版](https://github.com/929727young/koreados/releases/tag/v9.1-preview1) | 手机网页批量整理、回收还原、摘录封面匹配 | 对比手机传书和文件管理 |
| [9.0 · 历史版](https://github.com/929727young/koreados/releases/tag/v9.0-preview1) | 按书阅读日历、离线筛选、跳转后返回原文 | 回看早期书库和阅读交互 |
| [8.4 · 历史版](https://github.com/929727young/koreados/releases/tag/v8.4-preview1) | 最近五本封面、每日时长和七日趋势 | 回看极简首页 |

**一次只安装一个版本。** 历史安装包保留 KIOS 名称与原校验值。各版共用 `KIOS` 和 `documents/KIOS.sh`。个人自启设备请勿直接套用。

历史标签保存从原始发行包提取的脚本、说明和校验值，缺少当时的 Go 源码、编译产物和字体。对应 Release 的 PW6 安装包包含运行所需的工具和字体。当前 `main` 分支维护 **9.3.4** 预览版工程。

## 名称与版本

原 KIOS 公开版现更名为 KOReadOS。安装目录仍叫 `KIOS`，启动脚本仍是 `documents/KIOS.sh`。旧版用户请原位合并，保留书库和阅读记录。公开版不含个人设备的开机自启、内核 zRAM 实验和原生 MTP 实验功能。手机传书协议继续使用 `X-KIOS` 请求头。

## 本地构建

在本目录执行 `python build.py` 和 `python smoke.py`。需要 Python 3.10+ 和 Go 1.24+，测试脚本使用 Windows、Git Bash 和 texluajit。

`files.txt` 是发行文件白名单。`build.py` 另行交叉编译 `src/shelf`、`src/cloud` 和 `src/phone` 三个 Linux ARMv7 工具。请勿直接复制 `install` 目录，里面没有编译产物。校验和用于检查传输完整性。

测试使用模拟服务。公开推广前应在另一台符合条件的设备上核验脚本可见性、空书库、中文字体、EPUB、锁屏恢复、返回原生和卸载。请勿将开发机备份、日志、账号配置或自动启动脚本加入发布包。

单文件安装器使用已发布的原始 9.1.4 ZIP。将该包置于上一级 `release/koreados-9.1.4-preview1`，运行 `python make_setup.py` 和 `python test_setup.py`。生成脚本固定核验发行包哈希。

全量版构建需将原始标准版 ZIP 放到上述目录，执行 `python make_full.py`。工具从 KindleMTP 官方版本下载插件和源码，核对固定哈希后生成单文件安装器与全量 ZIP。执行 `python test_full.py` 检查安装和回退，设置环境变量 `KOREADOS_TEST_FULL=1` 后运行 `python smoke.py` 可测试全量版。

## 9.1.4 回归与发布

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
