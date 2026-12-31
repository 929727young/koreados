"""Exercise only an isolated imitation of the Kindle user drive."""
import shutil, subprocess, tempfile, zipfile, os
from pathlib import Path
from make_setup import build, setup, archive
shell = r"C:\Program Files\Git\bin\sh.exe" if os.name=="nt" else "/bin/sh"
build()
with tempfile.TemporaryDirectory() as td:
    root=Path(td)
    docs=root/"documents"
    docs.mkdir()
    (docs/"book.epub").write_bytes(b"keep")
    src=docs/setup.name
    shutil.copyfile(setup,src)
    header=setup.read_bytes().split(b"exit 0\n",1)[0].decode()+"exit 0\n"
    assert header.count("cd /mnt/us ") == 1
    header=header.replace("cd /mnt/us ","cd . ").replace("/var/local/system/userpasswdenabled","passcode")
    def test(msg,ok=False,code=header):
        (root/"runner.sh").write_bytes(code.encode())
        r=subprocess.run([shell,"runner.sh"],cwd=root,capture_output=True,text=True,timeout=60)
        assert (r.returncode==0)==ok and msg in r.stdout,(r.returncode,r.stdout,r.stderr)
        assert not list(root.glob(".koreados-setup.*"))
        assert (docs/"book.epub").read_bytes()==b"keep"
        print("PASS",msg)
    test("KOReader required")
    ko=root/"koreader"
    ko.mkdir()
    (ko/"luajit").write_text("#!/bin/sh\n")
    (ko/"luajit").chmod(0o755)
    (ko/"reader.lua").write_text("#!/bin/sh\n")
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
    test("Incomplete setup file")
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
    full=header+setup.read_bytes().split(b"exit 0\n",1)[1].decode()
    test("Installed",True,full)
    with zipfile.ZipFile(archive) as z:
        for n in z.namelist():
            assert (root/n).read_bytes()==z.read(n),n
        print("PASS",len(z.namelist()),"files")
    (root/"KIOS/reader-v4/reader.log").write_bytes(b"keep")
    test("Existing install")
    assert (root/"KIOS/reader-v4/reader.log").read_bytes()==b"keep"
