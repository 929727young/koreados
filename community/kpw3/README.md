# KOReadOS · KPW3 漫画版社区测试包 v3

[下载完整 ZIP](https://github.com/929727young/koreados/releases/download/v9.3.4-kpw3-community-v3/KOReadOS-KPW3-community-v3.zip) · [校验值](https://github.com/929727young/koreados/releases/download/v9.3.4-kpw3-community-v3/SHA256SUMS.txt) · [贡献记录](https://github.com/929727young/koreados/issues/1)

**实测范围**　[@muyujingtong](https://github.com/muyujingtong) 在 Paperwhite 3 漫画版、固件 5.13.6、Linux 3.0.35、KOReader v2026.07.2 上通过 KUAL 测试了启动退出、截图、书签和字体。项目维护者按其说明重组了完整包，核对过文件，尚未在第二台设备上复测。普通 KPW3、其他固件和其他型号未验收。包内保留多机型基线的识别逻辑，不会强制限制为 KPW3。

**适合想复现该环境的用户**　基于 9.3.4 多机型测试版 03。没有 9.3.8 的折叠目录。不要混装其他版本或使用通用安装器。无需另下基包，越狱、KUAL 和 KOReader 需事先完成。

## 安装与回退

1. 先验证 KUAL 和 KOReader 都能启动并退出，关闭设备密码锁。返回原生首页后接线。备份书籍、随书 .sdr、阅读记录、KIOS、documents/KIOS.sh 与 extensions/KOReadOS。个人自启版请勿覆盖。
2. 在电脑上解压 **KOReadOS-KPW3-community-v3.zip**。若已有手动版，将旧 KIOS、documents/KIOS.sh 和 extensions/KOReadOS 完整移到电脑另存，先确认备份可读。旧版摘录与阅读记录留在备份中，不会自动迁移。
3. 找到 Kindle 内同时能看见 koreader 和 documents 的根目录。复制 KIOS 到根目录，将 KIOS.sh 放进现有 documents，将 KOReadOS 子文件夹放进现有 extensions。请勿替换整个 documents 或 extensions。可在根目录的 book 文件夹放一本测试 EPUB。
4. 安全弹出拔线，从 KUAL → KOReadOS → Start KOReadOS (Testing) 启动。首次打开排版时字体较多可能需要等待。控制中心单击返回，确认原生首页可操作后再接电脑。
5. 回退时先退出，另存本次的 KIOS 和新增数据，将本次安装的三项移出，再还原旧备份。保留书库、随书 .sdr、koreader 和其他扩展。

## 功能与注意事项

- 控制中心的蓝牙、坚果云入口分别换为截图、全部书签。实测旧内核不提供手机网页传书和云同步。
- 阅读时双指长按对角截图，图片位于 koreader/screenshots。字体从 koreader/fonts 读取。
- 书签支持跨书跳转，长按会删除。首次测试请使用副本。索引与原书分开写入，写入中断时可能不一致。请勿导入来源不明的书签索引。
- 原作者提供的 KOReadOS-KPW3-mod-v3.zip 是开发用改动文件和补丁。对应基线见 [9.3.4 源码](https://github.com/929727young/koreados/tree/v9.3.4-universal01)。本包除安装说明外沿用贡献者文件与基线，许可见 KIOS/LICENSE 和 KIOS/NOTICE。
