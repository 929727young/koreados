"""Build only the manual-launch PW6 release. Run with Python 3.10+ and Go 1.24+."""
import hashlib, os, subprocess, tempfile, zipfile, shutil
from pathlib import Path
base=Path(__file__).resolve().parent
os.chdir(base)
out=base.parent/'release'/'koreados-9.3.8-universal03'
out.mkdir(exist_ok=True,parents=True)
go=shutil.which("go") or str(base.parent/'pw-kit/tools/go/bin/go.exe')
env=dict(os.environ,GOOS='linux',GOARCH='arm',GOARM='7',CGO_ENABLED='0',GOPROXY='off',GOTOOLCHAIN='local',GOWORK='off')
if not shutil.which("go"): env["GOROOT"]=str(Path(go).parents[1])
target=out/'KOReadOS-9.3.8-PW6-r2.zip'
with tempfile.TemporaryDirectory() as temp:
    staging=Path(temp)
    files=Path('files.txt').read_text().splitlines()
    for name in files:
        assert name.startswith("KIOS/") or name=="documents/KIOS.sh"
        assert ".." not in Path(name).parts
        to=staging/name
        to.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(Path('install')/name,to)
    for src,name in [('LICENSE','KIOS/LICENSE'),('NOTICE','KIOS/NOTICE'),
                     ('src/cloud/CERTIFI-LICENSE.txt','KIOS/CERTIFI-LICENSE.txt')]:
        shutil.copyfile(base/src,staging/name)
        files.append(name)
    for mod,dst in [('phone','KIOS/phone/receive'),('shelf','KIOS/BookArt/shelf'),('cloud','KIOS/reader-v4/pwcloud63')]:
        (staging/dst).parent.mkdir(parents=True,exist_ok=True)
        subprocess.run([go,'build','-trimpath','-buildvcs=false','-ldflags=-s -w -buildid=','-o',str(staging/dst),'.'],env=env,cwd='src/'+mod,check=True)
        data=(staging/dst).read_bytes()
        assert data[:6]==b'\x7fELF\x01\x01' and data[18:20]==b'\x28\x00'
        files.append(dst)
    with zipfile.ZipFile(target,'w') as z:
        for name in sorted(files):
            data=(staging/name).read_bytes()
            assert all(x not in data for x in [b'PW6Lab/',b'PWAuto.sh',b'BOOT_GUARD',b'D:\\kindle',b'C:\\Users\\',b'PRIVATE KEY-----']),name
            info=zipfile.ZipInfo(name,(2026,12,29,0,0,0))
            info.create_system=3
            info.external_attr=(0o100755 if name.endswith(('.sh','/receive','/shelf','/pwcloud63')) else 0o100644)<<16
            z.writestr(info,data,compress_type=zipfile.ZIP_DEFLATED,compresslevel=9)
    with zipfile.ZipFile(target) as z:
        assert z.testzip() is None and set(z.namelist())==set(files)
        assert all(z.read(f)==(staging/f).read_bytes() for f in files)
digest=hashlib.sha256(target.read_bytes()).hexdigest()
target.with_suffix('.zip.sha256').write_text(f"{digest}  {target.name}\n",encoding='ascii')
shutil.copyfile(base/'install/KIOS/README.txt',out/'先读我.txt')
shutil.copyfile(base/'分享文案.txt',out/'分享文案.txt')
print(target,len(files),target.stat().st_size,digest)
