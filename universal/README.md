# 通用安装器 01（测试中）

[用户安装说明](../docs/Installation.md#通用安装器) · [机型与回退](../experimental/README.md)

构建时从 [Full 1](https://github.com/929727young/koreados/releases/tag/v9.3.4-full1) 获取原版手动包和全量包。先在仓库根目录构建并检查多机型 03，然后生成通用安装器。仅对编译依赖使用网络，设备安装全程离线。

    python experimental/build.py koreados-9.3.4-PW6.zip out
    python experimental/check.py out
    python universal/build.py koreados-9.3.4-full1-PW6.zip out
    python universal/check.py koreados-9.3.4-full1-PW6.zip out /path/to/koreader/frontend/device/kindle/device.lua

依赖 Python 3.10+、Go 1.23.12 工具链、LuaJIT 或 texluajit，以及带 unzip、sha256sum 和 base64 的 POSIX shell。Windows 可用 Git Bash。最后一个参数只需 KOReader 的机型定义源码。测试使用虚构编号和临时存储目录，不读取真机序列号。

通用包共享相同文件，只把目标机型需要的差异文件移入安装目录，安装前校验整个压缩包和选定版本的所有文件。探测器依赖 KOReader 当前的设备表格式。表结构不匹配或机型未知时停止安装。新机型必须先补充设备配置、识别和回归测试。
