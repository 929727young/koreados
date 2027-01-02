# KOReadOS 9.4.0 · KPW3 社区测试版 Beta 2

[下载完整 ZIP](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/KOReadOS-9.4.0-KPW3-beta2.zip) · [SHA-256](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/SHA256SUMS.txt) · [返回社区 v3](https://github.com/929727young/koreados/releases/tag/v9.3.4-kpw3-community-v3)

**仅适用于已越狱的 Kindle Paperwhite 3，需提前安装 KUAL 和 Kindle 版 KOReader。** 这是用户存储上的阅读软件，解压复制即可，不刷固件，不修改系统分区，不安装开机任务。不要放进系统更新目录或使用通用安装器。

感谢 [@muyujingtong](https://github.com/muyujingtong) 提供的 [v3 补丁](https://github.com/929727young/koreados/issues/1)和[后续反馈](https://github.com/929727young/koreados/issues/1#issuecomment-8285022501)。贡献者的实测环境为 KPW3 漫画版、固件 5.13.6、KOReader v2026.07.2。本包在 v3 上重新实现清单中的改动并加入折叠目录，已通过电脑模拟，**Beta 2 尚待真机验证**。希望复现原测试环境可选 v3。

Beta 2 增加了按屏幕实际尺寸显示漫画和可选的「线稿精细」。在漫画中点击中央，再点底部画质按钮即可切换。

## 安装

1. 确认 KUAL 和 KOReader 均可正常启动、退出。关闭设备密码锁，退出阅读器回到原生首页后接线。
2. 先备份书籍、随书 .sdr、KIOS、documents/KIOS.sh、extensions/KOReadOS 及 KOReader 阅读记录。个人自启版请勿覆盖。
3. 核对 SHA-256，在电脑解压 KOReadOS-9.4.0-KPW3-beta2.zip。只需要这个 ZIP，无需另装 v3。找到 Kindle 内同时能看见 koreader 和 documents 的根目录。
4. 首次安装将 KIOS 放到根目录，将 KIOS.sh 放入现有 documents，将 KOReadOS 子目录放入现有 extensions。切勿替换整个 documents 或 extensions。v3 用户可先在电脑上用备份副本合并新文件，保留个人数据，再把合并后的三项传回。旧版停用的组件即使留在目录中也无需启动。
5. 在 book 放一本小 EPUB，安全弹出拔线，在 KUAL 选择 KOReadOS → Start KOReadOS (Testing)。控制中心长按「返回」退出，等原生首页可操作后再连接电脑。

## 试读重点

- **文字和漫画分开打开**。在「文件夹 · 文字」打开 EPUB、文字 MOBI、AZW3 或 AZW。漫画 MOBI 放入 documents，在「漫画 · 图片」打开。其他入口尝试按正文长度分流，可能误判，以上两个标签可手动选择。PDF 和 CBZ 交给 KOReader。仅测试无加密文件，实际支持取决于引擎。
- **排版**。字体从 koreader/fonts 读取。首次建立索引可能稍慢。选择字体后可调字号、粗细、深浅、行距、边距。旧引擎缺少部分属性时可能不生效。
- **目录和书签**。当前卷自动展开。阅读页右上角添加或取消书签，点中间管理本书书签。控制中心可查看全部书签，打开过的书会逐步加入索引。长按书签再轻点同一条确认删除。测试请使用书籍副本。
- **截图**。控制中心点「截屏」，或在阅读页用两指长按对角，文件保存至 koreader/screenshots。
- **离线使用**。已去掉桌面 USB 后台、手机传书、坚果云、Legado 和 KoXmoe 入口。需要传书时请先返回 Kindle 原生系统。

## 回退

先退出并另存测试期间的数据，再将本次安装的 KIOS、documents/KIOS.sh、extensions/KOReadOS 移到电脑，完整还原先前备份。保留 book、documents 中的书、随书 .sdr、koreader 和其他扩展。

[反馈问题](https://github.com/929727young/koreados/issues)时请写明机型、固件、KOReader 版本、文件格式和操作步骤，隐去序列号、账号、书名和私人内容。

## 源码与许可

[本版改动与构建脚本](https://github.com/929727young/koreados/tree/v9.4.0-beta2/community/kpw3/v4) · [基础版源码及 Go 工具](https://github.com/929727young/koreados/tree/v9.3.4-universal01) · [社区原始代码](https://github.com/929727young/koreados/releases/download/v9.3.4-kpw3-community-v3/KOReadOS-KPW3-mod-v3.zip)。自有代码采用 AGPL-3.0-or-later，第三方组件各自许可随包提供。
