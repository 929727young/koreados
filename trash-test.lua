-- Test real file-manager gestures against synthetic book and comic storage.
local dir="install/KIOS/reader-v4/"
local noop=function() end
local store={["/mnt/us/book"]=true,["/mnt/us/book/文学"]=true,["lab"]=true}
local function mode(p) return store[p]==true and "directory" or store[p] and "file" end
local function ls(p)
 local arr={}
 for n in pairs(store) do if n:match("^(.*)/[^/]+$")==p then arr[#arr+1]=n:match("[^/]+$") end end
 local i=0;return function() i=i+1;return arr[i] end
end
local function remove(p)if store[p] then store[p]=nil;return true end end
os.remove=remove
os.rename=function(a,b)if not store[a] or store[b] then return end;store[b]=store[a];store[a]=nil;return true end
io.open=function(p,m)
 if m:find("w") then return {write=function(_,v)store[p]=v;return true end,close=function()return true end} end
 if store[p] then return {read=function()return store[p] end,close=noop} end
end
package.loaded["libs/libkoreader-lfs"]={dir=ls,attributes=mode,symlinkattributes=mode,mkdir=function(p)store[p]=true;return true end,rmdir=remove}
local ui={setDirty=noop,show=function(self,w)self.top=w end,close=function(self)self.top=nil end,scheduleIn=function(_,_,cb)cb()end}
package.loaded["ui/uimanager"]=ui
for _,n in ipairs{"ui/geometry","ui/widget/container/inputcontainer","ffi/blitbuffer"}do package.loaded[n]={new=function(_,o)return o end} end
local epub,bad={},false
for i=1,11 do epub["item-"..i]="/mnt/us/book/文学/"..i..".epub" end
local removed=0
io.popen=function(cmd)
 return {close=noop,read=function()
    if cmd:find("'bin'") then
        if bad then return nil end
        local list={};for id,name in pairs(epub) do list[#list+1]={Path=name,ID=id} end;return list
    end
    local id=assert(cmd:match("'(item%-%d+)'"))
    assert(epub[id])
    if cmd:find("'restore'") then store[epub[id]]="restored"
    else assert(cmd:find("'purge'"));removed=removed+1 end
    epub[id]=nil;return "ok"
 end}
end
package.loaded.dkjson={decode=function(v)return v end}
local raw=dofile
function dofile(p)if p:find("ime72")then return {} end;return raw(dir..p:match("[^/]+$"))end
local media=dofile("media69.lua")("lab",dofile("sync41.lua"),"/mnt/us")
local comic="/mnt/us/book/文学/漫画.cbz"
store[comic]="comic";assert(media:trash(comic))
local id;media:list(function(_,v)id=v end)
assert(media:restore(id) and store[comic]=="comic")
assert(media:trash(comic));store[comic]="replacement";store["lab/books/"..id..".comic"]="42"
local b=setmetatable({},{__index=function()return noop end})
local labels={}
local fm=dofile("files69.lua")("lab",{},{load=noop},{activity=noop,bar=noop},noop,function(_,v)labels[#labels+1]=v end)
local function paint()labels={};(ui.top or fm):paintTo(b);return table.concat(labels,"|")end
local function tap(x,y,g)(ui.top or fm):onGesture{ges=g or "tap",pos={x=x,y=y}}end
fm:show("/mnt/us/book/文学");assert(paint():find("回收站"))
tap(850,150);assert(paint():find("共 12 本"))
tap(850,150);assert(paint():find("长按确认清空"))
tap(636,990);assert(removed==0);tap(600,1274);assert(removed==0)
tap(500,397);assert(paint():find("还原到原位置"));tap(636,755)
assert(store["/mnt/us/book/文学/1.epub"]=="restored")
tap(100,397);assert(paint():find("已选 1 本"));tap(130,145)
tap(850,150);assert(paint():find("共 11 本"))
epub["item-99"]="/mnt/us/book/新增.epub"
tap(636,990,"hold")
assert(removed==10 and epub["item-99"] and store[comic]=="replacement" and store["lab/books/"..id..".comic"]=="42")
tap(850,150);tap(636,990,"hold");assert(removed==11 and paint():find("回收站为空"))
tap(850,150);assert(not ui.top)
tap(100,154);assert(paint():find("/book/文学"))
bad=true;tap(850,150);assert(paint():find("读取不完整") and not paint():find("清空"))
print("PASS trash: nested entry, restore, selected mode, cancel, hold, multiple pages, snapshot, replacement, empty/error states")
