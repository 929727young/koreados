# KOReadOS 架构

[项目首页](README.md) · [技术实践](docs/Engineering.md) · [自动化测试与发布](docs/Development.md)

![KOReadOS 运行架构](ARCHITECTURE.svg)

图中实线表示启动、返回和调用关系。下方三个工具由 Lua 主程序按需调用，位置不表示它们只供正上方的模块使用。虚线连接共享存储区域，Lua 也会直接读写进度、摘录等数据。

## 从图书馆到正文

1. **进入与返回。** [KIOS.sh](install/documents/KIOS.sh) 检查设备密码、运行环境和启动锁，临时暂停部分原生进程。退出时通过清理函数恢复服务。手动版不安装开机任务，强制断电时无法保证清理函数执行。
2. **初始化。** [reader70.lua](install/KIOS/reader-v4/reader70.lua) 从设备已有的 KOReader 目录加载 LuaJIT 运行环境下的输入、绘制和设备模块。它创建[桌面](install/KIOS/reader-v4/desk69.lua)，负责在书架、阅读和休眠状态之间切换。
3. **打开书籍。** EPUB 由[会话](install/KIOS/reader-v4/session65.lua)调用 [CREngine 接口](install/KIOS/reader-v4/engine.lua)排版。支持的 MOBI 漫画由[漫画阅读器](install/KIOS/reader-v4/comic69.lua)按记录定位图片、裁边并[预读](install/KIOS/reader-v4/ahead83.lua)。两条路径都复用现有显示和输入环境。

## 跨进程协作

| 程序 | 谁调用它 | 数据如何传递 |
| --- | --- | --- |
| [shelf](src/shelf) | 桌面通过 [BookArt/run.sh](install/KIOS/BookArt/run.sh) 启动 | 扫描书库、处理封面，桌面从标准输出读取书架数据。 |
| [receive](src/phone) | 在图书馆开启手机传书 | 手机通过局域网 HTTP 访问临时服务。涉及阅读记录的文件操作通过请求和响应文件交给[前台处理](install/KIOS/reader-v4/phone91.lua)。 |
| [pwcloud63](src/cloud) | [控制中心](install/KIOS/reader-v4/controls66.lua)根据同步设置调用 | 与 WebDAV 交换配置及阅读数据，用户可另行开启 [Legado 进度互通](install/KIOS/reader-v4/legado63.lua)。本地阅读不依赖网络。 |

USB 传输和手机网页传书是两条独立路径。标准版可使用设备已有的 KindleMTP 插件。全量版由 [make_full.py](make_full.py) 把组件放入 KIOS/usb，并调整桌面的加载路径。手机传书无需安装该插件。

## 两个需要保护的状态

- **书籍路径变了，进度要跟着走。** 手机端移动或改名时，程序同时检查目标文件和阅读记录冲突。部分失败可逆序撤销，KOReader 历史或旁注更新异常时仍需用户核对。[实现与验证](docs/Engineering.md#files)
- **预览位置和续读位置分开。** 从摘录返回原文时，程序临时保存原续读点。只有选择「从此处读」才采用预览位置。日常阅读仍可能更新随书 .sdr 和 KOReader 历史。[实现与验证](docs/Engineering.md#excerpt)

## 适用范围

图示针对公开 PW6 手动版。固定竖屏尺寸为 1272 × 1696，其他机型、系统服务和 USB 行为需要单独验证。个人设备的自启、zRAM 调优及后续原生 USB 实验未纳入这条发布路径。
