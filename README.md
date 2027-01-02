# KOReadOS

**让 Kindle 成为一台更好用的本地阅读设备。**

KOReadOS 是为越狱 Kindle 设计的中文阅读桌面。用手机扫码传书，在封面书架上点开 EPUB 或 MOBI 漫画，读完还能按书回看摘录、按日期查找阅读记录。

它复用已安装的 KOReader，保留 Kindle 原生首页。主要开发设备是 Paperwhite 第 12 代（PW6）。

[看 PW6 实机演示](https://www.bilibili.com/video/BV1xp2DzpExv/) · [选版本](#版本选择) · [安装指南](#安装指南) · [和 KOReader 插件的区别](#与传统-koreader-插件有什么不同) · [系统架构](#系统架构)

## 版本选择

**9.3.8 通用测试版** 支持 Voyage（KV）、KPW3、KPW4、KPW5 / SE、Basic 4 / 5 和 PW6。通用安装器已通过电脑模拟，仍待真机验证。型号不确定时请先核实。

已有安装请先看[升级与回退](docs/Installation.md#升级回退与卸载)。**个人自启版请勿直接覆盖。**

| 使用场景 | 选择对应文件 |
| --- | --- |
| 首次安装，原生图书馆能运行 `.sh` | **[9.3.8 通用安装器](https://github.com/929727young/koreados/releases/download/v9.3.8-universal02/KOReadOS-Install.sh)** |
| PW6 手动安装或升级 | [9.3.8 PW6 ZIP](https://github.com/929727young/koreados/releases/download/v9.3.8-universal02/KOReadOS-9.3.8-PW6.zip) |
| 上述其他机型手动安装或升级 | [9.3.8 多机型 ZIP](https://github.com/929727young/koreados/releases/download/v9.3.8-universal02/KOReadOS-9.3.8-multi-testing04.zip) |
| KPW3，用 KUAL 试用新版排版和文字 MOBI | [9.4.0 KPW3 Beta 1 完整 ZIP](https://github.com/929727young/koreados/releases/download/v9.4.0-kpw3-beta1/KOReadOS-9.4.0-KPW3-beta1.zip) |
| KPW3 漫画版，复现贡献者原版 | [社区版 v3 完整 ZIP](https://github.com/929727young/koreados/releases/download/v9.3.4-kpw3-community-v3/KOReadOS-KPW3-community-v3.zip) |

**KPW3 怎么选？** [Beta 1](community/kpw3/v4/README.md) 支持折叠目录、五项排版设置、文字与漫画分开打开，使用 KUAL 启动，尚待真机验证。要复现贡献者在漫画版固件 5.13.6、KOReader v2026.07.2 的实测环境，请选 [v3](community/kpw3/README.md)。两者均为独立完整包，请勿与通用版混装。

## 界面预览

| 首页 · 最近五本 | 阅读日历 · 按天找书 | 摘录 · 按书整理 |
| --- | --- | --- |
| ![首页展示最近阅读的封面与七日统计](qa/home.svg) | ![日历展示每天读过的书](qa/calendar.svg) | ![按书籍封面浏览摘录](qa/excerpts.svg) |

以上为模拟书库按 PW6 竖屏尺寸渲染的预览。点击图片可放大。

<details>
<summary>查看更多 Kindle 界面和手机传书页面</summary>

| 离线搜书 | 摘录目录 | 摘录详情 |
| --- | --- | --- |
| ![离线搜书](qa/search.svg) | ![摘录目录](qa/folder.svg) | ![摘录详情](qa/detail.svg) |

| 手机传书 | 管理书库 | 批量移动 | 回收站还原 |
| --- | --- | --- | --- |
| ![手机传书](qa/phone.png) | ![手机文件管理](qa/manager.png) | ![手机多选操作](qa/multi.png) | ![回收站还原](qa/recycle.png) |

</details>

## 安装指南

安装前请备份书籍、随书 `.sdr` 和阅读记录。已有公开版请按机型合并 ZIP，跳过下方首次安装步骤。

### 首次安装 9.3.8

1. 确认 Kindle 已越狱，原生图书馆能运行 `.sh`，KOReader 能正常启动和退出，设备密码锁已关闭。
2. 从[版本选择](#版本选择)下载通用安装器，核对 [SHA-256](https://github.com/929727young/koreados/releases/download/v9.3.8-universal02/SHA256SUMS.txt)。保留文件名 `KOReadOS-Install.sh`，复制到 Kindle 的 `documents/`，复制后至少留 **150 MiB** 可用空间。
3. 安全弹出并拔线，在原生图书馆点 **KOReadOS Install (Testing)**。安装成功后会尝试自动打开桌面，以后从原生图书馆启动。

找不到安装入口时，查看[手动安装](docs/Installation.md#分机型备用方案)或[常见问题](docs/Installation.md#常见问题与排查)。KPW3 社区版请按对应的 KUAL 指南安装，见 [Beta 1](community/kpw3/v4/README.md) 和 [v3](community/kpw3/README.md)。

> **电脑传书**　9.3.8 已移除桌面 USB 传书。请在控制中心长按「返回 Kindle」，等原生首页可以操作后再接线。

## 从传书到续读

**手机扫码传书 → 文件夹与封面书架 → EPUB / 漫画阅读 → 划线、摘录与笔记 → 阅读统计与日历 → 锁屏展示与继续阅读**

- **手机整理书库**　在「图书馆 → 手机传书」扫码，用浏览器上传、改名、移动或还原书籍。链接免密码，请仅在可信网络使用，用完点「结束传书」。
- **按卷找章节**　9.3.8 打开 EPUB 目录时自动展开当前卷。点卷名展开或收起，点章节跳转，点「回到当前章」重新定位。脚注可在原页预览。
- **连续看漫画**　MOBI 漫画按卷号排序，支持自动裁白边。部分机型会提前解码下一页，减少翻页等待。
- **回看摘录，保留进度**　例如读到第 12 章，想回看第 2 章的划线。打开摘录看完上下文，点「返回进度」就能接着读第 12 章。想从第 2 章重新读，选「从此处读」。
- **找回最近读的书**　首页展示最近五本，漫画单独收纳。点阅读日历中的某一天，就能找到当天读过的书，按保存的进度续读。

<details>
<summary>不同机型的预读、暖光和联网限制</summary>

- KV 和 KPW3 关闭后台预读。KV 支持压感键翻页。
- KPW4 最多预读一页。KPW5 / SE 支持暖光和自适应预读。
- 多机型版在 Linux 低于 3.2 或无法识别内核时停用手机网页传书和云同步。

[多机型适配说明](experimental/README.md) · [PW6 使用手册](install/KIOS/README.txt)

</details>

## 与传统 KOReader 插件有什么不同

常见桌面插件需要先启动 KOReader，再由它加载插件。**KOReadOS 有自己的启动入口、书架和阅读菜单**，打开 EPUB 时直接调用 CREngine，跳过 KOReader 的文件浏览器和默认阅读界面（ReaderUI）。

KOReader 仍然负责文字排版、绘图、触摸输入和设备接口。你可以保留原有配置，按需单独打开 KOReader。

省去界面初始化不保证每本书都打开得更快。插图、字体和排版缓存也会影响等待时间。[查看首次开书与再次打开的测速方法](docs/Engineering.md#engine)

## 系统架构

[![KOReadOS 架构图，从 Kindle 原生图书馆、Lua 阅读桌面到 Go 工具和本机存储](ARCHITECTURE.svg)](ARCHITECTURE.md)

[模块与数据流](ARCHITECTURE.md) · [从源码构建](docs/Development.md) · [自动化测试与发布校验](docs/Development.md#自动化测试与发布校验)

## 技术实践

| 阅读场景 | 实现与验证 |
| --- | --- |
| 打开 EPUB | [直接调用 CREngine，精简启动流程](docs/Engineering.md#engine) |
| 翻到下一页漫画 | [MOBI 解析、裁边与图片预读](docs/Engineering.md#comic) |
| 退出到 Kindle 首页 | [原生进程的暂停与恢复](docs/Engineering.md#process) |
| 滑动长目录 | [墨水屏局部刷新与手势识别](docs/Engineering.md#display) |
| 在手机上改书名后接着读 | [网页文件管理与阅读记录迁移](docs/Engineering.md#files) |
| 从摘录跳回原文 | [预览与进度写入隔离](docs/Engineering.md#excerpt) |

## 社区贡献者

感谢 [@muyujingtong](https://github.com/muyujingtong) 在 KPW3 漫画版上完成实机测试，适配 KUAL 启动和旧固件返回首页，并贡献双指截图、跨书与本书书签管理、KOReader 字体目录读取及排版修复。

[原始补丁与测试记录](https://github.com/929727young/koreados/issues/1) · [9.4.0 开发进度及分项审查](docs/Review-9.4.0.md)

欢迎[反馈问题](https://github.com/929727young/koreados/issues)或[提交改动](https://github.com/929727young/koreados/pulls)。请附机型、固件、KOReader 版本和复现步骤，隐去账号、书名、设备序列号及传书二维码。

## 版本与许可

**9.4.0 通用版开发中**　主分支已合入可选 KUAL 入口、旧固件首页适配、双指间距换算和本书书签删除。下方 9.3.8 安装包仍是原发布版本。

[9.3.8 发行说明](https://github.com/929727young/koreados/releases/tag/v9.3.8-universal02) · [KPW3 Beta 1](https://github.com/929727young/koreados/releases/tag/v9.4.0-kpw3-beta1) · [KPW3 社区 v3](https://github.com/929727young/koreados/releases/tag/v9.3.4-kpw3-community-v3) · [全部历史版本](https://github.com/929727young/koreados/releases)

<details>
<summary>旧版下载与数据目录</summary>

项目原名 KIOS。为兼容已有记录，各版本沿用 `KIOS/` 和 `documents/KIOS.sh`。回退前请备份当前数据。

| PW6 历史版本 | 主要变化 |
| --- | --- |
| [9.3.4 Full 1](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1) | 统一状态栏、滚轮目录、摘录预览、桌面 USB |
| [9.1.4 Full 1](https://github.com/929727young/koreados/releases/tag/v9.1.4-full1) · [标准版](https://github.com/929727young/koreados/releases/tag/v9.1.4-preview1) | 阅读缓存管理，Full 1 附带 USB 组件 |
| [9.1](https://github.com/929727young/koreados/releases/tag/v9.1-preview1) | 手机网页批量整理与回收站 |
| [9.0](https://github.com/929727young/koreados/releases/tag/v9.0-preview1) | 阅读日历与离线筛选 |
| [8.4](https://github.com/929727young/koreados/releases/tag/v8.4-preview1) | 最近五本与七日统计 |

8.4、9.0 和 9.1 的历史源码标签仅保留部分文件。需要安装时，请下载对应发行页中的 PW6 安装包。

</details>

### 依赖与致谢

感谢 [KOReader](https://github.com/koreader/koreader)、[koreader-base](https://github.com/koreader/koreader-base) 和 [CREngine](https://github.com/koreader/crengine) 提供阅读运行环境。安装包还使用 [霞鹜文楷](https://github.com/lxgw/LxgwWenKai)、[Go](https://go.dev/) 和 [Certifi](https://github.com/certifi/python-certifi) 根证书。

### 许可证

自有代码采用 **AGPL-3.0-or-later**，详见 [LICENSE](LICENSE) 和 [NOTICE](NOTICE)。第三方组件遵循[各自的许可证](THIRD_PARTY.md)。KOReadOS 是独立社区项目，与 Amazon 和 KOReader 均无官方隶属关系。
