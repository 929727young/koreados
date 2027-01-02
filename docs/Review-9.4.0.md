# 9.4.0 开发记录 · KPW3 社区改动审查

感谢 [@muyujingtong](https://github.com/muyujingtong) 的 [Issue #1 和附件](https://github.com/929727young/koreados/issues/1)。开发分支从 9.3.8 开始，当前仅作集成验证。构建脚本沿用 9.3.8 文件名，须在独立工作目录构建，不得替换已发布的文件。

以原版 multi-testing03 为基线，核对了附件 14 项 SHA-256，重放全部 12 份 diff，统一换行后与交付文件逐一相符。实测来自贡献者的 KPW3 漫画版 5.13.6 / KOReader 2026.07.2。以下是维护者的代码审查与电脑模拟结果。

| 模块 | 结论与验证 |
| --- | --- |
| KUAL | 独立提供[可选入口](../experimental/kual/README.md)，XML、菜单和启动路径已核对。通用安装器不自动写入扩展。 |
| 退出与返回 | 多机型版的正常退出、浏览器启动失败、KOReader 返回共用首页选择。模拟 Java 首页、运行中 KPP、仅有 KPP 配置三种情况。PW6 保持原路径。 |
| 截图 | 已合入双指间距缩放，检查原始事件不变。暂缓接入 shot65.lua 的缓冲区读取和纯 Lua PNG 回退，应先验证旋转、行跨度、写入失败与低内存。控制中心保留蓝牙和坚果云。 |
| EPUB 本书书签 | 从目录切到书签，长按后点同一条确认删除。保留原菜单的快速添加。按 XPointer 精确删除，测试同页多书签、无法定位的旧记录、取消、写失败和末页收缩。 |
| 跨书索引 | 暂缓。bookmarks65.lua 的 removeStore 先写索引，再写原书，未检查全部写入结果。合入前需校验 bid、路径和类型，原书写成后更新可重建的索引，补改名、移入回收站、同名书与跳转失败测试。 |
| 字体 | 暂缓。engine.lua 在首次或缓存失效时调用 build_catalog 注册全部字体，旧机需测试耗时与内存。路径加大小的签名不能识别同大小替换。lfs.dir 的双返回值处理属于新扫描器，原版 engine.lua 没有该扫描逻辑。保留默认字体回退后再开放 sync41.lua 的字体偏好。 |

已运行 smoke.py、experimental/check.py、universal/check.py 和 verify_release.py。电脑模拟通过，新分支尚待实机测试。下一轮先检查 KPW3 的 KUAL 启动、回原生、书签删除后重开与截图内存峰值。

**补充（2027-01-02）**：上方已通过审查的低风险改动（可选 KUAL 入口包、旧固件返回首页、双指间距逻辑换算、EPUB 本书书签二次确认精确删除），以及反馈清单中的 3 项低风险修复（退出码 `42` 放行、EPUB 字体偏好与加载后应用时序、64 KiB 文字 MOBI 判定与 AZW/AZW3 路由）已打包发布为 [`v9.3.8-universal03`](https://github.com/929727young/koreados/releases/tag/v9.3.8-universal03)。跨书书签索引与完整字体目录扫描仍先在 [`v9.4.0-kpw3-beta1`](https://github.com/929727young/koreados/releases/tag/v9.4.0-kpw3-beta1) 独立试测。
