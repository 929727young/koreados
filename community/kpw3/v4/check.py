"""Run against the ZIP, no device or executable ARM files needed."""
from pathlib import Path
from hashlib import sha256
from zipfile import ZipFile
from tempfile import TemporaryDirectory
from subprocess import run
from shutil import which
import json
import sys
import xml.etree.ElementTree as ET

here = Path(__file__).resolve().parent
repo = here.parents[2]
lua = which("texluajit") or which("luajit")
shell = which("sh") or "C:/Program Files/Git/bin/sh.exe"
archive = Path(sys.argv[1])
entries = (archive.parent/"SHA256SUMS.txt").read_text().splitlines()
assert [row for row in entries if row.endswith("  "+archive.name)] == [sha256(archive.read_bytes()).hexdigest()+"  "+archive.name]
with TemporaryDirectory() as tmp, ZipFile(archive) as z:
    tmp = Path(tmp)
    assert len(z.namelist()) == len(set(z.namelist())) == 46 and z.testzip() is None
    assert z.getinfo("documents/KIOS.sh").external_attr >> 16 & 0o111
    z.extractall(tmp/"install")
    ext = tmp/"install/extensions/KOReadOS"
    menu = ext/ET.parse(ext/"config.xml").findtext("menus/menu")
    assert json.loads(menu.read_text())["items"][0]["items"][0]["action"] == "/mnt/us/documents/KIOS.sh"
    root = tmp/"install/KIOS/reader-v4"
    (root/"books").mkdir()
    for script in (tmp/"install").rglob("*.sh"):
        run([shell,"-n",str(script)],check=True)
    for path in root.glob("*.lua"):
        code = path.read_text(encoding="utf8")
        for removed in ["usbWorker", "pwcloud63", "phone91.lua", "download69.lua", "legado63.lua"]:
            assert removed not in code, (path,removed)
    run([lua,str(repo/"experimental/test.lua"),*[p.name for p in root.glob("*.lua")]],cwd=root,check=True)
    run([lua,str(here/"features-test.lua"),root.as_posix()],cwd=tmp,check=True)
    run([lua,str(here/"journey-test.lua"),str(repo/"tests/vendor/dkjson.lua")],cwd=tmp,check=True)
    run([lua,str(here/"routing-test.lua")],cwd=tmp,check=True)
