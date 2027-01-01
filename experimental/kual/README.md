# KUAL 可选入口 · 9.4.0 开发中

来自 [@muyujingtong 的 KPW3 测试](https://github.com/929727young/koreados/issues/1)。适用于已越狱、有 KUAL 和 KOReader、但原生图书馆无法执行 .sh 的用户。贡献者实测的是 9.3.4 的修改版。当前分支尚待实机验证。

1. 退出阅读器并备份。按机型手动安装相应 ZIP 的 KIOS 和 documents/KIOS.sh，关闭设备密码锁。请勿通过 KUAL 运行首次安装器。
2. 将本目录下的 extensions/KOReadOS 复制到 Kindle 根目录的 extensions 中，保留其他扩展。确认 documents/KIOS.sh 可执行。
3. 弹出并拔线，打开 KUAL → KOReadOS → Start KOReadOS (Testing)。退出后检查原生首页是否可以操作。
4. 移除入口只需删除 extensions/KOReadOS。此操作保留阅读程序和个人数据。
