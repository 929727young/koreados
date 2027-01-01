from pathlib import Path
from tempfile import TemporaryDirectory
from subprocess import run
from shutil import which
from zipfile import ZipFile
from hashlib import sha256
import sys
from build import NAME, HERE

out = Path(sys.argv[1]) / NAME
assert sha256(out.read_bytes()).hexdigest() == out.with_suffix(".zip.sha256").read_text().split()[0]
with TemporaryDirectory() as tmp, ZipFile(out) as z:
    assert z.testzip() is None
    assert len(z.namelist()) == len(set(z.namelist()))
    z.extractall(tmp)
    shell = which("sh") or "C:/Program Files/Git/bin/sh.exe"
    run([shell, "-n", "documents/KIOS.sh"], cwd=tmp, check=True)
    runner = z.read("KIOS/BookArt/run.sh").decode()
    assert b"go1.23.12" in z.read("KIOS/BookArt/shelf-legacy")
    # Never execute ARM helpers on the host. Test the packaged dispatch instead.
    dispatch = runner.split('cd /mnt/us/KIOS/BookArt\n')[1].split('[ -x')[0]
    for version, expected in [("3.0.35-lab126","shelf-legacy"),("3.1.2","shelf-legacy"),
                              ("3.10.1","shelf"),("5.15.2","shelf")]:
        script = 'uname() { echo '+version+'; }\n'+dispatch+'[ "$helper" = "./'+expected+'" ]\n'
        run([shell,"-s"],input=script.encode(),cwd=tmp,check=True)
    print("PASS: packaged legacy and modern shelf dispatch", flush=True)
    root = Path(tmp)/"KIOS/reader-v4"
    launcher=z.read("documents/KIOS.sh").decode()
    assert "pause_service volumd" in launcher and "resume_services" in launcher
    assert sum(line.strip()=="go_home" for line in launcher.splitlines())==3
    helpers=launcher.split("unset LD_PRELOAD",1)[0]
    helpers=helpers.replace("/etc/upstart/kppmainapp.conf","./fake-kpp.conf")
    run([shell,"-s"],input=(helpers+"\n"+(HERE/"service-test.sh").read_text()).encode(),cwd=tmp,check=True)
    assert "power:setIntensity(value)" in (root/"controls66.lua").read_text(encoding="utf8")
    assert "usbWorker" not in (root/"desk69.lua").read_text(encoding="utf8")
    lua = which("texluajit") or which("luajit")
    run([lua, str(HERE/"test.lua"), *sorted(p.name for p in root.glob("*.lua"))],
        cwd=root, check=True)

    # Exercise the existing desktop scenarios through physical KPW3 touches.
    preview = (HERE.parent/"preview84.lua").read_text(encoding="utf8")
    preview = preview.replace("install/KIOS/reader-v4", "KIOS/reader-v4")
    preview = preview.replace("local opened", """
local native=package.loaded["ui/uimanager"]
native.show=nop
B.new=function() return b end
b.fill=nop
local screen={getWidth=function() return 1072 end,getHeight=function() return 1448 end}
local port=dofile(dir.."/viewport.lua").open({model="KindlePaperWhite3",screen=screen},
    native,B,package.loaded["ui/geometry"])
package.loaded["kios/test-ui"]=port.ui
local opened""")
    preview = preview.replace("ctrl.stats.bad=false", "port.ui:show(desk);ctrl.stats.bad=false")
    preview = preview.replace("desk:paintTo(b)", "desk:paintTo({blitFrom=nop})")
    preview = preview.replace("pos={x=x,y=y}", "pos={x=math.floor(x*1072/1272),y=math.floor(y*1448/1696)}")
    (Path(tmp)/"preview.lua").write_text(preview, encoding="utf8")
    run([lua, "preview.lua"], cwd=tmp, check=True)
