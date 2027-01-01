"""Repack the pinned community overlay without executing any of its code."""
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
import sys

BASE = "2b65f5d26940d916a39b8881a3e16d0e4637e9bf979fa2e983dd3f7e4b264bc6"
MOD = "5dc55e4996a51565872870890ccd1585b37e13bd607eabb380d13c3e33ef225b"
PREFIX = "KOReadOS-KPW3-mod-v3/"

def build(base, mod, out):
    if sha256(base.read_bytes()).hexdigest()!=BASE or sha256(mod.read_bytes()).hexdigest()!=MOD:
        raise ValueError("Expected original multi-testing03 and KPW3-mod-v3 ZIPs")
    out.mkdir(parents=True,exist_ok=True)
    target=out/"KOReadOS-KPW3-community-v3.zip"
    source=out/"KOReadOS-KPW3-mod-v3.zip"
    with ZipFile(base) as upstream, ZipFile(mod) as overlay:
        files={n:upstream.read(n) for n in upstream.namelist()}
        for line in overlay.read(PREFIX+"MANIFEST.sha256").decode().splitlines():
            digest,name=line.split(" *")
            data=overlay.read(PREFIX+name)
            if not name.startswith("files/") or sha256(data).hexdigest()!=digest:
                raise ValueError(name)
            files[name[6:]]=data
    files["KIOS/README.txt"]=Path(__file__).with_name("README.md").read_bytes().replace(b"\r\n",b"\n")
    with ZipFile(target,"w") as z:
        for n,data in sorted(files.items()):
            info=ZipInfo(n)
            info.create_system=3
            info.external_attr=(0o100755 if n.endswith((".sh","/shelf","/shelf-legacy","/pwcloud63","/receive")) else 0o100644)<<16
            z.writestr(info,data,compress_type=ZIP_DEFLATED,compresslevel=9)
    with ZipFile(target) as z:
        if len(z.namelist())!=52 or z.testzip() or any(z.read(n)!=data for n,data in files.items()):
            raise ValueError("Repack verification failed")
    if mod.resolve()!=source.resolve():
        source.write_bytes(mod.read_bytes())
    sums="".join(sha256(p.read_bytes()).hexdigest()+"  "+p.name+"\n" for p in (target,source))
    (out/"SHA256SUMS.txt").write_bytes(sums.encode())
    print(sums)

if __name__=="__main__":
    build(*map(Path,sys.argv[1:]))
