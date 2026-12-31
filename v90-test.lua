-- Regression coverage for v9 on a private, temporary copy of the release.
local root="install/KIOS/reader-v4"
local json=dofile(assert(arg[1]))
package.loaded.dkjson=json
local function nop() end
local present={}
local fs={symlinkattributes=function(p)return present[p]end}
package.loaded["libs/libkoreader-lfs"]=fs
package.loaded["ffi/blitbuffer"]={COLOR_BLACK=0,COLOR_WHITE=255,COLOR_GRAY=128}
local b=setmetatable({},{__index=function()return nop end})
local function title(r)return r.Path:match("([^/]+)%.%w+$") end
local function tap(c,x,y,t,d) return c:gesture{ges=t or "tap",pos={x=x,y=y},direction=d} end
local catalog=dofile(root.."/catalog90.lua")
local rows={}
for _,v in ipairs{"卷10","卷3","卷100","卷02","卷1"} do rows[#rows+1]={Path=v} end
catalog.sort(rows)
for i,v in ipairs{"卷1","卷02","卷3","卷10","卷100"} do assert(rows[i].Path==v) end
local function candidate(names)
  fs.dir=function()
    local i=0;return function()i=i+1;return names[i] end
  end
  for _,n in ipairs(names)do present["/mnt/us/documents/漫画/"..n]="file" end
  return catalog.nextVolume("/mnt/us/documents/漫画/Kox-TheOutcast-Vol_009.mobi",fs)
end
assert(candidate{"Kmoe-TheOutcast-Vol_010.MOBI","Kox-TheOutcast-Vol_011.mobi"}=="/mnt/us/documents/漫画/Kmoe-TheOutcast-Vol_010.MOBI")
assert(not candidate{"Kmoe-TheOutcast-Vol_010.MOBI","Kox-TheOutcast-Vol_10.mobi"})
assert(not candidate{"Kox-TheOutcast-Vol_011.mobi","Kox-TheOutcast-Vol_010.pdf"})
assert(not catalog.nextVolume("/mnt/us/book/../secret1.mobi",fs))
local data={
    {Path="/mnt/us/book/小说/HOME 10.epub",Rank=1,Pct=33},
    {Path="/mnt/us/book/英语/Home-02.epub",Rank=0,Pct=-1},
    {Path="/mnt/us/book/英语/原版/Home_1.epub",Rank=0,Pct=100},
    {Path="/mnt/us/book/小说/冬夜.epub",Rank=2,Pct=0},
}
local dialog,draws=nil,0
local function redraw()draws=draws+1 end
local F=catalog.new(nop,title,redraw,function(o)dialog=o end)
F:set(data);F:paint(b)
assert(#F.results==4 and F.counts[2]==2 and F.counts[3]==1 and F.counts[4]==1)
tap(F,666,145);dialog.on_confirm("home 英语")
assert(#F.results==2 and F.results[1].row==data[2])
tap(F,1050,334)
assert(F.results[1].row==data[3])
tap(F,735,243);assert(#F.results==1 and F.results[1].row==data[2])
local action,r=tap(F,521,433,"hold");assert(action=="manage" and r==data[2])
assert(tap(F,150,130)=="close")
tap(F,1150,147);tap(F,150,243);assert(F.query=="" and #F.results==4)
F:search("冬　夜");assert(#F.results==1 and select(2,tap(F,200,473))==data[4])
F:search("不存在");F:paint(b);assert(#F.results==0 and not tap(F,100,671))
local many={}
for i=1,2500 do many[i]={Path="/mnt/us/book/文学/小说 第"..i.."卷.epub",Rank=i,Pct=0} end
local t=os.clock()
F:set(many);F:search("小说 文学");F:paint(b)
assert(#F.results==2500 and F.pages==313)
tap(F,600,650,"swipe","west");assert(F.page==2)
assert(select(2,tap(F,600,429))==many[9])
F:set(data);assert(F.page==1)
print("PASS 2500-book catalog, natural numbers, AND search, filters, open, management, paging and volume selection",math.floor(1000*(os.clock()-t)),"ms on host")
local file=root.."/reading84.json"
assert(not io.open(file,"rb"),"test needs a clean temporary release")
local function write(s)local f=assert(io.open(file,"wb"));assert(f:write(s));assert(f:close()) end
local function read()local f=assert(io.open(file,"rb"));local s=f:read("*a");f:close();return s end
local today="2027-01-01"
local now=os.time{year=2026,month=12,day=31,hour=23,min=59,sec=50}
local legacy={days={["2025-08-01"]={seconds=333,turns=19},["2026-12-31"]={seconds=90,turns=3}},recent={}}
write(json.encode(legacy))
local function clock()return now end
local make=dofile(root.."/stats84.lua")
local s=make(root,clock)
local path=data[1].Path
present[path]="file"
s:begin(path,20);now=now+45;s:touch(true);s:block("menu",true);now=now+300
s:block("sleep",true);s:block("sleep",false);s:block("menu",false);now=now+20;s:finish(36)
assert(not s.writeError)
s=make(root,clock)
assert(s.days[today].books[path].seconds==55 and s.days[today].turns==1)
assert(s.days["2026-12-31"].books[path].seconds==10 and s.days["2026-12-31"].seconds==100)
local calendar=dofile(root.."/calendar90.lua")
local c=calendar(s,data,nop,title,redraw,6)
assert(c.selected=="2026-12-31" and #c.rows==2 and c.rows[2].seconds==90)
c:paint(b)
tap(c,1130,254);assert(c.selected==today)
tap(c,1130,254);assert(c.selected==today)
assert(select(2,tap(c,500,1176))==data[1])
present[path]=nil;assert(not tap(c,400,1176) and c.warning)
tap(c,440,500,"swipe","east");assert(c.month=="2026-12")
tap(c,144,506);assert(c.selected=="2026-12-31") -- blank leading Monday
tap(c,308,506);assert(c.selected=="2026-12-01")
tap(c,1130,136);assert(c.selected==today)
assert(tap(c,124,147)=="close")
for i=1,4 do
 local p="/mnt/us/documents/卷"..i..".mobi"
 s:begin(p,1);now=now+80;s:finish(31);present[p]="file"
end
s:move(path,data[2].Path)
s=make(root,clock)
assert(s.days[today].books[data[2].Path].seconds==55 and not s.days[today].books[path])
local c2=calendar(s,data,nop,title,redraw,7)
assert(c2.pages==2 and select(2,tap(c2,550,1175)).format=="MOBI")
tap(c2,1110,1480);assert(c2.page==2);c2:paint(b)
tap(c2,162,1480);assert(c2.page==1)
assert(s.days["2025-08-01"].seconds==333 and select(2,s:date())=="2025-08-01")
assert(json.decode(read()).days["2025-08-01"].turns==19)
local orig=read()
write('{"days":')
local bad=make(root,clock);assert(bad.bad);bad:begin(path,0);now=now+20;bad:finish(1)
assert(read()=='{"days":')
write(orig)
assert(os.remove(file))
print("PASS legacy daily totals, new per-book records, midnight, new year, pauses, calendar drill-down, paging, reopen, missing book, rename and corrupt-data preservation")
