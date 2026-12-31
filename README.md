# KOReadOS

**让 Kindle 成为一台更好用的本地阅读设备。**

> **通用安装器 01 · 测试中**　[查看发行说明](https://github.com/929727young/koreados/releases/tag/v9.3.4-universal01) · [安装与回退](experimental/README.md)
>
> 首次安装可下载 [KOReadOS-Install.sh](https://github.com/929727young/koreados/releases/download/v9.3.4-universal01/KOReadOS-Install.sh)，自动识别 KV、KPW3、KPW4、KPW5 / SE、Basic 4 / 5 和 PW6。已通过电脑模拟，通用安装器尚待真机验证。

KOReadOS 是为越狱 Kindle 设计的中文阅读桌面，主要在 Paperwhite 第 12 代（PW6）上开发和测试。从原生图书馆打开，用手机整理书库，读 EPUB 和 MOBI 漫画，再从日历或摘录回到书里。它使用设备上已有的 KOReader 运行环境，保留原生首页和手动启动方式。

[观看 PW6 实机演示](https://www.bilibili.com/video/BV1xp2DzpExv/) · [下载 PW6 全量版](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1) · [安装指南](#安装指南) · [技术实践](#技术实践)

[架构图](#系统架构) · [自动化测试](docs/Development.md#自动化测试与发布校验) · [SHA256SUMS](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/SHA256SUMS.txt) · [AGPL-3.0-or-later](#许可证)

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

## 与传统 KOReader 插件有什么不同

KOReadOS 从原生图书馆启动，直接加载自己的桌面和阅读入口。KOReader 提供排版、绘图、输入和设备接口。你可以保留原有的 KOReader 配置，按需分别打开两个入口。KOReadOS 运行时会暂时暂停部分原生服务，退出时尝试恢复。桌面内 USB 连接可能较慢。

常见桌面插件由 KOReader 加载。KOReadOS 通过自己的入口启动，打开 EPUB 时直接调用 CREngine，跳过标准文件浏览器和 ReaderUI 的初始化。少加载一套界面，不代表每本书都能更快打开。书籍大小、插图、字体和排版缓存都会影响等待时间。比较时请用同一本书，分别记录首次打开和再次打开的耗时，以正文可以翻页为准。详见[开书流程与验证方法](docs/Engineering.md#engine)。

## 日常阅读

- **从上次停下的地方继续。** 首页保留最近五本在读书籍，漫画单独收纳。点七日统计中的某一天，找到那天读过的书，从当前进度续读。
- **翻回一句话，不丢进度。** 从摘录打开原文，读完上下文点「返回进度」。想改从这里续读，再选「从此处读」。
- **按卷看漫画。** MOBI 漫画支持裁白边、预读和按卷号排序。按卷号排列时，第 9 卷会排在第 10 卷之前。
- **读 EPUB 时少走回头路。** 长目录用滚轮定位，脚注可以在原页预览。通过目录或搜索跳转后，点左下角「返回原文」回到原来的位置。
- **手机整理书库。** 在「图书馆 → 手机传书」扫码，用浏览器上传、改名、移动或从回收站还原。链接免密码，仅在可信网络使用，结束后请关闭传书。

## 安装指南

**首次安装只需一个文件。** 确认越狱后能从图书馆运行 .sh，KOReader 正常，设备密码锁关闭。备份后把 [KOReadOS-Install.sh](https://github.com/929727young/koreados/releases/download/v9.3.4-universal01/KOReadOS-Install.sh) 复制到 documents，至少留 150 MiB 空间。弹出拔线，点「KOReadOS Install (Testing)」。[查看检查、回滚与故障排查](docs/Installation.md#通用安装器)

已有安装请勿重复运行。以下为分机型备用下载。

| 我的设备 | 应该下载什么 | 安装方式 |
| --- | --- | --- |
| Paperwhite 6（第 12 代） | [9.3.4 Full 1](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1) | 首次安装按下方步骤操作 |
| KV、KPW3、KPW4、KPW5 / SE、Basic 4 / 5 | [多机型测试版 03 ZIP](https://github.com/929727young/koreados/releases/download/v9.3.4-universal01/KOReadOS-9.3.4-multi-testing03.zip) | **测试中**，按[独立安装指南](experimental/README.md)手动复制 |
| 其他机型或型号不确定 | 暂不安装 | 请先核实机型，不能只看屏幕尺寸 |

**多机型测试版**运行时请勿连接电脑，先返回原生首页再用 USB。旧内核可能无法使用手机网页传书和云同步。KV、KPW3 关闭后台预读，KPW4 限制为单页。KV 支持压感键翻页，KPW5 / SE 保留暖光和自适应预读。

**以下步骤仅适用于 PW6。** 开发机固件 5.20.1，竖屏 1272 × 1696。安装器不识别机型，其他机型请勿试装。请先完成 Vera 越狱和 Hotfix，确认能从图书馆运行 .sh、Kindle 版 KOReader 能正常启动并退出，设备密码锁已关闭。先备份书库、随书 .sdr、KOReader 历史和已有 KIOS 目录。

### 全量安装 · 9.3.4 Full 1

1. 首次安装下载 [koreados-Full.sh](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-Full.sh)，保持文件名不变，复制到 Kindle 的 `documents/`。
2. 安全弹出并拔线，在原生图书馆点一次 **koreados Full**。保持唤醒，等待校验、解压和首次启动。以后点 **koreados** 打开。
3. 在「图书馆」打开一本书。想回到原生系统，在首页点顶部状态栏，长按「返回 Kindle」。

全量版自带独立 KindleMTP，不改 KOReader 插件目录，不安装开机任务。首次安装脚本经过电脑模拟，尚未完成第二台设备验证。图书馆不显示大脚本时，可用[全量 ZIP](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-9.3.4-full1-PW6.zip) 手动合并。

**已有安装请先读[升级与回退](docs/Installation.md#升级回退与卸载)。** 个人自启设备请勿直接覆盖。卸载不会撤销书籍移动或回滚阅读记录。反馈问题时请隐藏账号、书名、序列号和传书二维码。

[详细安装与校验](docs/Installation.md) · [常见问题](docs/Installation.md#常见问题与排查) · [使用手册](install/KIOS/README.txt) · [提交反馈](https://github.com/929727young/koreados/issues)

## 系统架构

[![KOReadOS 架构图，从 Kindle 原生图书馆、Lua 阅读桌面到 Go 工具和本机存储](ARCHITECTURE.svg)](ARCHITECTURE.md)

[按模块查看源码与数据流](ARCHITECTURE.md) · [自动化测试与发布校验](docs/Development.md#自动化测试与发布校验)

## 技术实践

| 阅读场景 | 实现与验证 |
| --- | --- |
| 从原生图书馆打开 EPUB | [直接调用 CREngine，精简启动流程](docs/Engineering.md#engine) |
| 翻到下一张漫画时减少等待 | [MOBI 记录解析、裁边与图片预读](docs/Engineering.md#comic) |
| 退出后回到 Kindle 首页 | [原生进程的暂停与恢复](docs/Engineering.md#process) |
| 滑动目录不让底层正文透出来 | [墨水屏局部刷新与手势识别](docs/Engineering.md#display) |
| 在手机上改书名后接着读 | [网页文件管理与阅读记录迁移](docs/Engineering.md#files) |
| 回看摘录时保留原进度 | [预览与进度写入隔离](docs/Engineering.md#excerpt) |

[从源码构建与测试](docs/Development.md) · [参与讨论与贡献](https://github.com/929727young/koreados/pulls)

## 依赖与致谢

感谢 [KOReader](https://github.com/koreader/koreader)、[koreader-base](https://github.com/koreader/koreader-base) 和 [CREngine](https://github.com/koreader/crengine) 提供阅读运行环境。全量版已附、标准版可另装 [KindleMTP](https://github.com/danihrndzld/kindlemtp.koplugin)。安装包使用 [霞鹜文楷](https://github.com/lxgw/LxgwWenKai)、[Go](https://go.dev/) 和 [Certifi](https://github.com/certifi/python-certifi) 根证书。详见 [第三方来源、使用位置和许可](THIRD_PARTY.md)。

## 版本选择

PW6 独立安装包为 **[9.3.4 Full 1](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1)**，旧手动版升级可直接用同页的 `-PW6.zip` 原位合并。多机型测试版单独安装，不与 PW6 版混装。

| 版本与下载 | 主要功能 | 适合谁 |
| --- | --- | --- |
| **[通用安装器 01（测试中）](https://github.com/929727young/koreados/releases/tag/v9.3.4-universal01)** | 屏幕与触控适配、旧内核书架、异常退出恢复。首次安装自动选包，另有手动 ZIP | KV、KPW3、KPW4、KPW5 / SE、Basic 4 / 5 测试用户 |
| **[9.3.4 Full 1（PW6 推荐）](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1)** | 现代状态栏与统一圆角 UI、PW6 滑动/斜滑优化、新版 EPUB 菜单与滚轮快滑目录、首页隐藏漫画、取消划线与摘录预览不改进度、纯内存双页预读、自动+手动兜底独立 USB | PW6 新用户，旧手动版请用 ZIP 升级 |
| [9.1.4 Full 1](https://github.com/929727young/koreados/releases/tag/v9.1.4-full1) | 9.1.4 基础版 + 内含独立 USB 组件、自动校验和首次启动 | 保留经典 9.1.4 交互的用户 |
| [9.1.4 · 标准版](https://github.com/929727young/koreados/releases/tag/v9.1.4-preview1) | 内存面板、阅读缓存清理，沿用旧数据目录 | 对比 9.1.4 标准版 |
| [9.1 · 历史版](https://github.com/929727young/koreados/releases/tag/v9.1-preview1) | 手机网页批量整理、回收还原、摘录封面匹配 | 对比手机传书和文件管理 |
| [9.0 · 历史版](https://github.com/929727young/koreados/releases/tag/v9.0-preview1) | 按书阅读日历、离线筛选、跳转后返回原文 | 回看早期书库和阅读交互 |
| [8.4 · 历史版](https://github.com/929727young/koreados/releases/tag/v8.4-preview1) | 最近五本封面、每日时长和七日趋势 | 回看极简首页 |

**一次只安装一个版本。** 历史安装包保留 KIOS 名称与原校验值。各版共用 `KIOS` 和 `documents/KIOS.sh`。个人自启设备请勿直接套用。

8.4、9.0 和 9.1 历史标签保存从原始发行包提取的脚本、说明和校验值，缺少当时的 Go 源码、编译产物和字体。对应 Release 的 PW6 安装包包含运行所需的工具和字体。当前 `main` 分支维护 **9.3.4** 预览版工程。

## 名称与版本

原项目名为 KIOS，保留 `KIOS/` 和 `documents/KIOS.sh` 以兼容已有记录。KOReadOS 与 Amazon 和 KOReader 均无官方隶属关系。

## 许可证

KOReadOS 自有代码采用 **GNU Affero General Public License 第 3 版或任何后续版本**（SPDX 标识为 `AGPL-3.0-or-later`）。详见 [LICENSE](LICENSE) 和 [NOTICE](NOTICE)。第三方项目、字体与测试依赖分别沿用[各自的许可](THIRD_PARTY.md)。
