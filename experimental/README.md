# KOReadOS 9.3.8 · KV、KPW3 等机型（反馈优化版 · 待实机验证）

[下载优化测试 ZIP](https://github.com/929727young/koreados/releases/download/v9.3.8-universal03/KOReadOS-9.3.8-multi-testing05.zip) · [可选 KUAL 入口 ZIP](https://github.com/929727young/koreados/releases/download/v9.3.8-universal03/KOReadOS-KUAL-entry.zip) · [SHA256](https://github.com/929727young/koreados/releases/download/v9.3.8-universal03/SHA256SUMS.txt) · [完整安装图示](https://github.com/929727young/koreados/blob/main/docs/Installation.md#通用安装器)

EPUB 目录默认展开当前卷，点卷名切换展开状态。桌面已移除 USB 传书，请先退出到原生首页。

本包为 `multi-testing05`（相对 `04` 合入了社区实测反馈修复）：自动区分 KPP 与旧固件 `booklet.home` 解决退出报「应用程序出错」、放行退出码 `42` 修复 PDF/CBZ 交接 KOReader、补齐 EPUB 字体偏好权重与加载后应用时序、识别 ≥ 64 KiB 文字 MOBI 并支持 CRE 直读文字 MOBI/AZW/AZW3、本书书签长按二次确认精确删除、双指手势间距逻辑坐标换算，并提供可选 KUAL 启动包。以下机型已通过电脑模拟，**均仍待实机验收**（KPW3 漫画版如需复现已实测环境请选 [社区版 v3](../community/kpw3/README.md)）。不要使用 PW6 的全量安装脚本。

| 机型 | 竖屏像素 | 状态 |
| --- | --- | --- |
| KV / Voyage | 1072 × 1448 | 测试中，EPUB 与漫画压感翻页，关闭后台预读 |
| KPW3 / Paperwhite 3 | 1072 × 1448 | 测试中，关闭 EPUB 和漫画后台预读 |
| Paperwhite 4 | 1072 × 1448 | 测试中，停留约 1 秒后最多预读一页 |
| Basic 4 / 5 | 1072 × 1448 | 测试中 |
| Paperwhite 5 / 5 SE | 1236 × 1648 | 测试中，暖光、按可用内存预读，低内存暂停翻页动画 |

程序检查 KOReader 识别的机型和屏幕尺寸。其他机型、横屏或尺寸不符时退出。沿用 1272 × 1696 灰度画布，整帧缩放后按区域刷新，触摸反向映射。可能出现小字偏软、比例轻微变化或翻页延迟。无暖光设备隐藏暖光控件。运行时暂停原生存储服务，退出时核对进程身份并恢复。运行期间不要把设备接到电脑。

## 第 4 版兼容策略

- Linux 3.0 / 3.1 选择 Go 1.23.12 编译的本地书架，其他受支持内核使用原包书架。若扫描命令失败，改用 Lua 扫描 book 和 documents 中的 EPUB。简易模式只显示文件信息，封面与进度百分比可能缺失。
- Linux 低于 3.2 或无法读取内核版本时停用手机网页传书和云同步。较新内核也需真机验证。控制中心亮度由 KOReader 驱动处理，保留 0 档。
- 从 reader.log 查看 [compat] 的 kernel、local-only 和 [viewport]。书架加载失败后避免在简易模式使用文件整理，先退出并检查备份。

## 首次安装

优先使用 [通用优化安装器](https://github.com/929727young/koreados/releases/download/v9.3.8-universal03/KOReadOS-Install.sh)。先完成下方第 1、2 步的准备，复制脚本到 documents，保留原文件名，至少留 150 MiB 空间。弹出拔线后点「KOReadOS Install (Testing)」。无需再装 ZIP。详细步骤见页首安装图示。

## 手动安装

请从 Release 的 Assets 下载文件名以 `multi-testing05.zip` 结尾的安装包。Source code 仅含源码。下载后对照 `SHA256SUMS.txt` 核验，确认一致再继续。

1. 先确认越狱环境能在原生图书馆运行 `.sh`（或已装 KUAL 并准备叠加 `KOReadOS-KUAL-entry.zip`），已关闭设备密码锁，对应机型的 KOReader 能在竖屏正常打开、退出。根目录应有 `koreader/luajit` 和 `koreader/reader.lua`。无需恢复出厂设置。
2. 备份书库、随书 `.sdr` 和 KOReader 历史。若已有 `KIOS` 文件夹或 `documents/KIOS.sh`，先完整移到电脑保存，避免混装。已有自启的设备请勿试装。
3. 在电脑解压 `KOReadOS-9.3.8-multi-testing05.zip`。复制 `KIOS` 文件夹到 Kindle 根目录，只把 `KIOS.sh` 放进现有 `documents` 文件夹。勿替换整个 `documents`。若通过 KUAL 启动，另解压 `KOReadOS-KUAL-entry.zip` 将 `extensions/KOReadOS` 放入现有 `extensions/`。放一本小 EPUB 到根目录 `book` 文件夹。
4. 安全弹出并拔线，在原生图书馆点「KOReadOS 测试中」（或从 KUAL 启动）。打开控制中心核对机型。每次接 USB 前先从控制中心长按返回，确认原生首页能操作。无需重启，不安装开机任务。

## 首测与回退

- KV 请在原生设置中开启 PagePress，分别试正文前后翻页、漫画左右阅读方向和菜单防误触。其他机型依次试首页四角、图书馆翻页、亮度、EPUB 中央菜单、目录滑动、退出重开进度、短按休眠唤醒。先别用大漫画。锁屏和原生进程恢复待实测。旧内核请用原生 USB 传书。
- 异常时记录机型、固件、KOReader 版本及操作。查看 KIOS/reader-v4/reader.log 的 [viewport] 行和报错，分享前去掉书名、路径等隐私信息。启动约 30 秒无响应时脚本会尝试退出。
- 退出后把测试版 KIOS 和 documents/KIOS.sh 移回电脑，保留书库和 koreader，按原路径恢复旧文件。阅读产生的 .sdr 和历史不会自动回滚。

## 本地构建

见 https://github.com/929727young/koreados/blob/main/universal/README.md
