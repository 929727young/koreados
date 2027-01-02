# 通用安装器 03（反馈优化版 · 待实机验证）

[用户安装说明](../docs/Installation.md#通用安装器) · [机型与回退](../experimental/README.md) · [可选 KUAL 入口](../experimental/kual/README.md)

在仓库根目录使用 PowerShell 从当前源码构建。将最后一个 Lua 路径替换为本机 KOReader 的设备定义文件。

    python -B build.py
    python -B smoke.py
    $out = "../release/koreados-9.3.8-universal03"
    $pw = "$out/KOReadOS-9.3.8-PW6-r2.zip"
    python -B experimental/build.py $pw $out
    python -B experimental/check.py $out
    python -B universal/build.py $pw $out
    python -B universal/check.py $pw $out /path/to/koreader/frontend/device/kindle/device.lua
    python -B verify_release.py $out

依赖 Python 3.10+、Go 1.24+ 及旧内核所需的 Go 1.23.12 工具链、LuaJIT 或 texluajit，以及带 unzip、sha256sum 和 base64 的 POSIX shell。Windows 可用 Git Bash。最后一个参数只需 KOReader 的机型定义源码。测试使用虚构编号和临时存储目录，不读取真机序列号。

通用包共享相同文件，只把目标机型需要的差异文件移入安装目录，安装前校验整个压缩包和选定版本的所有文件，同时生成独立可选的 `KOReadOS-KUAL-entry.zip`。探测器依赖 KOReader 当前的设备表格式。表结构不匹配或机型未知时停止安装。新机型必须先补充设备配置、识别和回归测试。
