local dir="install/KIOS/reader-v4/"
local files,stamp={},{}
local function write(p,v,t) files[p]=v;stamp[p]=t or 200 end
local function md(p) write(p,true);return true end
local function stat(p,k)
 if files[p]==nil then return nil end
 if k=="size" then return #files[p] end
 if k=="modification" then return stamp[p] end
 return files[p]==true and "directory" or "file"
end
local function ls(p)
 local rows={}
 for n in pairs(files) do
   if n:match("^(.*)/[^/]+$")==p then rows[#rows+1]=n:match("[^/]+$") end
 end
 local i=0;return function() i=i+1;return rows[i] end
end
local nop=function()end
package.loaded["libs/libkoreader-lfs"]={dir=ls,attributes=stat,symlinkattributes=stat,mkdir=md}
package.loaded["ui/uimanager"]={setDirty=nop,show=nop,close=nop}
for _,n in ipairs{"ui/font","ui/geometry","ui/widget/container/inputcontainer","ui/widget/textwidget","ffi/blitbuffer","dkjson","ffi/util","ui/time"} do package.loaded[n]={new=function(_,o)return o end} end
local last,modeFlag,rc
local ui=package.loaded["ui/uimanager"]
package.loaded["kios/test-ui"]=ui
ui.forceRePaint=nop
ui.quit=function(_,c)rc=c end
local raw=dofile
local lastDir
function dofile(p)
 if p:find('sync41.lua') then return raw('install/KIOS/reader-v4/sync41.lua') end
 if p:find('ime72') then return {} end
 if p:find('comic69') then
   return function() return function(path,target)
    if target and target.images then last=path;modeFlag="image";return true end
    return false,"text"
   end end
 end
 if p:find('library69') then return function()return {on=true,reset=nop}end end
 if p:find('home68') then return function()return {active=true,reset=nop,detailOpen=nop}end end
 if p:find("files69") then return function(...)local fm=raw(dir.."files69.lua")(...);fm.show=function(_,p)lastDir=p end;return fm end end
 return raw(dir..p:match("[^/]+$"))
end
local function open(p,mode)
 if mode:find("w") then
 return {write=function(self,...)write(p,table.concat({...}));return self end,close=function()return true end}
 elseif files[p] then local it=files[p]:gmatch("([^\n]*)\n");return {read=function()return it()end,close=nop} end
end
io.open=open
os.rename=function(a,b) if not files[a] then return false end;files[b]=files[a];files[a]=nil;return true end
local doc="/mnt/us/documents";local manga=doc.."/漫画";local root="lab"
for _,p in ipairs{doc,manga,manga.."/一人之下",doc.."/Downloads",doc.."/Downloads/Items01","/mnt/us/book","/mnt/us/book/历史","/mnt/us/Downloads"}do md(p) end
local controls={powerGesture=nop,notes={data={},move=function()return true end}}
local make=raw(dir.."desk69.lua")
local function opened(row) last=row.Path;modeFlag="text" end
local desk=make({},opened,controls,root)
local function tap(x,y) desk:onGesture{ges="tap",pos={x=x,y=y}} end
files["/mnt/us/book/历史"]=nil
files[manga.."/一人之下"]=nil
write("/mnt/us/book/novel.mobi","text")
write(manga.."/test.mobi","image")
tap(900,1610);tap(120,500)
assert(last=="/mnt/us/book/novel.mobi" and modeFlag=="text",tostring(last))
tap(1090,210);tap(120,500)
assert(last==manga.."/test.mobi" and modeFlag=="image",tostring(last))
for _,fmt in ipairs{"MOBI","AZW3","AZW"} do
    local p="/mnt/us/book/book."..fmt
    desk:openFile(p,fmt)
    assert(last==p and modeFlag=="text")
end
for _,fmt in ipairs{"CBZ","PDF"} do
    rc=nil
    desk:openFile("/mnt/us/book/book."..fmt,fmt)
    assert(rc==42)
end
print("PASS text/comic folder selection, MOBI fallback, AZW/AZW3, CBZ/PDF handoff request")
