"""Create the offline full variant of the PW6 9.3.4 release."""
import base64, hashlib, shutil, zipfile, urllib.request
from pathlib import Path

base = Path(__file__).resolve().parent
out = base.parent / "release/koreados-9.3.4-full1"
archive = out / "koreados-9.3.4-full1-PW6.zip"
setup = out / "koreados-Full.sh"

def sha(data):
    return hashlib.sha256(data).hexdigest()

def fetch(p, url, digest):
    if not p.exists():
        # Reuse already-verified local upstream cache from 9.1.4-full1 if present
        cached = out.parent / "koreados-9.1.4-full1" / p.name
        if cached.exists() and sha(cached.read_bytes()) == digest:
            shutil.copyfile(cached, p)
        else:
            with urllib.request.urlopen(url, timeout=90) as r:
                data = r.read()
            if sha(data) != digest:
                raise ValueError("Unexpected download " + p.name)
            p.write_bytes(data)
    if sha(p.read_bytes()) != digest:
        raise ValueError("Unexpected input " + p.name)
    return p

def build():
    out.mkdir(parents=True, exist_ok=True)
    original = out.parent / "koreados-9.3.4-preview1/koreados-9.3.4-PW6.zip"
    if not original.exists():
        raise FileNotFoundError(f"Run python build.py first to build {original}")
    upstream = "https://github.com/danihrndzld/kindlemtp.koplugin"
    plugin = fetch(
        out / "mtp.zip",
        upstream + "/releases/download/v1.1.0/kindlemtp.koplugin.zip",
        "63677061b6d619b9df06bfac880896e554baa43826c76083dc4fa98a2b466a5b",
    )
    source = fetch(
        out / "mtp-src.zip",
        "https://codeload.github.com/danihrndzld/kindlemtp.koplugin/zip/refs/tags/v1.1.0",
        "2e08d5612514b791a11603fa6a0d2d1a427000a8335b9f1c15c4e08a90aaabd9",
    )
    with zipfile.ZipFile(original) as z:
        data = {n: z.read(n) for n in z.namelist()}
    desk = "KIOS/reader-v4/desk69.lua"
    old = b"/mnt/us/koreader/plugins/kindlemtp.koplugin/"
    if data[desk].count(old) != 2:
        raise ValueError(f"Unexpected USB paths count={data[desk].count(old)}")
    data[desk] = data[desk].replace(old, b"/mnt/us/KIOS/usb/kindlemtp.koplugin/")
    readme = "KIOS/README.txt"
    data[readme] = (
        data[readme]
        .decode()
        .replace("9.3.4 预览版 01", "9.3.4 全量预览 01")
        .replace("内置 USB 模式依赖另装 KindleMTP。", "本包已附 KindleMTP 1.1.0，独立存放于 KIOS/usb，无需另装。")
        .replace("已装 KindleMTP 时，", "")
        .encode()
    )
    with zipfile.ZipFile(plugin) as z, zipfile.ZipFile(source) as src:
        prefix = "kindlemtp.koplugin-1.1.0/"
        for f in ("_meta.lua", "main.lua", "kindlemtp_core.lua", "bin/kindlemtp-ipcf"):
            n = "kindlemtp.koplugin/" + f
            if z.read(n) != src.read(prefix + n):
                raise ValueError("MTP code mismatch")
            data["KIOS/usb/" + n] = z.read(n)
        data["KIOS/usb/LICENSE"] = src.read(prefix + "LICENSE")
    data["KIOS/usb/kindlemtp-v1.1.0-source.zip"] = source.read_bytes()
    data["KIOS/usb/README.txt"] = (
        "KindleMTP v1.1.0 by danihrndzld and contributors. AGPL-3.0.\n"
        + upstream
        + "\nOriginal plugin and corresponding source archive included.\n"
    ).encode()
    for name in ("LICENSE", "NOTICE"):
        data["KIOS/" + name] = (base / name).read_bytes()
    data["KIOS/CERTIFI-LICENSE.txt"] = (base / "src/cloud/CERTIFI-LICENSE.txt").read_bytes()
    with zipfile.ZipFile(archive, "w") as z:
        for n, b in sorted(data.items()):
            i = zipfile.ZipInfo(n, (2026, 12, 31, 0, 0, 0))
            i.create_system = 3
            i.external_attr = (
                0o100755
                if n.endswith((".sh", "/shelf", "/receive", "/pwcloud63", "/kindlemtp-ipcf"))
                else 0o100644
            ) << 16
            z.writestr(i, b, compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    payload = archive.read_bytes()
    hashes = "\n".join(sha(data[n]) + "  " + n for n in sorted(data))
    header = (
        (base / "full.sh.in")
        .read_text(encoding="utf8")
        .replace("@ZIP@", sha(payload))
        .replace("@HASHES@", hashes)
        .rstrip()
        + "\n"
    )
    header = header.replace("@LINE@", str(header.count("\n") + 1))
    setup.write_bytes(header.encode("ascii") + base64.encodebytes(payload))
    # Also copy standard 9.3.4 ZIP alongside for one-stop Release checksums
    std_copy = out / original.name
    shutil.copyfile(original, std_copy)
    (out / "SHA256SUMS.txt").write_bytes(
        "".join(sha(p.read_bytes()) + "  " + p.name + "\n" for p in (setup, archive, std_copy)).encode()
    )
    print(len(data), setup.name, setup.stat().st_size, sha(setup.read_bytes()))
    print("FULL_ZIP", archive.name, archive.stat().st_size, sha(archive.read_bytes()))
    print("STD_ZIP ", std_copy.name, std_copy.stat().st_size, sha(std_copy.read_bytes()))

if __name__ == "__main__":
    build()
