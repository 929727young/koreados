# koreados · v9.0-preview1

**历史预览版 · 原名 KIOS** · 阅读日历与离线搜书

点七日柱状图看某天读过的书，点书名从当前进度继续。图书馆支持组合搜索文件夹名与书名、筛选在读。阅读时可查看本章剩余页数，并在跳转后返回原文。

**使用限制**

按书统计从 9.0 起记录。早期累计时长无法还原为逐日书单。手机批量整理请选 9.1 或更新版本。

**安装**

1. 仅限已越狱的第 12 代 Paperwhite（PW6）。开发机固件 5.20.1，竖屏，未在第二台设备验证。需已装 Kindle 版 KOReader，原生图书馆能运行 .sh，设备密码关闭。
2. 备份 KIOS、书库、随书 .sdr 和 koreader/history.lua。下载 **KIOS-9.0-preview1-PW6.zip**，对照 SHA256SUMS.txt 校验。不要下载自动生成的 Source code 作为安装包。历史标签从原始安装包提取脚本和说明，不含当时的 Go 工具源码、二进制和字体。
3. 将解压后的 KIOS 与 documents 合并到 Kindle 根目录，不要替换整个 documents。安全弹出后从原生图书馆点「KIOS」。手动启动，不安装开机任务。

**升级和回退**

各版本共用目录，只选一个安装。旧手动版升级前先备份，再原位合并。不要把旧包直接覆盖到新版上，回退请恢复对应版本的完整备份。自启设备请勿直接覆盖。使用原生 USB 前先退出阅读桌面。

[本版完整说明与卸载步骤](https://github.com/929727young/koreados/blob/v9.0-preview1/install/KIOS/README.txt) · [版本选择](https://github.com/929727young/koreados#版本选择)
