# 第三方项目与许可

感谢下列项目的维护者。这里按 KOReadOS 9.3.4 及当前主分支调用或分发的内容列出依赖，方便安装、维护与核查。KOReadOS 是独立社区项目，与 Amazon、KOReader 和下列项目均无官方隶属关系。

## Full 1 的额外组件

全量版将 [KindleMTP v1.1.0](https://github.com/danihrndzld/kindlemtp.koplugin/releases/tag/v1.1.0) 原版文件置于 KIOS/usb/kindlemtp.koplugin，未改动用户的 KOReader 插件目录。随包附上游 AGPL-3.0 许可和同版本完整源码归档，见 KIOS/usb/LICENSE 和 KIOS/usb/kindlemtp-v1.1.0-source.zip。全量构建调整 KOReadOS 的 USB 加载路径和说明。当前主分支的两种构建都会附带 Certifi 许可。以下依赖表以标准版为准。

## 由用户设备提供

| 项目 | 在 KOReadOS 中的作用 | 对应实现 |
| --- | --- | --- |
| [KOReader](https://github.com/koreader/koreader) · [许可](https://github.com/koreader/koreader/blob/master/COPYING) | 必需。使用设备已有的 LuaJIT、界面、输入、设备和网络模块，以及中文拼音数据。未随安装包分发完整 KOReader。 | [启动脚本](install/documents/KIOS.sh)、[阅读入口](install/KIOS/reader-v4/reader70.lua)、[输入法](install/KIOS/reader-v4/ime72.lua) |
| [koreader-base](https://github.com/koreader/koreader-base) 和 [KOReader 的 CREngine 分支](https://github.com/koreader/crengine) | 从 KOReader 运行目录加载排版引擎、绘制和二维码等接口，无需单独安装。 | [EPUB 引擎](install/KIOS/reader-v4/engine.lua) |
| [KindleMTP](https://github.com/danihrndzld/kindlemtp.koplugin) | 可选。桌面内 USB 功能访问设备上已有的 kindlemtp_core.lua 与 kindlemtp-ipcf。手机传书无需此插件。 | [桌面 USB 调用](install/KIOS/reader-v4/desk69.lua) |

## 随安装包提供

| 内容 | 来源与许可 |
| --- | --- |
| LXGWWenKai-Regular.ttf | [霞鹜文楷](https://github.com/lxgw/LxgwWenKai)，基于 [Klee One](https://github.com/fontworks-fonts/Klee)。随附 [SIL OFL 1.1 与版权说明](install/KIOS/fonts/OFL.txt)。 |
| 书架、手机传书和云同步程序 | 使用 [Go](https://go.dev/) 编译，含运行时和标准库。包内附 [Go 许可](install/KIOS/GO-LICENSE.txt)。项目实现见 [src](src)。 |
| 云同步工具嵌入的 CA 根证书 | [ca.pem](src/cloud/ca.pem) 与 [Certifi 2026.02.25](https://pypi.org/project/certifi/2026.2.25/) 的 cacert.pem 字节一致，源自 Mozilla 根证书。提供 [来源及许可声明](src/cloud/CERTIFI-LICENSE.txt) 和 [MPL 2.0](https://www.mozilla.org/MPL/2.0/)。 |

## 兼容与参考

- [Kindle Modding 社区](https://github.com/KindleModding/kindlemodding.github.io/blob/main/content/jailbreaking/whats-next/installing-homebrew.md) 提供图书馆脚本启动机制的使用文档。KOReadOS 安装器不负责越狱或安装系统组件。
- [Legado](https://github.com/gedoor/legado) 是可选的进度互通对象，相关实现见 [legado.go](src/cloud/legado.go)。本地阅读无需安装该应用或开通云盘。

上述许可分别适用于对应组件。KOReadOS 自有代码采用 [AGPL-3.0-or-later](LICENSE)，具体授权见 [NOTICE](NOTICE)。该授权不替换第三方文件的许可。旧版 KIOS 的历史归档不在本清单的逐项核查范围内。

## 仅用于开发测试

[dkjson 2.10](http://dkolf.de/dkjson-lua/) 由 David Heiko Kolf 开发。测试副本取自开发环境中 KOReader 的 common 目录，保留[原始版权和许可声明](tests/vendor/dkjson.lua)。它供电脑端模拟测试使用，未加入 Kindle 安装包。
