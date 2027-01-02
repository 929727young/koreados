"""python build.py /path/to/KOReadOS-KPW3-community-v3.zip /path/to/out"""
from hashlib import sha256
from pathlib import Path
import sys
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

HERE = Path(__file__).resolve().parent
BASE = "b45ed612d70803b0280ae691021a98af7a97b74a1d858b172f5e03e8d5ae90b2"
NAME = "KOReadOS-9.4.0-KPW3-beta2.zip"
READER = "KIOS/reader-v4/"


def build(original, out):
    if sha256(original.read_bytes()).hexdigest() != BASE:
        raise ValueError("Expected the original community v3 full ZIP")
    with ZipFile(original) as z:
        files = {n: z.read(n) for n in z.namelist()}
    del files["KIOS/phone/receive"]
    for name in ("pwcloud63", "legado63.lua", "phone91.lua", "download69.lua", "prose.css"):
        del files[READER + name]
    # Only these sources are eligible for inclusion. Never scan device storage.
    names = "bookmarks65 comic69 controls66 desk69 engine files69 quick83 reader70 session65 shot65 sync41"
    for name in ["documents/KIOS.sh"] + [READER + n + ".lua" for n in names.split()]:
        if name not in files:
            raise ValueError(name)
        files[name] = (HERE / "install" / name).read_bytes().replace(b"\r\n", b"\n")
    files[READER + "viewport.lua"] = (HERE.parents[2] / "experimental/viewport.lua").read_bytes().replace(b"\r\n", b"\n")
    files["KIOS/README.txt"] = (HERE / "README.md").read_bytes().replace(b"\r\n", b"\n")
    out.mkdir(exist_ok=True, parents=True)
    target = out / NAME
    with ZipFile(target, "w") as z:
        for name, data in sorted(files.items()):
            if any(x in data for x in (b"/mnt/us/PW6Lab", b"startup70.sha256", b"usbWorker", b"manualUSB")):
                raise ValueError(name)
            item = ZipInfo(name)
            item.create_system = 3
            item.external_attr = (0o100755 if name.endswith((".sh", "/shelf", "/shelf-legacy")) else 0o100644) << 16
            z.writestr(item, data, compress_type=ZIP_DEFLATED, compresslevel=9)
    with ZipFile(target) as z:
        if z.testzip() or len(z.namelist()) != 46 or any(z.read(k) != v for k, v in files.items()):
            raise ValueError("ZIP verification failed")
    result = sha256(target.read_bytes()).hexdigest() + "  " + NAME + "\n"
    (out / "SHA256SUMS.txt").write_bytes(result.encode("ascii"))
    print(result)


if __name__ == "__main__":
    build(*map(Path, sys.argv[1:]))
