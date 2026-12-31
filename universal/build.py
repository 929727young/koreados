"""Combine the two reviewed distributions, storing identical files only once."""
from pathlib import Path
from hashlib import sha256
from io import BytesIO
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
import base64
import sys

HERE=Path(__file__).resolve().parent
INSTALL="KOReadOS-Install.sh"
MULTI="KOReadOS-9.3.4-multi-testing03.zip"
FULL="905867f7e0df23e566380f5ead5fa210eaa71f3dd447af4ebbd8c8365f5b846a"

def digest(data):
    return sha256(data).hexdigest()

def files(path):
    with ZipFile(path) as z:
        return {name:z.read(name) for name in z.namelist()}

def build(full,out):
    if digest(full.read_bytes())!=FULL:
        raise ValueError("Use the published Full 1 PW6 ZIP")
    multi=out/MULTI
    if digest(multi.read_bytes())!=multi.with_suffix(".zip.sha256").read_text().split()[0]:
        raise ValueError("Multi ZIP checksum mismatch")
    bundles={"pw6":files(full),"multi":files(multi)}
    common={n:b for n,b in bundles["pw6"].items() if bundles["multi"].get(n)==b}
    buf=BytesIO()
    branches=[]
    with ZipFile(buf,"w") as z:
        def put(n,b):
            z.writestr(ZipInfo(n,(2026,12,31,0,0,0)),b,compress_type=ZIP_DEFLATED,compresslevel=9)
        for n,b in sorted(common.items()):
            put(n,b)
        for variant,content in bundles.items():
            lines=[variant+")"]
            sums=[]
            for n,b in sorted(content.items()):
                if not (n.startswith("KIOS/") or n=="documents/KIOS.sh") or ".." in n or not all(
                        c.isascii() and (c.isalnum() or c in "-_./") for c in n):
                    raise ValueError(n)
                if n not in common:
                    put(variant+"/"+n,b)
                    lines.extend([f'mkdir -p "{Path(n).parent.as_posix()}" || exit 1',
                                  f'mv "{variant}/{n}" "{n}" || exit 1'])
                sums.append(digest(b)+"  "+n)
            lines.extend(["sha256sum -c - <<'HASHES'",*sums,"HASHES",";;"])
            branches.extend(lines)
    payload=buf.getvalue()
    header=(HERE/"installer.sh.in").read_text(encoding="utf8").rstrip()+"\n"
    header=header.replace("@PROBE@",(HERE/"probe.lua").read_text().strip()).replace(
        "@VARIANTS@","\n".join(branches)).replace("@ZIP@",digest(payload))
    header=header.replace("@LINE@",str(header.count("\n")+1))
    (out/INSTALL).write_bytes(header.encode("ascii")+base64.encodebytes(payload))
    sums="".join(f"{digest((out/n).read_bytes())}  {n}\n" for n in (INSTALL,MULTI))
    (out/"SHA256SUMS.txt").write_bytes(sums.encode("ascii"))
    print(sums)

if __name__=="__main__":
    build(Path(sys.argv[1]),Path(sys.argv[2]))
