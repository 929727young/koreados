# KOReadOS 安装与维护

[项目首页](../README.md) · [版本选择速查](#版本选择速查) · [首次安装](#通用安装器) · [常见问题](#常见问题与排查) · [升级与卸载](#升级回退与卸载)

9.4.0 Beta 2 含可选漫画线稿增强。安装后点漫画中央，在底部切换画质。原有偏好会保留。[画质说明](MOBI-QUALITY.md)

## 版本选择速查

| 档位 | 适用机型 | 推荐安装包 | 说明 |
| --- | --- | --- | --- |
| **已通过实机测试** | **PW6（固件 5.20.1）** | [9.3.4 Full 1 单文件 `koreados-Full.sh`](https://github.com/929727young/koreados/releases/download/v9.3.4-full1/koreados-Full.sh) / [ZIP](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1) | 作者 PW6 实测基线；旧版桌面 USB 在部分场景可能干扰插线或休眠。 |
| **已通过实机测试** | **KPW3 漫画版（5.13.6）** | [社区版 v3 完整 ZIP](../community/kpw3/README.md) | 贡献者 KUAL 实测环境，独立完整包，勿与通用版混装。 |
| **待实机验证（反馈优化）** | **PW6 / KV / KPW3 / KPW4 / KPW5·SE / Basic 4·5** | [9.4.0 Beta 2 通用优化安装器 `KOReadOS-Install.sh`](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/KOReadOS-Install.sh) / [分机型 ZIP](#分机型备用方案) | 已合入旧固件返回主页、PDF/CBZ 交接 KOReader、字体偏好时序、文字 MOBI 分流、书签确认删除及可选 KUAL 入口包，电脑回归全通。 |
| **待实机验证（KPW3 专用）** | **KPW3（KUAL 精简离线）** | [9.4.0 KPW3 Beta 2](../community/kpw3/v4/README.md) | 含五项排版滑块与文字/漫画标签分离，独立完整包，勿与通用版混装。 |

## 通用安装器

**首次安装 · 9.4.0 Beta 2 反馈优化版（待实机验证）**　适用于 Kindle Voyage（KV）、KPW3、KPW4、KPW5 / SE、Basic 4 / 5 和 PW6。安装器只在本机读取设备编号前六位，对照已安装 KOReader 的设备定义识别机型，不记录或上传设备编号。

1. 确认已越狱，原生图书馆可运行 .sh，对应固件的 KOReader 能正常启动和退出，已关闭设备密码锁。先备份书库、随书 .sdr、阅读记录和已有 KIOS。已有安装或开机自启请勿使用首次安装器。
2. 下载 [KOReadOS-Install.sh](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/KOReadOS-Install.sh)，对照 [SHA256SUMS.txt](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/SHA256SUMS.txt) 核验。Windows 可运行 `Get-FileHash .\KOReadOS-Install.sh -Algorithm SHA256`。不要解压、改名或编辑脚本。
3. 把这一个文件复制到 Kindle 的 documents 文件夹。复制后至少留 150 MiB 可用空间。安全弹出、拔线，在原生图书馆点 **KOReadOS Install (Testing)**，保持唤醒。
4. 安装器检查机型、内核、空间、依赖与文件校验值。PW6 使用 9.4.0 Beta 2 PW6 优化包（`PW6-beta2`），其他列出的机型使用多机型 Beta 2（`multi-beta2`）。成功后安装脚本自行移除并尝试打开桌面，下次从图书馆点 koreados 或「KOReadOS 测试中」。

**安装异常**　若显示 Unknown model or KOReader，请先核实 KOReader 版本与机型，勿强制绕过检查。Existing install 表示保留原有安装。缺工具、脚本不显示时，可按下方机型改用 ZIP（无 `.sh` 环境可叠加 KUAL 入口包）。若启动入口写入失败，脚本会尝试撤回本次新建的 KIOS。突然断电、强制终止和首次运行异常不在自动回滚范围内。遇到残留 `.koreados-universal-03.tmp` 或 `KIOS/.installing`，先将相关目录备份到电脑再排查。

## 安装前准备

### 1. 必备条件自查清单

开始复制任何文件前，请逐项确认：

- [ ] **已完成 Vera 越狱并安装 Hotfix（默认自带原生图书馆 `.sh` 脚本启动）**。只要按 Vera 完整教程刷完配套的 Universal Hotfix（内含 `sh_integration`），无需再装额外插件即可直接点开 `documents/` 中的 `.sh` 脚本；若此前忘了跑 Hotfix、系统小更新后未重跑，或用的是旧版越狱（仅含 KUAL 菜单），请先确认已安装/升级带 `sh_integration` 的 Hotfix，详情可参考 [Kindle Modding 脚本说明](https://github.com/KindleModding/kindlemodding.github.io/blob/main/content/jailbreaking/whats-next/installing-homebrew.md)。
- [ ] **已装好 Kindle 版 KOReader，且能独立启动并正常退出**。连接电脑后，在 Kindle 根目录应能直接看到 `koreader/luajit`、`koreader/reader.lua` 与 `koreader/koreader.sh`（不要多套一层 `koreader/koreader/`）。尚未安装请先看 [KOReader 官方 Kindle 安装指南](https://github.com/koreader/koreader/wiki/Installation-on-Kindle-devices)。
- [ ] **关闭设备密码锁**。进入 Kindle 原生「设置 → 设备选项 → 设备密码」，确认已关闭。开启密码锁时，安装器和启动器都会拒绝运行。
- [ ] **退出当前阅读器并保持竖屏**。确认已从 KOReader 或旧版 KOReadOS 退回原生 Kindle 界面，避免残留运行锁。
- [ ] **预留至少 150 MiB 可用空间**。单文件安装器需在 Kindle 内部存储暂存、解压并逐文件校验，空间不足会导致解压失败。
- [ ] **备份原有书库与记录**。先把以下路径复制到电脑保存：`book/`、`documents/` 内原有电子书、各书籍旁同名 `*.sdr/` 文件夹、`koreader/history.lua`，以及（若曾安装过）原有的 `KIOS/` 和 `documents/KIOS.sh`。

## 分机型备用方案

手动安装或从旧版（`9.3.4` / `9.3.8-universal02`）原位升级时只选一个主包。通用安装器首次安装成功后无需再装 ZIP。

- **PW6（第 12 代 Paperwhite）**：使用 [PW6 优化 ZIP（9.4.0-PW6-beta2）](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/KOReadOS-9.4.0-PW6-beta2.zip)（如偏好已实机验证的旧基线，也可选 [9.3.4 Full 1](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1)）。
- **KV、KPW3、KPW4、KPW5 / SE、Basic 4 / 5**：使用 [多机型优化 ZIP（multi-beta2）](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/KOReadOS-9.4.0-multi-beta2.zip)。另见[兼容性与限制](../experimental/README.md)。
- **可选 KUAL 入口（无 `.sh` 启动环境）**：若旧越狱设备没有 `sh_integration`、无法从原生图书馆运行 `.sh`，先按上方步骤安装对应主 ZIP，再解压 [KOReadOS-KUAL-entry.zip](https://github.com/929727young/koreados/releases/download/v9.4.0-beta2/KOReadOS-KUAL-entry.zip)，将其中的 `extensions/KOReadOS` 文件夹复制进 Kindle 根目录的 `extensions/`（保留原有扩展），即可从 **KUAL → KOReadOS → Start KOReadOS (Testing)** 启动。详见[可选 KUAL 说明](../experimental/kual/README.md)。
- 其他机型或无法确认型号时请暂缓安装。GitHub 的 Source code 不含编译好的辅助程序。

1. 对照上方 `SHA256SUMS.txt` 校验文件。Windows 可使用 `Get-FileHash`，macOS 可使用 `shasum -a 256`。
2. 在电脑上解压。回到原生 Kindle 首页再连接电脑。打开内部存储，能同时看到 `documents` 和 `koreader` 的那一层就是根目录。
3. 将解压出的 `KIOS` 放到根目录，只将 `documents` 内的 `KIOS.sh` 放进设备已有的 `documents`。不要替换整个 `documents`。首次运行可在根目录创建 `book`，放入一本小 EPUB。
4. 安全弹出并拔线，从原生图书馆启动 `koreados` 或「KOReadOS 测试中」（或从 KUAL 启动）。无需重启，不安装开机任务。

## 第一次打开

打开 EPUB 目录时，当前章节所在的卷和上级目录自动展开，其他卷先收起。点卷名展开或收起，点章节跳转。「回到当前章」可以重新定位。

- **电脑传书**　9.4.0 Beta 2 已移除桌面 USB 传书、插线检测和内置 KindleMTP。请从控制中心长按「返回 Kindle」，等原生首页能操作后再接线。
- **手机传书**　在可信的同一 Wi-Fi 下打开「图书馆 → 手机传书」，扫码管理书籍，完成后点「结束传书」。多机型包在 Linux 低于 3.2 或无法识别内核时停用网页传书和云同步。

## 常见问题与排查

| 现象 | 处理 |
| --- | --- |
| 图书馆没有安装入口 | 检查 Hotfix、文件名和 documents 路径。大脚本不显示时改用对应 ZIP。 |
| Existing install | 先确认是否存在旧安装或个人自启，按下方升级步骤处理。 |
| Bad checksum 或 Incomplete extraction | 重新校验电脑上的文件，确认复制后剩余空间，再传一次。 |
| 中途断电或无法启动 | 备份现场，检查 KIOS/.installing 和临时目录。反馈时提供机型、固件、KOReader 版本与脱敏日志。 |

## 升级、回退与卸载

**仅适用于公开手动启动版。** 个人自启版有单独的启动校验，请勿直接覆盖。

1. 退出到原生首页，备份整个 KIOS、documents/KIOS.sh、book、documents 中的书籍、随书 .sdr 和 KOReader 阅读记录。
2. 按上方机型解压 ZIP，将 KIOS **合并**至原目录，覆盖同名程序文件，保留阅读记录、摘录及配置，再更新 documents/KIOS.sh。若系统只允许替换整个文件夹，请先在电脑上用备份副本完成合并。
3. 原 Full 1 遗留的 KIOS/usb 不会被加载，无需改动 koreader/plugins。拔线后检查进度、摘录和目录。

### 版本回退

退出后先另存当前数据，将当前 KIOS 和 documents/KIOS.sh 移到电脑，再完整还原升级前备份的这两项。回退前留意升级后新增的阅读记录。

### 干净卸载（全量版 / 标准版通用）

1. 在 KOReadOS 首页点顶部状态栏，长按「返回 Kindle」退出。若「回收站」里还有想保留的书籍，请先在卸载前进入回收站还原。
2. 连电脑备份整个 `KIOS/` 文件夹（特别是 `KIOS/reader-v4/reading84.json`、摘录与配置）。
3. **只删除**以下项目：
   - 根目录下的 **`KIOS/`** 文件夹（旧全量版附带的 `KIOS/usb/` 会一并清除，不会影响 `koreader/plugins/`）
   - **`documents/KIOS.sh`**
   - 若仍有残留，可一并删除 `documents/KOReadOS-Install.sh` 或 `documents/koreados-Setup.sh`
4. **务必保留**：`book/`、`documents/`（及其内书籍）、`koreader/`、随书 `*.sdr/`。
   卸载不会撤回你在文件管理中移动过的书籍位置，也不会回滚 KOReader 历史记录。更多功能细节见随包 [完整手册](../install/KIOS/README.txt)。

---
