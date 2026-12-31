"""Test the actual installer with fake Kindle storage, never using hardware identifiers."""
from pathlib import Path
from tempfile import TemporaryDirectory
import shutil, subprocess, sys
from build import INSTALL, MULTI, files, HERE

full,out,device_source=map(Path,sys.argv[1:])
lua=shutil.which("texluajit") or shutil.which("luajit")
shell=shutil.which("sh") or "C:/Program Files/Git/bin/sh.exe"
setup=out/INSTALL
header=setup.read_bytes().split(b"\nexit 1\n",1)[0].decode()+"\nexit 1\n"
models={"B013ZZ":"KV","9054ZZ":"KV","G000G1":"KPW3","G000PP":"PW4",
        "G001Q0":"PW5","G001LG":"PW5SE","G0022D":"Basic4","G00A89":"Basic5","G0033W":"PW6"}
with TemporaryDirectory() as td:
    root=Path(td)
    docs=root/"documents"
    docs.mkdir()
    src=docs/INSTALL
    shutil.copyfile(setup,src)
    (docs/"keep.epub").write_bytes(b"keep")
    ko=root/"koreader"
    probe=header.split("<<'KOREADOS_PROBE'\n")[1].split("\nKOREADOS_PROBE")[0]
    probe=probe.replace("/proc/usid","fake-id")
    header=header.replace("cd /mnt/us ","cd . ").replace("/var/local/system/userpasswdenabled","passcode")
    header=header.replace("/var/tmp/pw6lab-reader.lock","reader.lock")
    header=header.replace("exec /bin/sh documents/KIOS.sh","echo launch > first-launch; exit 0")
    header=header.replace("/proc/usid","fake-id").replace("set -eu","set -eu\npidof() { return 1; }")
    header=header.replace("kernel=$(uname -r)",'kernel=$(cat fake-kernel)')
    (root/"fake-kernel").write_bytes(b"3.0.35-lab126")
    def run(message,code=header,ok=False):
        (root/"run.sh").write_bytes(code.encode())
        p=subprocess.run([shell,"run.sh"],cwd=root,capture_output=True,text=True,timeout=90)
        assert (p.returncode==0)==ok and message in p.stdout,(p.stdout,p.stderr)
        assert not (root/".koreados-universal-01.tmp").exists()
        assert (docs/"keep.epub").read_bytes()==b"keep"
        print("PASS",message,flush=True)
    run("KOReader required")
    ko.mkdir()
    driver=ko/"frontend/device/kindle/device.lua"
    driver.parent.mkdir(parents=True)
    shutil.copyfile(device_source,driver)
    (ko/"libs").mkdir()
    for f in ("reader.lua","koreader.sh","setupkoenv.lua","libs/libkoreader-cre.so","libs/libwrap-mupdf.so"):
        (ko/f).write_bytes(b"test")
    (ko/"luajit").write_bytes(('#!/bin/sh\ncat > probe.lua\nexec "'+Path(lua).as_posix()+'" probe.lua\n').encode())
    (ko/"luajit").chmod(0o755)
    (ko/"probe.lua").write_bytes(probe.encode())
    for fake,model in models.items():
        (ko/"fake-id").write_text(fake)
        p=subprocess.run([lua,"probe.lua"],cwd=ko,capture_output=True,text=True)
        assert p.returncode==0 and p.stdout.strip()==model,(model,p.stdout,p.stderr)
    print("PASS: 8 profiles against supplied KOReader device definitions")
    for bad in ("G003H2","G000GC","G00ZZZ","B00EZZ",""):
        (ko/"fake-id").write_text(bad)
        run("Unknown model")
    (ko/"fake-id").write_text("B013ZZ")
    (root/"reader.lock").touch()
    run("Exit reader first")
    (root/"reader.lock").unlink()
    (root/"passcode").touch()
    run("Device passcode")
    (root/"passcode").unlink()
    (root/"PW6Lab").mkdir()
    (root/"PW6Lab/AUTO_HOME.txt").touch()
    run("Existing install")
    (root/"PW6Lab/AUTO_HOME.txt").unlink()
    run("Need 150 MiB",header.replace("free=$(df -k . | awk 'END {print $(NF-2)}')","free=100"))
    with src.open("r+b") as f:
        f.seek(-2000,2)
        prev=f.read(1)
        f.seek(-1,1)
        f.write(b"A" if prev!=b"A" else b"B")
    run("Bad checksum")
    shutil.copyfile(setup,src)
    run("Cannot install launcher",header.replace('mv "$stage/documents/KIOS.sh" documents/KIOS.sh','false'))
    assert not (root/"KIOS").exists() and not (docs/"KIOS.sh").exists()
    (root/"book/keep.epub").write_bytes(b"book")
    for fake,kernel,archive in [("B013ZZ","3.0.35",out/MULTI),("G001Q0","4.9.0",out/MULTI),("G0033W","5.15.2",full)]:
        (ko/"fake-id").write_text(fake)
        (root/"fake-kernel").write_text(kernel)
        run(models[fake]+" installed",ok=True)
        assert not src.exists() and (root/"first-launch").exists()
        assert (root/"book/keep.epub").read_bytes()==b"book"
        expected=files(archive)
        actual={p.relative_to(root).as_posix() for p in (root/"KIOS").rglob("*") if p.is_file()}
        assert actual==set(expected)-{"documents/KIOS.sh"}
        for n,b in expected.items():
            assert (root/n).read_bytes()==b,n
        print("PASS: byte-for-byte",models[fake],len(expected),"files")
        shutil.copyfile(setup,src)
        run("Existing install")
        (root/"first-launch").unlink()
        (root/"KIOS").rename(root/("saved-"+fake))
        (docs/"KIOS.sh").rename(root/("saved-"+fake+".sh"))
