from pathlib import Path
import subprocess, shutil, tempfile, zipfile, os
assert os.name=='nt'
base=Path(__file__).resolve().parent
archive=base.parent/'release/koreados-9.3.8-universal03/KOReadOS-9.3.8-PW6-r2.zip'
if os.environ.get('KOREADOS_TEST_FULL')=='1':
    archive=base.parent/'release/koreados-9.3.4-full1/koreados-9.3.4-full1-PW6.zip'
sh=r'C:\Program Files\Git\bin\sh.exe'
def run(*args): subprocess.run(args,cwd=tmp,timeout=20,check=True)
with tempfile.TemporaryDirectory() as folder:
    tmp=Path(folder)
    us=tmp/'install'
    with zipfile.ZipFile(archive) as z: z.extractall(us)
    assert (us/'KIOS/phone/receive').read_bytes().startswith(b'\x7fELF')
    for src,dst in [('LICENSE','LICENSE'), ('NOTICE','NOTICE'),
                    ('src/cloud/CERTIFI-LICENSE.txt','CERTIFI-LICENSE.txt')]:
        assert (us/'KIOS'/dst).read_bytes()==(base/src).read_bytes(), dst
    assert 'SPDX-License-Identifier: AGPL-3.0-or-later' in (us/'KIOS/NOTICE').read_text(encoding='utf8')
    desk=(us/'KIOS/reader-v4/desk69.lua').read_text(encoding='utf8')
    assert '/mnt/us/KIOS/phone/receive' in desk and 'BookBridge' not in desk
    shutil.copy(base/'library.lua',tmp)
    run('texluajit','library.lua')
    shutil.copy(base/'links-test.lua',tmp)
    run('texluajit','links-test.lua')
    shutil.copy(base/'trash-test.lua',tmp)
    run('texluajit','trash-test.lua')
    shutil.copy(base/'memory-test.lua',tmp)
    run('texluajit','memory-test.lua')
    shutil.copy(base/'ui83-test.lua',tmp)
    run('texluajit','ui83-test.lua')
    shutil.copy(base/'wake-test.lua',tmp)
    run('texluajit','wake-test.lua')
    shutil.copy(base/'ahead-test.lua',tmp)
    run('texluajit','ahead-test.lua')
    shutil.copy(base/'covers-test.lua',tmp)
    run('texluajit','covers-test.lua')
    shutil.copy(base/'feedback-test.lua',tmp)
    run('texluajit','feedback-test.lua')
    shutil.copy(base/'notes-crosspage-test.lua',tmp)
    run('texluajit','notes-crosspage-test.lua',str(base/'tests/vendor/dkjson.lua'))
    with tempfile.TemporaryDirectory() as sandbox:
        sandbox=Path(sandbox)
        (sandbox/'test-only').touch()
        shutil.copytree(us/'KIOS/reader-v4',sandbox/'install/KIOS/reader-v4')
        subprocess.run(['texluajit',str(base/'phone-test.lua'),str(base/'tests/vendor/dkjson.lua')],cwd=sandbox,timeout=30,check=True)
    shutil.copy(base/'preview84.lua',tmp)
    run('texluajit','preview84.lua')
    shutil.copy(base/'v90-test.lua',tmp)
    run('texluajit','v90-test.lua',str(base/'tests/vendor/dkjson.lua'))
    shutil.copy(base/'home84-test.lua',tmp)
    run('texluajit','home84-test.lua',str(base/'tests/vendor/dkjson.lua'))
    # Earlier stats tests write fixtures. Exercise the reader on a separate empty runtime.
    with tempfile.TemporaryDirectory() as fresh:
        fresh=Path(fresh)
        with zipfile.ZipFile(archive) as z: z.extractall(fresh/'install')
        (fresh/'install/KIOS/reader-v4/books').mkdir()
        subprocess.run(['texluajit',str(base/'journey90.lua'),str(base/'tests/vendor/dkjson.lua')],cwd=fresh,timeout=20,check=True)
    (tmp/'syntax.lua').write_text(''.join('assert(loadfile("'+p.relative_to(tmp).as_posix()+'"))\n' for p in us.rglob('*.lua')))
    run('texluajit','syntax.lua')
    for script in us.rglob('*.sh'): run(sh,'-n',str(script))
    source=(us/'documents/KIOS.sh').read_text()
    assert all(v not in source for v in ['mount ','/etc/init/','/etc/upstart/pw','/etc/rc','PWAuto','launch70','AUTO_FAILED','/mnt/us/applications/'])
    source=source.replace('/mnt/us','$TEST_US').replace('/var/tmp/','$TEST_US/tmp/').replace('/var/local/','$TEST_US/local/').replace('/dev/fb0','$TEST_US/fb').replace('/sbin/reboot','false')
    source=source.replace('cd $TEST_US\n',"""TEST_US="$PWD/install"
pidof() { return 1; }
eips() { :; }
initctl() { :; }
lipc-set-prop() { echo "$@" >> "$TEST_US/events"; }
cd $TEST_US
""")
    source=source.replace('"$lock/reader.lua" "$lab" "$book" >>','/bin/sh ./luajit "$lock/reader.lua" "$lab" "$book" >>')
    (tmp/'test.sh').write_text(source,newline='\n')
    (us/'tmp').mkdir()
    def launch(code):
        p=subprocess.run([sh,'test.sh'],cwd=tmp,capture_output=True,timeout=12)
        assert p.returncode==code,(p.stdout,p.stderr)
        assert not (us/'tmp/pw6lab-reader.lock').exists()
        return p.stderr
    assert b'KOReader required' in launch(1)
    ko=us/'koreader'
    ko.mkdir()
    (ko/'reader.lua').touch()
    (ko/'luajit').write_text('#!/bin/sh\ntouch "$KIOS_READY"\nexit 0\n',newline='\n')
    (us/'local/system').mkdir(parents=True)
    pin=us/'local/system/userpasswdenabled'
    pin.touch()
    assert b'passcode' in launch(1)
    pin.unlink()
    assert not (us/'events').exists()
    for name in ('calendar90.lua','catalog90.lua','covers91.lua','maintenance91.lua','phone91.lua','runtime914.lua'):
        needed=us/'KIOS/reader-v4'/name
        saved=needed.read_bytes()
        needed.unlink()
        assert b'Copy the complete KIOS folder' in launch(1)
        needed.write_bytes(saved)
    launch(0)
    assert (us/'book').is_dir()
    (ko/'luajit').write_text('#!/bin/sh\nexit 1\n',newline='\n')
    launch(1)
    events=(us/'events').read_text()
    assert events.count('disableEnablePillow enable')==events.count('KPP_HOME')==2,events
    print('PASS shell, Lua, missing runtime, passcode, fresh launch, failure cleanup and native return')
