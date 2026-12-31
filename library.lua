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
local raw=dofile
local lastDir
function dofile(p)
 if p:find('sync41.lua') then return raw('install/KIOS/reader-v4/sync41.lua') end
 if p:find('ime72') then return {} end
 if p:find('comic69') then return nop end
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
local desk=make({},nop,controls,root)
local function tap(x,y) desk:onGesture{ges="tap",pos={x=x,y=y}} end
local function check(path)lastDir=nil;tap(800,110);assert(lastDir==path,tostring(lastDir).." vs "..path)end
tap(910,1610);check("/mnt/us/book")
tap(120,500);check("/mnt/us/book/历史");tap(1100,340)
desk=make({},nop,controls,root);tap(910,1610);check("/mnt/us/book/历史")
tap(110,340);check("/mnt/us/book");tap(110,340);check(doc)
tap(1090,210);check(manga);tap(400,340);tap(200,1610);tap(910,1610);check(manga)
files[manga]=nil;tap(910,1610);check("/mnt/us/book");md(manga)
write("lab/library81.txt","2\nbook/../system/\n");tap(910,1610);check("/mnt/us/book")
print("PASS library default, persist, parent, switch, comic start, missing/invalid paths")
local sync=dofile('sync41.lua')
local fm=dofile('files69.lua')(root,{},desk,controls,nop,nop)
local d=dofile('download69.lua')(root,desk,nop,fm)
local src=doc.."/Downloads/Items01/Kox-TheOutcast-Vol_0002.mobi"
local dst=manga.."/一人之下/Kox-TheOutcast-Vol_0002.mobi"
local function pos(p) return root.."/books/"..sync.book_id(p)..".comic" end
write(manga.."/一人之下/Kmoe-TheOutcast-Vol_0001.mobi","A")
write(src,"B");write(pos(src),"37");md(src:gsub("mobi$","sdr"))
write(doc.."/plain.epub","untouched")
write(doc.."/Kmoe-Other-Vol_004.mobi","old",1)
write(doc.."/[Kmoe][测试]卷01.epub","epub")
write("/mnt/us/Downloads/Mox.moe-FIREPUNCH-Vol_001.mobi","new")
write(doc.."/Kox-..-Vol_007.mobi","unsafe")
print(d:organize(150))
assert(files[dst]=="B" and not files[src] and files[pos(dst)]=="37" and files[dst:gsub("mobi$","sdr")])
assert(files[doc.."/plain.epub"] and files[doc.."/Kmoe-Other-Vol_004.mobi"] and files[doc.."/Kox-..-Vol_007.mobi"])
assert(files[manga.."/测试/[Kmoe][测试]卷01.epub"] and files[manga.."/FIREPUNCH/Mox.moe-FIREPUNCH-Vol_001.mobi"])
write(src,"DUP");print(d:organize());assert(files[src]=="DUP" and files[dst]=="B")
assert(files[manga.."/Other/Kmoe-Other-Vol_004.mobi"]=="old")
print("PASS download buckets, aliases, metadata, progress, collisions, age and traversal guards")
