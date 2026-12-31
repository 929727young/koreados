"""Build an isolated test ZIP from the exact manual PW6 release."""
from pathlib import Path
from hashlib import sha256
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
import sys
import os
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
BASE = "9c732138814518653a1e4c14db28ea485d56ff0704b830e31393a6dc8a339c3b"
NAME = "KOReadOS-9.3.4-multi-testing03.zip"

def legacy_shelf():
    go = shutil.which("go") or str(HERE.parents[1]/"pw-kit/tools/go/bin/go.exe")
    env = dict(os.environ, GOTOOLCHAIN="go1.23.12", GOOS="linux", GOARCH="arm",
               GOARM="7", CGO_ENABLED="0", GOWORK="off")
    with tempfile.TemporaryDirectory() as tmp:
        target=Path(tmp)/"shelf"
        subprocess.run([go,"build","-trimpath","-buildvcs=false","-ldflags=-s -w -buildid=",
                        "-o",str(target),"."],cwd=HERE.parent/"src/shelf",env=env,check=True)
        data=target.read_bytes()
        if data[18:20]!=b"\x28\x00" or b"go1.23.12" not in data:
            raise ValueError("Wrong legacy shelf target")
        return data


def once(s, old, new):
    if s.count(old) != 1:
        raise ValueError("Unexpected release source: " + old)
    return s.replace(old, new)


def adapt(path, s):
    if path == "documents/KIOS.sh":
        s = once(s, "# Name: koreados", "# Name: KOReadOS 测试中")
        s = once(s, 'unset LD_PRELOAD', (HERE/"storage.sh").read_text(encoding="utf8")+"\nunset LD_PRELOAD")
        s = once(s, '''wm=$(pidof awesome || :)
        if [ -n "$wm" ]; then kill -STOP $wm || :; export AWESOME_STOPPED=yes; fi
        vm=$(pidof volumd || :)
        if [ -n "$vm" ]; then kill -STOP $vm || :; export VOLUMD_STOPPED=yes; fi''',
                 '''pause_service awesome || fail "Display busy"
        pause_service volumd || fail "USB storage busy"''')
        s = once(s, 'if [ -n "$vm" ]; then kill -CONT $vm 2>/dev/null || :; fi', '')
        s = once(s, 'if [ -n "$wm" ]; then kill -CONT $wm 2>/dev/null || :; fi', 'resume_services')
        s = once(s, 'trap - EXIT HUP INT TERM', "trap - EXIT\n            trap '' HUP INT TERM")
        s = once(s, 'rmdir "$lock" 2>/dev/null || :', 'rmdir "$lock" 2>/dev/null || :\n            trap - HUP INT TERM')
        s = once(s, 'if [ -n "$child" ]; then kill -TERM "$child" 2>/dev/null || :; wait "$child" 2>/dev/null || :; fi',
                 'stop_reader')
        s = once(s, '''if same_child; then
                    kill -TERM "$child" 2>/dev/null || :
                    sleep 2
                    if same_child; then kill -KILL "$child" 2>/dev/null || :; fi
                fi
                break''', 'exit 1')
        return once(s, 'for f in "$lab/reader70.lua"', 'for f in "$lab/compat.lua" "$lab/viewport.lua" "$lab/reader70.lua"')
    if path.endswith("/reader70.lua"):
        s = once(s, 'if dir then device.screen:setSwipeDirection(dir == "next") end',
                 '''if device.kiosMemory and device.kiosMemory.low then dir=nil end
                if dir then device.screen:setSwipeDirection(dir == "next") end''')
        s = once(s, 'UI:show(view, "full")', '''port:pageKeys(view,function()
            return leaving or suspended or s.mode~="read" or (links and links:active())
        end)
        UI:show(view, "full")''')
        s = once(s, 'local device, session, handoff, leaving', 'local device, session, handoff, leaving, port')
        s = once(s, '''local W, H = device.screen:getWidth(), device.screen:getHeight()
    assert(W == 1272 and H == 1696, "PW6 portrait required: " .. W .. "x" .. H)''',
                 '''port=dofile(root.."/viewport.lua").open(device,UI,BB,Geom)
    dofile(root.."/compat.lua").init(device)
    UI=port.ui
    package.loaded["kios/test-ui"]=UI
    package.loaded["kios/test-label"]=port.label
    local W,H=1272,1696''')
        s = once(s, 'gd.PAN_THRESHOLD = 38', 'gd.PAN_THRESHOLD = math.floor(38*device.screen:getWidth()/1272+.5)')
        s = once(s, '''device.screen:setSwipeAnimations(false)
            device.screen.bb:blitFrom(cover,0,0,0,0,W,H)
            device.screen:refreshUI(0,0,W,H)''',
                 '''if device:canDoSwipeAnimation() then device.screen:setSwipeAnimations(false) end
            port:present(cover,device.screen.bb)
            device.screen:refreshUI(0,0,port.w,port.h)''')
        return once(s, 'if device then pcall(device.exit,device) end',
                    'if port then port.canvas:free() end\nif device then pcall(device.exit,device) end')
    s = s.replace('local UI=require("ui/uimanager")', 'local UI=assert(package.loaded["kios/test-ui"])')
    if path.endswith("/comic69.lua"):
        s = once(s, 'local function animation(dir)', '''local function animation(dir)
        if device.kiosMemory and device.kiosMemory.low then dir=nil end''')
        s = once(s, 'UI:close(desk);UI:show(view,', '''if device.kiosPort then
            device.kiosPort:pageKeys(view,function() return menu or paused end,function() return rtl end)
        end
        UI:close(desk);UI:show(view,''')
    if path.endswith("/covers91.lua"):
        s = once(s, 'if #order>=9 then', '''local label=package.loaded["kios/test-label"]
        local limit=(label=="KV" or label=="KPW3") and 4 or (label=="PW4" and 6 or 9)
        if #order>=limit then''')
    if path.endswith("/controls66.lua"):
        s = once(s, '"KOReadOS  9.3.4"', 'package.loaded["kios/test-label"].." 测试中"')
        s = once(s, 'ipairs({"亮度","暖光"})', 'ipairs(device:hasNaturalLight() and {"亮度","暖光"} or {"亮度"})')
        s = once(s, 'local warm=y>=387', 'local warm=y>=387\n            if warm and not device:hasNaturalLight() then return true end')
        s = once(s, 'function panel:sync(reason)', '''function panel:sync(reason)
        if device.kiosLegacy then tip="旧内核暂不支持云同步";return end''')
    if path.endswith("/desk69.lua"):
        s = once(s, 'local hasMtp=lfs.attributes(mtpCore,"mode")=="file"', 'local hasMtp=false')
        s = once(s, '缺少 USB 组件', '请返回 Kindle 后连接 USB')
        s = once(s, 'local function start(forComic)', '''local function start(forComic)
        if device.kiosLegacy then notice="旧内核请退出后用 USB 传书";redraw();return end''')
        s = once(s, 'function desk:load(raw)', '''function desk:load(raw)
        local fallback=false''')
        s = once(s, 'if ok then\n            books=list; loaded=true; notice=""', '''if not ok then
            print("[compat] shelf failed",list)
            fallback=true
            ok,list=pcall(dofile(root.."/compat.lua").scan,lfs)
        end
        if ok then
            books=list; loaded=true; notice=fallback and "本地书架 · 简易模式" or ""''')
    if path.endswith("/ahead83.lua"):
        s = once(s, 'if not page then self:clear();return end',
                 'if device.model=="KindleVoyage" or device.model=="KindlePaperWhite3" or not page then self:clear();return end')
        s = once(s, 'return following and m and', 'return device.model~="KindlePaperWhite4" and following and m and')
        s = once(s, 'if memory.low then', 'if memory.low or memory.pressure then')
        s = once(s, '(memory and memory.low)', '(memory and (memory.low or memory.pressure))')
        s = once(s, 'ample(memory) and .38 or .75', 'ample(memory) and .38 or (device.model=="KindlePaperWhite4" and 1.0 or .75)')
    return s


def build(base, dest):
    if sha256(base.read_bytes()).hexdigest() != BASE:
        raise ValueError("Expected original koreados-9.3.4-PW6.zip")
    dest.mkdir(exist_ok=True, parents=True)
    out = dest / NAME
    legacy=legacy_shelf()
    with ZipFile(base) as src, ZipFile(out, "w", ZIP_DEFLATED) as dst:
        for item in src.infolist():
            path = item.filename
            data = src.read(item)
            if path.endswith(".lua") or path == "documents/KIOS.sh":
                data = adapt(path, data.decode()).encode()
            if path == "KIOS/README.txt":
                data = (HERE / "README.md").read_bytes()
            if path == "KIOS/BookArt/run.sh":
                data=once(data.decode(),'[ -x ./shelf ] || chmod +x shelf\nexec ./shelf "$@"',
                          '''helper=./shelf
case "$(uname -r)" in
    2.*|3.0.*|3.1.*|3.0|3.1|3.0-*|3.1-*) helper=./shelf-legacy ;;
esac
[ -x "$helper" ] || chmod +x "$helper"
exec "$helper" "$@"''').encode()
            dst.writestr(item, data)
        executable=ZipInfo("KIOS/BookArt/shelf-legacy")
        executable.create_system=3
        executable.external_attr=0o100755 << 16
        dst.writestr(executable,legacy,ZIP_DEFLATED)
        for name in ("viewport.lua","compat.lua"):
            dst.writestr(ZipInfo("KIOS/reader-v4/"+name), (HERE/name).read_bytes().replace(b"\r\n", b"\n"))
        for name in ("LICENSE","NOTICE","src/cloud/CERTIFI-LICENSE.txt"):
            dst.writestr(ZipInfo("KIOS/"+Path(name).name), (HERE.parent/name).read_bytes())
    digest = sha256(out.read_bytes()).hexdigest()
    (dest / (NAME+".sha256")).write_text(digest+"  "+NAME+"\n", encoding="ascii")
    print(out, digest)


if __name__ == "__main__":
    build(Path(sys.argv[1]), Path(sys.argv[2]))
