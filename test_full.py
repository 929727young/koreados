"""Exercise only an isolated imitation of the Kindle user drive."""
import shutil, subprocess, tempfile, zipfile, os
from pathlib import Path
from make_full import build, setup, archive
shell = r"C:\Program Files\Git\bin\sh.exe" if os.name=="nt" else "/bin/sh"
build()
with tempfile.TemporaryDirectory() as td:
    root=Path(td)
    docs=root/"documents"
    docs.mkdir()
    (docs/"book.epub").write_bytes(b"keep")
    src=docs/setup.name
    shutil.copyfile(setup,src)
    header=setup.read_bytes().split(b"\nexit 1\n",1)[0].decode()+"\nexit 1\n"
    assert header.count("cd /mnt/us ") == 1
    header=header.replace("cd /mnt/us ","cd . ").replace("/var/local/system/userpasswdenabled","passcode")
    header=header.replace("exec /bin/sh documents/KIOS.sh","test -s documents/KIOS.sh && echo launch > first-launch; exit 0")
    header=header.replace("/var/tmp/pw6lab-reader.lock","reader.lock")
    def test(msg,ok=False,code=header):
        (root/"runner.sh").write_bytes(code.encode())
        r=subprocess.run([shell,"runner.sh"],cwd=root,capture_output=True,text=True,timeout=60)
        assert (r.returncode==0)==ok and msg in r.stdout,(r.returncode,r.stdout,r.stderr)
        assert not list(root.glob(".koreados-full-914.tmp"))
        assert (docs/"book.epub").read_bytes()==b"keep"
        print("PASS",msg)
    test("KOReader required")
    ko=root/"koreader"
    ko.mkdir()
    (ko/"luajit").write_text("#!/bin/sh\n")
    (ko/"luajit").chmod(0o755)
    (ko/"reader.lua").write_text("#!/bin/sh\n")
    (ko/"koreader.sh").write_text("#!/bin/sh\n")
    old=ko/"plugins/kindlemtp.koplugin"
    old.mkdir(parents=True)
    (old/"main.lua").write_bytes(b"untouched")
    (root/"reader.lock").touch()
    test("Exit reader first")
    (root/"reader.lock").unlink()
    (root/"passcode").touch()
    test("Device passcode")
    (root/"passcode").unlink()
    (root/"PW6Lab").mkdir()
    (root/"PW6Lab/AUTO_HOME.txt").touch()
    test("Existing install")
    (root/"PW6Lab/AUTO_HOME.txt").unlink()
    (docs/"KIOS.sh").write_bytes(b"old")
    test("Existing install")
    assert (docs/"KIOS.sh").read_bytes()==b"old"
    (docs/"KIOS.sh").unlink()
    with src.open("r+b") as f:
        f.truncate(src.stat().st_size//2)
        f.seek(0,2)
        f.write(b'!')
    test("Incomplete package")
    assert not (root/"KIOS").exists() and not (docs/"KIOS.sh").exists()
    shutil.copyfile(setup,src)
    with src.open("r+b") as f:
        f.seek(-2048,2)
        at=f.tell()
        before=f.read(1)
        assert before != b"\n"
        f.seek(at)
        f.write(b"A" if before!=b"A" else b"B")
    test("Bad checksum")
    assert not (root/"KIOS").exists()
    shutil.copyfile(setup,src)
    full=header+setup.read_bytes().split(b"\nexit 1\n",1)[1].decode()
    test("Cannot install launcher",False,header.replace('mv "$stage/documents/KIOS.sh" documents/KIOS.sh','false'))
    assert not (root/"KIOS").exists() and not (docs/"KIOS.sh").exists()
    assert not (root/"first-launch").exists()
    (root/"book/keep.epub").write_bytes(b"book")
    test("Installed",True,full)
    assert (root/"first-launch").read_text().strip()=="launch"
    assert (root/"book/keep.epub").read_bytes()==b"book"
    assert (old/"main.lua").read_bytes()==b"untouched"
    assert not (root/"KIOS/.full-installing").exists()
    assert (root/"KIOS/reader-v4/desk69.lua").read_text(encoding="utf8").count("/mnt/us/KIOS/usb/kindlemtp.koplugin/")==2
    with zipfile.ZipFile(archive) as z:
        for n in z.namelist():
            assert (root/n).read_bytes()==z.read(n),n
        print("PASS",len(z.namelist()),"files")
    assert not src.exists()
    shutil.copyfile(setup,src)
    (root/"KIOS/reader-v4/reader.log").write_bytes(b"keep")
    test("Existing install")
    assert src.exists()
    assert (root/"KIOS/reader-v4/reader.log").read_bytes()==b"keep"
