"""Exercise the real local HTTP service against desk69.lua and a synthetic filesystem."""
from pathlib import Path
import json, os, shutil, subprocess, sys, tempfile, threading, time
base=Path(__file__).resolve().parent
go=shutil.which("go") or str(base.parent/'pw-kit/tools/go/bin/go.exe')
dkjson=base.parent/'pw-kit/baseline/engine/common/dkjson.lua'
env=dict(os.environ,GOPROXY='off',GOWORK='off',GOTOOLCHAIN='local',KIOS_WEB_TEST="fixture")
if not shutil.which("go"):env["GOROOT"]=str(Path(go).parents[1])
out=Path(sys.argv[1]).resolve()
out.mkdir(parents=True,exist_ok=True)
with tempfile.TemporaryDirectory() as temp:
    tmp=Path(temp)
    (tmp/'test-only').touch()
    reader=tmp/'install/KIOS/reader-v4'
    source=Path(sys.argv[2]).resolve() if len(sys.argv)>2 else base/'install/KIOS/reader-v4'
    reader.mkdir(parents=True)
    for rel in (base/'files.txt').read_text().splitlines():
        if rel.startswith("KIOS/reader-v4/") and rel.endswith(".lua"):
            shutil.copyfile(source/Path(rel).name,reader/Path(rel).name)
    run=tmp/'phone-test.exe'
    subprocess.run([go,'test','-c','-o',str(run),'.'],cwd=base/'src/phone',env=env,check=True)
    lua=subprocess.Popen(['texluajit',str(base/'phone-test.lua'),str(dkjson),'web'],cwd=tmp,stdin=subprocess.PIPE,stdout=subprocess.PIPE)
    server=None
    stop=threading.Event()
    def pump():
        while not stop.wait(.09):
            try:
                lua.stdin.write(b"tick\n")
                lua.stdin.flush()
            except (BrokenPipeError,ValueError,OSError):
                break
    try:
        assert lua.stdout.readline().strip()==b'WEB_READY'
        us=tmp/'local/mnt/us'
        for name in ['世界文学','远方的灯塔.epub','在山与海之间.epub','秋日随笔.epub','星空与潮汐.pdf','旅行笔记.epub']:
            p=us/'book'/name
            if not p.suffix:p.mkdir()
            else:p.write_bytes(b"Fake book\n"*1000)
        server=subprocess.Popen([str(run),'-test.run=^TestWebPreview$','-test.v','-test.timeout=180s'],cwd=tmp,env=env,stdout=subprocess.PIPE)
        assert b'TestWebPreview' in server.stdout.readline()
        addr=server.stdout.readline().decode().strip().split()
        assert len(addr)==2 and addr[0]=="LOCAL" and addr[1].startswith('127.0.0.1:')
        state=tmp/'local/transfer.json'
        for i in range(120):
            if state.is_file():break
            time.sleep(.025)
        link='http://'+addr[1]+'/'+json.loads(state.read_bytes())['Key']
        thread=threading.Thread(target=pump,daemon=True)
        thread.start()
        subprocess.run(['node',str(base/'webcheck.cjs'),link,str(out)],cwd=tmp,env=env,check=True,timeout=125)
        lab=us/'KIOS/reader-v4'
        new='/mnt/us/book/History/Moved.epub'
        assert (us/'book/History/Moved.epub').read_bytes()==b'PK\x03\x04data'
        assert (us/'book/History/Moved.sdr/metadata.epub.lua').read_text().find(new)>=0
        assert (us/'documents/launcher.sh').read_bytes()==b'protected'
        assert json.loads((lab/'highlights65.json').read_bytes())[new][0]['text']=='kept'
        assert json.loads((lab/'reading84.json').read_bytes())['days']['2022-06-15']['books'][new]['seconds']==545
        assert [p.read_bytes() for p in (lab/'books').glob('*.pos')]==[b'part-3']
        print("PASS web to disk round-trip, sidecars, positions, highlights and historical stats")
    finally:
        stop.set()
        if lua.poll() is None:
            try:
                lua.stdin.write(b"exit\n");lua.stdin.close()
                lua.wait(5)
            except (subprocess.TimeoutExpired,OSError):lua.kill();lua.wait()
        if server:
            try:server.wait(4)
            except subprocess.TimeoutExpired:server.kill();server.wait()
            print(server.stdout.read().decode(errors='replace').strip()[-250:])
    assert lua.returncode==server.returncode==0
