# KOReadOS

**让 Kindle 成为一台更好用的本地阅读设备。**

KOReadOS 是为越狱 Kindle 设计的中文阅读桌面。用手机扫码传书，在封面书架上点开 EPUB 或 MOBI 漫画，读完还能按书回看摘录、按日期查找阅读记录。

它复用已安装的 KOReader，保留 Kindle 原生首页。主要开发设备是 Paperwhite 第 12 代（PW6）。

[看 PW6 实机演示](https://www.bilibili.com/video/BV1xp2DzpExv/) · [选版本](#版本选择) · [安装指南](#安装指南) · [和 KOReader 插件的区别](#与传统-koreader-插件有什么不同) · [系统架构](#系统架构)

## 9.4.0 Beta 2 · 漫画线稿精细模式

打开 MOBI 漫画，轻点屏幕中央，再点底部的「画质 · 对比增强」即可切换到「线稿精细」。适合试读小字对白和浅色线稿。再点一次可看原图。保留原有偏好，首次安装仍默认对比增强。

通用版和 KPW3 专用版均包含这项更新。**新画质尚待真机验收**，欢迎反馈机型、固件、画质偏好和连续翻页表现。[下载测试版](https://github.com/929727young/koreados/releases/tag/v9.4.0-beta2) · [画质原理与测试](docs/MOBI-QUALITY.md)

## 版本选择

版本按验证状态分为 **「已实机测试」** 与 **「待实机验证」** 两版，请先对照自己的机型与固件选择。已有安装请先看[升级与回退](docs/Installation.md#升级回退与卸载)；**个人自启版请勿直接覆盖**。

### 一、已通过实机测试（日常稳定首选）

以下版本已在真实 Kindle 设备上跑通启动、阅读与退出流程，日常阅读优先选择对应机型。

| 适用机型与实测环境 | 推荐下载 | 说明与已知反馈 |
| --- | --- | --- |
| **PW6（Paperwhite 12 代）**<br>实测：固件 5.20.1 · 原生图书馆 `.sh` | **[9.3.4 Full 1 单文件安装器](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-Full.sh)**<br>[PW6 全量 ZIP](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-9.3.4-full1-PW6.zip) · [标准 ZIP](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-9.3.4-PW6.zip) · [SHA-256](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/SHA256SUMS.txt) | 移植自作者 PW6 实机稳定基线。*已知反馈：内置桌面 USB 守护在部分场景可能影响插线或休眠；若不需要桌面 USB，或需要折叠目录与下文实测修复，可选下方 9.4.0 Beta 2 优化版。* |
| **KPW3 漫画版（Paperwhite 3）**<br>实测：固件 5.13.6 · KOReader v2026.07.2 · KUAL | **[社区版 v3 完整 ZIP](https://github.com/929727young/koreados/releases/download/v9.3.4-kpw3-community-v3/KOReadOS-KPW3-community-v3.zip)**<br>[SHA-256](https://github.com/929727young/koreados/releases/download/v9.3.4-kpw3-community-v3/SHA256SUMS.txt) · [KUAL 安装说明](community/kpw3/README.md) | 社区贡献者 [@muyujingtong](https://github.com/muyujingtong) 实机验证（KUAL 启动退出、截屏、书签、字体读取）。独立完整包，勿与通用版混装。 |

### 二、电脑模拟通过 · 待实机验证（反馈优化版 / 多机型尝鲜）

以下版本均已通过电脑端全套 Lua/Shell 回归与打包校验，并**根据上述实机测试反馈对旧版安装包做了定向优化**，但尚未在对应真实设备上完成最终验收。安装前请完整备份；反馈实测通过的机型将逐步晋级至上方「已通过实机测试」分区。

| 适用机型与场景 | 下载文件 | 基于实测反馈的优化重点 |
| --- | --- | --- |
| **KV / KPW3 / KPW4 / KPW5·SE / Basic 4·5 / PW6**<br>首次安装（原生图书馆可运行 `.sh`） | **[9.4.0 Beta 2 通用优化安装器](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/KOReadOS-Install.sh)**<br>[SHA-256](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/SHA256SUMS.txt) | 自动识别机型离线安装，内嵌下方优化后的 PW6 与多机型包，已移除不稳定的桌面 USB 守护。 |
| **PW6** 手动安装或从旧版原位升级 | **[9.4.0 Beta 2 PW6 优化 ZIP](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/KOReadOS-9.4.0-PW6-beta2.zip)** | EPUB 跨页划线、折叠目录、移除桌面 USB；修复 PDF/CBZ 无法交接 KOReader、EPUB 字体被 CSS 覆盖、文字 MOBI 误进漫画引擎，以及本书书签二次确认精确删除。 |
| **KV / KPW3 / KPW4 / KPW5·SE / Basic 4·5**<br>手动安装或从旧版原位升级 | **[9.4.0 Beta 2 多机型优化 ZIP](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/KOReadOS-9.4.0-multi-beta2.zip)**<br>[可选 KUAL 入口 ZIP](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/KOReadOS-KUAL-entry.zip) · [多机型说明](experimental/README.md) | 含上述全部修复 + **修复旧固件退出报「应用程序出错」** + 双指间距逻辑缩放；原生图书馆不支持 `.sh` 时可叠加 KUAL 入口包。 |
| **KPW3 专用**（KUAL 精简离线尝鲜） | **[9.4.0 KPW3 Beta 2 完整 ZIP](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/KOReadOS-9.4.0-KPW3-beta2.zip)**<br>[SHA-256](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/SHA256SUMS.txt) · [测试指南](community/kpw3/v4/README.md) | 基于 KPW3 第二份实测反馈清单重写：折叠目录、`koreader/fonts` 五项排版档位滑块、文字/漫画标签分离、截屏与跨书书签，移除旧内核不可用联网组件。独立完整包，勿与通用版混装。 |

<details>
<summary>查看 9.3.8 通用优化版（universal03）根据测试反馈修复的 6 项问题</summary>

1. **旧固件退出报错**（KPW3 5.13.6 实测反馈）：多机型版 `KIOS.sh` 按设备是否存在 `KPPMainApp` 自动切换 KPP 与 `booklet.home`，不再在旧固件上弹出「应用程序出错」。
2. **PDF / CBZ 无法交接给 KOReader**（KPW3 实测反馈）：`reader70.lua` 退出码白名单放行 `42`，修复旧版 `9.3.4` / `9.3.8-universal02` 中点击非内置格式直接退回 Kindle 的问题。
3. **EPUB 切换字体偶发被书籍 CSS 覆盖**（KPW3 实测反馈）：`engine.lua` 补齐 `cre.setAsPreferredFontWithBias`，并将字体与排版属性移至 `loadDocument()` 之后应用。
4. **文字 MOBI 误进漫画引擎**（KPW3 实测反馈）：`comic69.lua` 检测 PalmDOC 未压缩正文长度（≥ 64 KiB 识别为文字书并回退），`desk69.lua` 支持用内置 CRE 排版引擎直读文字 MOBI、AZW3 和 AZW。
5. **桌面 USB 守护导致掉盘与休眠异常**（PW6 / KPW3 双端反馈）：彻底移除桌面 USB 守护与内置 KindleMTP，退出到原生首页后再连电脑更稳妥。
6. **书签误删与旧越狱无 `.sh` 入口**（KPW3 实测反馈）：合入 EPUB 本书书签长按二次确认按 XPointer 精确删除、非 PW6 双指间距逻辑缩放，并随发布页附带独立可选的 `KOReadOS-KUAL-entry.zip`。

</details>

> 欢迎在 [Issues](https://github.com/929727young/koreados/issues) 提交你的机型、固件、KOReader 版本、实测结果与脱敏日志，帮助待验证版本晋级到「已通过实机测试」分区。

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

### 首次安装 9.4.0 Beta 2 优化版（待实机验证）

1. 确认 Kindle 已越狱，原生图书馆能运行 `.sh`，KOReader 能正常启动和退出，设备密码锁已关闭。
2. 从[版本选择](#版本选择)下载通用优化安装器，核对 [SHA-256](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/SHA256SUMS.txt)。保留文件名 `KOReadOS-Install.sh`，复制到 Kindle 的 `documents/`，复制后至少留 **150 MiB** 可用空间。
3. 安全弹出并拔线，在原生图书馆点 **KOReadOS Install (Testing)**。安装成功后会尝试自动打开桌面，以后从原生图书馆启动。

PW6 希望使用已实机验证的 `9.3.4 Full 1` 时，按同样方式将 `koreados-Full.sh` 放入 `documents/` 并点击 **koreados Full** 即可。找不到 `.sh` 安装入口时，查看[手动安装与可选 KUAL 入口](docs/Installation.md#分机型备用方案)或[常见问题](docs/Installation.md#常见问题与排查)。KPW3 社区版请按对应的 KUAL 指南安装，见 [v3（已实测）](community/kpw3/README.md) 和 [Beta 2（待实测）](community/kpw3/v4/README.md)。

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

**9.3.8 通用优化版（universal03）已吸收已审核社区修复**，通用版的完整字体目录扫描与跨书书签仍在开发中。

[9.4.0 Beta 2 优化版发行说明](https://github.com/929727young/koreados/releases/tag/v9.4.0-beta2) · [PW6 9.3.4 实测版](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1) · [KPW3 社区 v3（实测）](https://github.com/929727young/koreados/releases/tag/v9.3.4-kpw3-community-v3) · [KPW3 Beta 2](https://github.com/929727young/koreados/releases/tag/v9.4.0-beta2) · [全部历史版本](https://github.com/929727young/koreados/releases)

<details>
<summary>旧版归档与数据目录</summary>

项目原名 KIOS。为兼容已有记录，各版本沿用 `KIOS/` 和 `documents/KIOS.sh`。历史安装包哈希均保持原样供校验溯源，回退前请备份当前数据。

| 历史版本 | 状态与主要变化 |
| --- | --- |
| [9.3.8 Universal 03](https://github.com/929727young/koreados/releases/tag/v9.3.8-universal03) | 上一版通用安装器及 KUAL 入口。 |
| [9.3.8 Universal 02](https://github.com/929727young/koreados/releases/tag/v9.3.8-universal02) | 已被 `universal03` 取代（原版缺少旧固件返回主页修复、`rc=42` 放行与字体生效时序修复） |
| [9.3.4 Full 1](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1) | **PW6 5.20.1 实测基线**：统一状态栏、滚轮目录、摘录预览、独立插件式桌面 USB |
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
