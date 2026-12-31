local root="install/KIOS/reader-v4"
local function nop()end
local json=dofile(assert(arg[1]))
package.loaded.dkjson=json
package.loaded["ffi/blitbuffer"]={COLOR_BLACK=0,COLOR_GRAY=128,COLOR_WHITE=255}
local present={}
package.loaded["libs/libkoreader-lfs"]={symlinkattributes=function(p) if present[p] then return "file" end end}
local file=root.."/reading84.json"
assert(not io.open(file,"rb"),"only run on a clean unpacked test archive")
local now=os.time{year=2026,month=12,day=30,hour=23,min=59,sec=50}
local function clock()return now end
local make=dofile(root.."/stats84.lua")
local s=make(root,clock)
local shelf={}
for i=1,8 do shelf[i]={Path="/mnt/us/book/"..i..".epub",Pct=i*10,Rank=i};present[shelf[i].Path]=true end
shelf[8].Rank=0
assert(#s:books(shelf)==5 and #s:books({shelf[8]})==0)
s:begin(shelf[6].Path,12)
now=now+20;s:touch(true)
s:block("menu",true);now=now+60;s:block("sleep",true);now=now+120;s:block("sleep",false);now=now+20
s:block("menu",false);now=now+30;s:block("panel",true);now=now+400;s:block("panel",false)
now=now+220;s:finish(71)
local days,total=s:week()
assert(days[6].seconds==10 and days[7].seconds==220 and days[7].turns==1 and total==230)
assert(not s.writeError)
s=make(root,clock)
assert(s:books(shelf)[1].Path==shelf[6].Path and select(2,s:week())==230)
local comic="/mnt/us/documents/abc.mobi"
present[comic]=true;s:begin(comic,20);now=now+40;s:touch(true,25);s:finish(30)
local rows=s:books(shelf);assert(#rows==5 and rows[1].Path==shelf[6].Path)
for _,r in ipairs(rows) do assert(r.Path~=comic and r.format~="MOBI") end
assert(select(2,s:week())==270)
-- Pre-existing legacy comic entries in recent or /漫画/ EPUBs must also stay off Home
table.insert(s.recent,1,{Path=comic,Pct=30})
local mangaEpub={Path="/mnt/us/documents/漫画/某漫画/第1卷.epub",Pct=50,Rank=1}
present[mangaEpub.Path]=true
local withManga={mangaEpub}
for _,r in ipairs(shelf) do withManga[#withManga+1]=r end
rows=s:books(withManga);assert(#rows==5 and rows[1].Path==shelf[6].Path)
for _,r in ipairs(rows) do assert(r.Path~=comic and r.Path~=mangaEpub.Path) end
assert(s:move(comic,"/mnt/us/book/renamed.mobi"))
assert(s.days["2026-12-31"].books["/mnt/us/book/renamed.mobi"].seconds==40)
assert(s:books(shelf)[1].Path==shelf[6].Path)
local b=setmetatable({},{__index=function()return nop end})
local D=dofile(root.."/dashboard84.lua")(s,{wrap=function(_,t)return {t}end},nop,function(r)return r.Path end,nop)
local function g(x,y,d) return D:gesture{ges=d and "swipe" or "tap",direction=d,pos={x=x,y=y}}end
D:set({});D:paint(b,"");assert(g(636,744)=="library")
for n=1,5 do
 local data={};for i=1,n do data[i]=shelf[i] end
 D:set(data);D:paint(b,"");assert(#D.slots==math.min(3,n))
 for _,v in ipairs(D.slots)do local a,r=g((v.l+v.r)/2,530);assert(a=="book" and r==v.row)end
 assert(g(636,1160)=="calendar")
 if n>1 then
  assert(g(600,700,"east")=="switch" and D.index==n)
  assert(g(600,700,"west")=="switch" and D.index==1)
  assert(g(636+(n-1)*46.5,988)=="switch" and D.index==n)
 end
end
print("PASS recent five, direct cover taps, 0-5 books, nested pauses, midnight, idle cap, persisted stats and rename")
