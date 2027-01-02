-- Drive the shipping Lua entrypoint. Fake the hardware, renderer, clock and
-- shelf subprocess only. All mutable data lives under a temporary unpacked ZIP.
local root="install/KIOS/reader-v4"
local json=dofile(assert(arg[1]))
local original=dofile
local function nop() end
local function yes()return true end
local function object(self,t)return t end
local function fixed(n)return function()return n end end
local now=os.time{year=2026,month=12,day=30,hour=10,min=0,sec=0}
local clock=os.time
os.time=function(t)if t then return clock(t) end;return now end
local opened,closed=0,0
local path="/mnt/us/book/Q.epub"
local fileopen=io.open
io.open=function(p,m)
    if p=="/proc/uptime" then return {read=fixed(now),close=nop} end
    if p==path then return {close=nop} end
    if p:sub(1,1)=="/" then assert(not m or m:sub(1,1)=="r");return nil end
    return fileopen(p,m)
end
io.popen=function(cmd)
    assert(cmd:find("BookArt/run.sh shelf",1,true))
    return {read=fixed(json.encode({{Path="/mnt/us/book/P.epub",Pct=77,Rank=1},{Path=path,Pct=8,Rank=2}})),close=nop}
end
os.execute=function()error("unexpected external process")end
local function mode(p,k)
    if k=="modification" then return nil end
    if p==path or p=="/mnt/us/book/P.epub" then return "file" end
    if p=="/mnt/us/book" or p==root.."/books" then return "directory" end
end
package.loaded["libs/libkoreader-lfs"]={attributes=mode,symlinkattributes=mode,dir=function()return nop end}
local labels={}
local b=setmetatable({getWidth=fixed(1272),getHeight=fixed(1696)}, {__index=function()return nop end})
local bb={COLOR_WHITE=255,COLOR_GRAY=128,COLOR_BLACK=0,TYPE_BB8=1,new=function()return b end,setUseCBB=nop,enableCBB=nop}
package.loaded["ffi/blitbuffer"]=bb
package.loaded["ffi/util"]={}
package.loaded["ui/renderimage"]={scaleBlitBuffer=function()return {free=nop} end}
package.loaded["ui/time"]={monotonic=fixed(100),to_number=tonumber,s=tonumber}
package.loaded["setupkoenv"]={}
package.loaded["document/canvascontext"]={init=nop}
package.loaded["ui/bidi"]={setup=nop}
package.loaded["gettext"]={changeLang=nop}
package.loaded["luadefaults"]={open=nop}
package.loaded["luasettings"]={wrap=object}
package.loaded["dkjson"]=json
package.loaded["ui/geometry"]={new=object}
package.loaded["ui/widget/container/inputcontainer"]={new=object}
package.loaded["ui/font"]={fontmap={},bold_font_variant={},getFace=function(_,k,n)return {size=n*2} end}
package.loaded["ui/widget/textwidget"]={new=function(_,opts)
    assert(type(opts.text)=="string")
    return {getSize=fixed({w=80,h=30}),free=nop,paintTo=function()labels[opts.text]=true end}
end}
local device={hasNaturalLight=yes,model="KindlePaperWhite3",screen={bb=b,getWidth=fixed(1072),getHeight=fixed(1448),setSwipeAnimations=nop,
    setSwipeDirection=nop,night_mode=false,refreshUI=nop},powerd={getCapacity=fixed(74)},
    canDoSwipeAnimation=yes,exit=nop,hibernationDelay=3600}
package.loaded.device=device
local ui={event_hook={register=nop},tasks={},stack={}}
package.loaded["ui/uimanager"]=ui
function ui:show(w)
    assert(self.stack[#self.stack]~=w,"double show")
    table.insert(self.stack,w)
end
function ui:close(w)
    assert(self.stack[#self.stack]==w,"close wrong window")
    table.remove(self.stack)
end
function ui:getTopmostVisibleWidget()return self.stack[#self.stack] end
function ui:scheduleIn(t,cb)self.tasks[cb]=t end
function ui:unschedule(cb)self.tasks[cb]=nil end
function ui:tickAfterNext(cb)self.tick=cb end
function ui:setDirty()self.count=(self.count or 0)+1 end
function ui:forceRePaint()
    labels={}
    local w=assert(self:getTopmostVisibleWidget(),"missing active window")
    w:paintTo(b,0,0)
end
local doc
function dofile(p)
    if p:match("/engine.lua$") then
        return {resolve_font=fixed("LXGW WenKai"),bb=bb,gamma=nop,apply=nop,list_fonts=function()return {{face="LXGW WenKai"}} end,open=function(book)
            assert(book==path)
            opened=opened+1
            doc={page=1,getPages=fixed(32),
              getToc=fixed({{page=1,title="序"},{page=5,title="正文"},{page=28,title="尾声"}}),
              getCurrentPage=function(self)return self.page end,
              getXPointer=function(self)return "/p"..self.page end,
              isXPointerInDocument=function(_,s)return s:match("^/p%d+$")~=nil end,
              gotoXPointer=function(self,s)self.page=tonumber(s:sub(3))end,
              gotoPage=function(self,n) self.page=n end,
              getPageFromXPointer=function(_,xp)return tonumber(xp:sub(3))end,renderDocument=nop,getPageLinks=fixed({}),drawCurrentPage=nop,close=function() closed=closed+1 end}
            return doc
        end}
    elseif p:match("/session65.lua$") then
        local new=original(p)
        return function(r,book,mark)
            return new(r,book,mark,{skip_history=true,skip_sdr=true})
        end
    end
    return original(p)
end
local function gesture(x,y,k)
    ui:getTopmostVisibleWidget():onGesture{ges=k or "tap",pos={x=math.floor(x*1072/1272),y=math.floor(y*1448/1696)}}
    ui:forceRePaint()
end
local function seen(name)
    if not labels[name] then
        local found={}
        for s in pairs(labels) do found[#found+1]=s end
        error("not visible: "..name.." ("..table.concat(found,"|")..")")
    end
end
function ui:run()
    local desk=ui:getTopmostVisibleWidget()
    self:forceRePaint();seen("首页");seen("阅读统计")
    gesture(992,1630);seen("搜索")
    gesture(120,118);seen("输入书名或文件夹")
    gesture(460,135);seen("搜索图书馆")
    gesture(120,1330);gesture(65,850);gesture(1060,1320)
    seen("Q");assert(not labels.P)
    gesture(400,451);seen("第 1 页");assert(opened==1)
    gesture(1170,80)
    gesture(610,670);gesture(830,130);seen("书签")
    gesture(340,352,"hold");seen("确认删除这条书签？")
    gesture(340,352);seen("还没有书签")
    gesture(1110,235)
    gesture(610,670);gesture(490,130);seen("字体与版式")
    for i=0,4 do gesture(1050,1215+70*i) end
    gesture(620,1577)
    local prefs=original(root.."/sync41.lua").load_prefs(root.."/prefs.txt")
    assert(prefs.size==68 and prefs.weight==4 and prefs.contrast==12 and prefs.spacing==195 and prefs.margin==120)
    gesture(610,670);gesture(510,32)
    gesture(635,140);seen("全部书签")
    gesture(100,130);gesture(640,32);gesture(610,670)
    print("PASS marks confirmation, five sliders persisted, panel bookmarks")
    gesture(122,1650);seen("本章还剩 3 页")
    now=now+12;gesture(1102,620);seen("本章还剩 2 页");assert(doc.page==2)
    gesture(588,700);seen("首页");gesture(690,145);seen("目录")
    gesture(300,493);assert(doc.page==5);seen("‹  返回原文")
    gesture(179,1665);assert(doc.page==2)
    local reader=self:getTopmostVisibleWidget()
    local ss=package.loaded["ui/screensaver"]
    ss:show();reader:onSuspend()
    now=now+7200
    self.count=0;assert(ss:close()==false);reader:onResume();self:forceRePaint();self.tick()
    assert(self.count==0,"redundant resume dirty")
    seen("本章还剩 2 页");assert(doc.page==2)
    now=now+25;gesture(110,1552,"hold");assert(self:getTopmostVisibleWidget()==desk)
    seen("阅读统计");assert(closed==1)
    gesture(770,1145);seen("阅读日历");seen("Q")
    gesture(280,1163);assert(opened==2 and doc.page==2)
    gesture(550,650);gesture(93,149);seen("首页");assert(closed==2)
    assert(#self.stack==1 and self.stack[1]==desk)
    local fp=assert(fileopen(root.."/reading84.json","rb"))
    local rec=json.decode(fp:read("*a"));fp:close()
    local day=rec.days["2026-12-30"]
    assert(day.turns==1 and day.seconds==37 and day.books[path].seconds==37)
    for _,t in pairs(self.tasks) do assert(t~=.75,"leftover page decoder") end
    print("PASS 9.0 journey: launcher, library, keyboard search, EPUB, chapter, return, hibernate, hold, calendar, resume, menu and exit")
end
local exit
os.exit=function(code)exit=code end
arg={root,""}
original(root.."/reader70.lua")
assert(exit==0,"application error")
