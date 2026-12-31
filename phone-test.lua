-- Temp-only fixture: no real Kindle, shell, cloud or personal data.
local fs=require("lfs")
local rawOpen,rawRename,rawRemove,rawDo=io.open,os.rename,os.remove,dofile
local root="/mnt/us/KIOS/reader-v4"
local marker="/var/tmp/pw6lab-reader.lock/transfer"
local dir="install/KIOS/reader-v4/"
local json=rawDo(assert(arg[1]))
assert(rawOpen("test-only","rb") and not fs.attributes("local"))
local function map(p)
    assert(type(p)=="string" and not p:find("..",1,true) and not p:find("\\",1,true),p)
    if p:sub(1,#marker)==marker then return "local/transfer"..p:sub(#marker+1) end
    assert(p:sub(1,8)=="/mnt/us/" or p=="/mnt/us" or p=="/mnt",p)
    return "local"..p
end
local function mkdir(p)
    local path=""
    for n in map(p):gmatch("[^/]+") do
        path=path=="" and n or path.."/"..n
        if not fs.attributes(path) then assert(fs.mkdir(path)) end
    end
end
local function put(p,s)
    mkdir(p:match("(.+)/"))
    local f=assert(rawOpen(map(p),"wb"));assert(f:write(s));assert(f:close())
end
local function read(p)
    local f=rawOpen(map(p),"rb")
    if not f then return end
    local s=f:read("*a");f:close();return s
end
-- texluajit on Windows uses UTF-8 for lfs and io.open but the ANSI code page
-- for os.rename. The temporary harness converts those paths for MoveFileW.
-- This shim is not shipped. Kindle Lua passes UTF-8 directly to rename(2).
if package.config:sub(1,1)=="\\" then
    local ffi=require("ffi")
    ffi.cdef[[
        int __stdcall MultiByteToWideChar(unsigned int,unsigned long,const char *,int,unsigned short*,int);
        int __stdcall MoveFileW(const unsigned short*,const unsigned short*);
    ]]
    local kernel=ffi.load("kernel32")
    local function wide(p)
        local out=ffi.new("unsigned short[?]",#p+1)
        assert(kernel.MultiByteToWideChar(65001,8,p,#p,out,#p+1)>0)
        return out
    end
    rawRename=function(a,b)
        assert(a:match("^local/") and b:match("^local/"))
        if kernel.MoveFileW(wide(a),wide(b))~=0 then return true end
    end
end
local links={}
local function attr(p,k)
    if p:match("/phone/receive$") or p:match("/receive84$") then return "file" end
    if links[p] then return "link" end
    return fs.symlinkattributes(map(p),k)
end
local function ls(p)return fs.dir(map(p)) end
package.loaded["libs/libkoreader-lfs"]={dir=ls,attributes=attr,symlinkattributes=attr,
    mkdir=function(p)return fs.mkdir(map(p))end,rmdir=function(p)return fs.rmdir(map(p))end}
local scheduled={}
local nop=function()end
local UI={setDirty=nop,show=nop,close=nop,scheduleIn=function(_,s,fn)scheduled[fn]=s end,
          unschedule=function(_,fn)scheduled[fn]=nil end}
package.loaded["ui/uimanager"]=UI
package.loaded.dkjson=json
for _,n in ipairs{"ui/font","ui/geometry","ui/widget/container/inputcontainer","ui/widget/textwidget","ffi/blitbuffer","ffi/util","ui/time"} do
    package.loaded[n]={new=function(_,o)return o end}
end
local fm
function dofile(p)
    if p:match("ime72.lua") then return {} end
    if p:match("comic69.lua") then return nop end
    if p:match("library69.lua") then return function()return {on=true,reset=nop} end end
    if p:match("files69.lua") then return function(...)fm=rawDo(dir.."files69.lua")(...);return fm end end
    return rawDo(dir..p:match("[^/]+$"))
end
local fail
io.open=function(p,m)
    if fail and p:find(fail,1,true) and m:find("w") then return nil end
    return rawOpen(map(p),m)
end
os.remove=function(p)return rawRemove(map(p)) end
os.rename=function(a,b)
    local x,y=map(a),map(b)
    if package.config:sub(1,1)=="\\" and fs.attributes(y) and (b:match("%.json$") or b:match("%.lua$")) then
        assert(rawRename(y,y..".prev"))
        local ok=rawRename(x,y)
        if ok then rawRemove(y..".prev")else rawRename(y..".prev",y)end
        return ok
    end
    return rawRename(x,y)
end
os.execute=function(c)
    assert(c:find("receive",1,true) or c:find("touch -c",1,true),c)
    if c:find("touch -c",1,true) then fs.touch(map(marker)) end
    return 0
end
local shelfReads=0
io.popen=function(c)
    if c:match(" shelf$") then shelfReads=shelfReads+1 else assert(c:match("'bin'$"),c) end
    return {read=function()return "[]" end, close=nop}
end
local sync=dofile("sync41.lua")
local book="/mnt/us/book/"
local docs="/mnt/us/documents/"
local src=book.."Sample.epub"
local function rec(path,ext)return root.."/books/"..sync.book_id(path)..ext end
mkdir(book.."Downloads");mkdir(book.."History");mkdir(docs.."Comics");mkdir(docs.."dictionaries")
put(src,"PK\3\4data")
put(book.."Sample.sdr/metadata.epub.lua",'return { ["doc_path"] = '..sync.lua_quote(src)..', ["pages"] = 24, }\n')
put(rec(src,".pos"),"part-3");put(rec(src,".marks"),"page-8")
put(book.."History/Other.epub","PK\3\4other")
put(book.."Other.epub","PK\3\4unrelated")
put(docs.."Comics/One.mobi","comic");put(rec(docs.."Comics/One.mobi",".comic"),"77")
put(docs.."launcher.sh","protected");put(docs.."dictionaries/test.mobi","dictionary")
put("/mnt/us/koreader/history.lua",'return { [1] = { ["file"] = '..sync.lua_quote(src)..', }, }\n')
local stamp="2022-06-15"
put(root.."/highlights65.json",json.encode{[src]={{text="kept",note="comment",pos0="left",pos1="end",chapter="Three",time=123}}})
put(root.."/reading84.json",json.encode{days={[stamp]={turns=7,seconds=545,books={[src]={turns=7,seconds=545}}}},recent={{Path=src,Pct=36}}})
local controls={powerGesture=nop,activity=nop,notes=dofile("notes65.lua")(root)}
local desk=dofile("desk69.lua")({},nop,controls,root)
local function tap(x,y)desk:onGesture{ges="tap",pos={x=x,y=y}}end
local function step()
    local jobs={}
    for fn in pairs(scheduled) do jobs[#jobs+1]=fn end
    for _,fn in ipairs(jobs)do if scheduled[fn]then scheduled[fn]=nil;fn() end end
end
tap(910,1610);tap(1100,112)
assert(controls.endTransfer and attr(marker,"mode")=="file")
if arg[2]=="web" then
    print("WEB_READY");io.stdout:flush()
    for action in io.lines() do
        if action=="exit" then break end
        step()
    end
    tap(630,1510)
    assert(not controls.endTransfer)
    print("WEB_CLOSED");return
end
local function req(op,path,name,to,id)
    local p=path and "/mnt/us/"..path
    return fm:remote{Op=op,Path=path,Name=name,To=to,ID=id,Size=p and attr(p,"size"),Time=p and attr(p,"modification")}
end
local function verify(p)
    assert(read(p)=="PK\3\4data")
    assert(read(rec(p,".pos"))=="part-3" and read(rec(p,".marks"))=="page-8")
    assert(read(sync.sdr_meta_path(p)):find(sync.lua_quote(p),1,true))
    assert(read("/mnt/us/koreader/history.lua"):find(sync.lua_quote(p),1,true))
    assert(controls.notes.data[p][1].text=="kept")
    assert(json.decode(read(root.."/highlights65.json"))[p][1].note=="comment")
    local data=json.decode(read(root.."/reading84.json"))
    assert(data.recent[1].Path==p and data.days[stamp].books[p].seconds==545 and data.days[stamp].turns==7)
end
verify(src)
assert(not req("rename","book/Sample.epub","Other"))
assert(not req("move","book/Other.epub",nil,"book/History"))
assert(not req("renameDir","book/History","Fiction"))
assert(not req("rmdir","book/Downloads"))
assert(not req("mkdir","book","../x"))
assert(not req("mkdir","documents","dictionaries"))
assert(not req("trash","documents/launcher.sh"))
assert(not req("trash","documents/dictionaries/test.mobi"))
assert(not req("purge","book/Sample.epub"))
assert(not fm:remote{Op="trash",Path="book/Sample.epub",Size=0,Time=100})
links[book.."History"]=true
assert(not req("move","book/Sample.epub",nil,"book/History"))
links[book.."History"]=nil
for _,path in ipairs({"highlights65.json","reading84.json"}) do
    fail=path
    assert(not req("rename","book/Sample.epub","Moved"))
    fail=nil
    verify(src)
    assert(not read(book.."Moved.epub") and not controls.notes.data[book.."Moved.epub"])
end
assert(req("mkdir","book","New"))
assert(req("renameDir","book/New","Later"))
assert(req("move","book/Sample.epub",nil,"book/Later"))
assert(not read(src) and not read(rec(src,".pos")))
verify(book.."Later/Sample.epub")
assert(req("rename","book/Later/Sample.epub","100% & more.epub"))
local new=book.."Later/100% & more.epub"
verify(new)
assert(req("trash","book/Later/100% & more.epub"))
local ok,err,items=req("bin")
assert(ok and #items==1 and items[1].Path==new:sub(9))
local id=items[1].ID
assert(not req("reserve",new:sub(9)))
assert(req("reserve","book/Later/Another.epub"))
assert(not req("rmdir","book/Later"))
assert(not req("renameDir","book/Later","Lost"))
assert(not req("restore","book/Other.epub",nil,nil,id))
put(new,"replacement")
assert(not req("restore",new:sub(9),nil,nil,id))
assert(read(new)=="replacement");os.remove(new)
assert(req("restore",new:sub(9),nil,nil,id));verify(new)
assert(req("move",new:sub(9),nil,"book"))
assert(req("rmdir","book/Later"))
assert(req("move","documents/Comics/One.mobi",nil,"book/History"))
assert(read(rec(book.."History/One.mobi",".comic"))=="77")
assert(read(docs.."launcher.sh")=="protected")
local key="1234567890abcdef"
local function status()
    local f=assert(rawOpen(map(marker..".json"),"wb"))
    f:write(json.encode{Key=key,IP="127.0.0.1",Busy=false,Count=0,Changes=0,Seq=0});f:close()
end
status();step()
local function request(k)
    local f=assert(rawOpen(map(marker.."."..key..".req"),"wb"))
    f:write(json.encode{Key=k,Request="0123456789abcdef",Cmd={Op="mkdir",Path="book",Name="live"}})
    f:close();step()
end
request("stale");assert(not attr(book.."live","mode"))
request(key);assert(attr(book.."live","mode")=="directory")
assert(json.decode(read(marker.."."..key..".res")).OK)
local before=shelfReads
tap(640,1510)
assert(not controls.endTransfer and not attr(marker,"mode") and shelfReads>before and not next(scheduled))
print("PASS live dispatch, session expiry, move, rename, EPUB/sidecar/history/notes/stats, comic progress, rollback, bin, restore and folder guards")
