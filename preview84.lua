-- Draw a simulated screen from the actual home controller with fictional data.
local dir="install/KIOS/reader-v4"
local function nop()end
local white,black,gray="#fff","#111","#bbb"
local B={COLOR_WHITE=white,COLOR_BLACK=black,COLOR_GRAY=gray}
package.loaded["ffi/blitbuffer"]=B
package.loaded["ui/uimanager"]={close=nop,setDirty=nop}
package.loaded["libs/libkoreader-lfs"]={attributes=nop,symlinkattributes=nop}
package.loaded["ffi/util"]={}
package.loaded["ui/time"]={}
local names={"雨夜书店","潮汐日记","遥远的山谷","星空来信","北方慢车","第六本"}
local data={}
for i,n in ipairs(names) do data[i]={Path="/mnt/us/book/"..n..".epub",Rank=i,Cover="/mnt/us/KIOS/BookArt/"..i..".png",Pct=46} end
package.loaded.dkjson={decode=function()return data end}
for _,n in ipairs{"ui/widget/container/inputcontainer","ui/geometry"} do package.loaded[n]={new=function(_,o)return o end}end
local svg={}
local function line(t,...) svg[#svg+1]=string.format(t,...) end
local function txt(s,x,y,size,c,anchor)
 line('<text text-anchor="%s" fill="%s" font-size="%d" x="%d" y="%d">%s</text>',anchor or "middle",c or black,size,x,y+size*.34,s)
end
package.loaded["ui/font"]={getFace=function(_,name,size)return math.ceil(size*2.12)end}
package.loaded["ui/widget/textwidget"]={new=function(_,v)
 local w=6000 -- sentinel width to distinguish left, center and right anchors
 return {getSize=function()return {w=w,h=0}end,paintTo=function(_,_,x,y)
   local left=x>=0
   local right=x<-4400
   txt(v.text,left and x or right and x+w or x+w/2,y,v.face,v.fgcolor,left and "start" or right and "end" or "middle")
 end,free=nop}
end}
package.loaded["ui/renderimage"]={renderImageFile=function(_,name)
 return {free=nop,i=tonumber(name:match("(%d)%.png")),getWidth=function()return 354 end,getHeight=function()return 516 end}
end,scaleBlitBuffer=function(_,img,w,h) return {i=img.i,getWidth=function()return math.floor(w)end,getHeight=function()return math.floor(h)end,free=nop} end}
local b={fill=nop}
function b:paintRoundedRect(x,y,w,h,c,r) line('<rect x="%d" y="%d" width="%d" height="%d" fill="%s" rx="%d"/>',x,y,w,h,c,r) end
function b:paintRect(x,y,w,h,c) self:paintRoundedRect(x,y,w,h,c,0) end
function b:paintBorder(x,y,w,h,t,c,r)line('<rect x="%d" y="%d" width="%d" height="%d" rx="%d" fill="none" stroke="%s" stroke-width="%d"/>',x,y,w,h,r or 0,c,t)end
function b:paintCircle(x,y,r,c)line('<circle cx="%d" cy="%d" r="%d" fill="%s"/>',x,y,r,c)end
function b:blitFrom(img,x,y,_,_,w,h)
 local i=img.i
 line('<g transform="translate(%d %d) scale(%.5f)">',x,y,w/354)
 self:paintRect(0,0,354,516,i==1 and "#171717" or "#eee")
 if i==1 then
  self:paintCircle(177,280,114,"#444")
  self:paintRect(83,222,188,212,"#999");self:paintRect(92,232,170,202,"#222")
  for k=0,3 do self:paintRect(102+k*39,245,33,145,"#fafafa") end
  for j=1,3 do self:paintRect(102,253+j*31,150,5,"#222") end
  for j=1,64 do local x0,y0=j*67%354,j*119%315+160;line('<path d="M%d %d l-4 12" stroke="#bbb" stroke-width="2"/>',x0,y0) end
 elseif i==2 then
  for j=0,12 do line('<path d="M0 %d q88 -48 177 0 t177 0" fill="none" stroke="#222" stroke-width="6"/>',235+j*20)end
 else
  for j=0,15 do self:paintRect(56+j*15,192+j*10,8,268-j*10,black)end
 end
 txt(names[i],177,86,47,i==1 and white or black);txt("K I O S   /   0"..i,177,145,16,i==1 and white or black)
 line('</g>')
end
local raw=dofile
function dofile(p)
 if p:match("files69") or p:match("download69") or p:match("comic69") then return function()return {} end end
 return raw(p)
end
local ctrl={notes={wrap=function(_,n)return {n} end},powerGesture=nop,bar=function()
 txt("10:24",99,35,34);txt("Wi-Fi",973,35,31);txt("78%",1101,35,34)
 b:paintBorder(1166,20,63,30,3,black,5);b:paintRect(1172,26,40,18,black)
 line('<path d="M609 27 L636 41 L663 27" fill="none" stroke="#111" stroke-width="6"/>')
end}
local opened
local desk=dofile(dir.."/desk69.lua")({},function(row)opened=row.Path end,ctrl,dir)
ctrl.stats.bad=false;ctrl.stats.days={};ctrl.stats.recent={}
ctrl.stats.week=function()
 local days={}
 for i,m in ipairs({22,38,13,43,18,26,35}) do days[i]={seconds=m*60,turns=68,label=i==7 and "今天" or "12/"..(23+i)} end
 return days,195*60,43*60
end
desk:load("[]")
local function begin()
svg={}
line('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1272 1696" width="636" height="848" text-anchor="middle" font-family="LXGW WenKai, Microsoft YaHei, sans-serif">')
b:paintRect(0,0,1272,1696,white)
end
begin();desk:paintTo(b);line('</svg>')
local output=table.concat(svg,"\n")
assert(output:find("阅读统计") and output:find("雨夜书店") and not output:find("第六本"))
local function event(k,x,y,d)desk:onGesture{ges=k,pos={x=x,y=y},direction=d}end
event("swipe",600,500,"west");desk:paintTo(b);event("tap",636,550);assert(opened==data[2].Path)
event("tap",213,550);assert(opened==data[1].Path)
event("tap",1059,550);assert(opened==data[3].Path)
if arg[1] then assert(arg[1]:match("%.svg$"),"expected .svg output");local f=assert(io.open(arg[1],"wb"));f:write(output);f:close()end
local function render(p,expected)
    begin();desk:paintTo(b);line("</svg>")
    local data=table.concat(svg,"\n")
    assert(data:find(expected,1,true),expected)
    if p then
        assert(p:match("%.svg$"))
        local f=assert(io.open(p,"wb"));f:write(data);f:close()
    end
end
ctrl.stats.date=function()return "2026-12-30","2026-10-01" end
for i=1,30 do
    if i%5~=0 or i>=24 then
        local min=({22,38,13,43,18,26,35})[(i-3)%7+1]
        ctrl.stats.days[("2026-12-%02d"):format(i)]={seconds=min*60,turns=min*2}
    end
end
ctrl.stats.days["2026-12-30"]={seconds=2100,turns=68,books={
    [data[1].Path]={seconds=1200,turns=37},
    [data[2].Path]={seconds=600,turns=20},
    [data[4].Path]={seconds=300,turns=11},
}}
event("tap",636,1130);render(arg[2],"阅读日历")
event("tap",145,135)
package.loaded["libs/libkoreader-lfs"].symlinkattributes=function(p)if p=="/mnt/us/book" then return "directory" end end
data[2].Pct=72;data[3].Pct=100;data[4].Pct=21
data[5].Pct=-1;data[5].Rank=0;data[6].Pct=-1;data[6].Rank=0
data[6].Path="/mnt/us/book/文学/一盏灯的旅行.epub"
data[2].Path="/mnt/us/book/随笔/潮汐日记.epub"
data[4].Path="/mnt/us/book/文学/星空来信.epub"
event("tap",995,1610);event("tap",113,118);render(arg[3],"最近阅读优先")
event("tap",730,242)
event("tap",629,482);assert(opened==data[5].Path)
print("PASS desk integration: carousel, calendar, library search, filter and direct open")
ctrl.notes.data={}
desk:load("[]")
for i=1,5 do
    local entries={}
    for j=1,7-i do
        entries[j]={time=os.time{year=2026,month=12,day=31-i,hour=19,min=54-j},
            chapter="第 "..j.." 章",star=j%3==0 or j==1 and i==1,
            text=({"夜风翻开了书，灯光落在行间。","钟声到了对岸，就变得很轻。","书架的尽头有一扇小窗。","窗外是雨，窗内是漫长的夏天。","那段旧车票上，写着海的名字。","他忽然想起了来时的路。"})[j],
            note=j==1 and i<5 and "适合留在夜里重读。" or ""}
    end
    ctrl.notes.data[data[i].Path]=entries
end
event("tap",204,1612);event("tap",968,165);render(arg[4],"条摘录")
event("tap",110,420);render(arg[5],"全部书籍")
event("tap",535,451);render(arg[6],"回到原文")
print("PASS excerpt list, folder and detail cover render")
