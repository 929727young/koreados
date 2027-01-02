-- Use real session/volume controllers, counting calls to simulated native decoders.
local root="install/KIOS/reader-v4"
local real=dofile
local M=real(root.."/ahead83.lua")
local function noop()end
local function yes()return true end
local function empty()return {} end
local alive,draws,pg,fail=0,0,1,false
local bb={TYPE_BB8=1}
function bb.new()
    alive=alive+1
    return {free=function(self)assert(not self.dead);self.dead=true;alive=alive-1 end,
        fill=noop,copy=function()return bb.new()end,blitFrom=function(self,img)assert(not self.dead);self.id=img.id end}
end
local doc={
 getPages=function()return 9 end,getToc=empty,close=noop,
 getCurrentPage=function()return pg end,gotoPage=function(_,n)pg=n end,
 gotoXPointer=function(_,xp)pg=tonumber(xp)end,getXPointer=function()return tostring(pg)end,
 getPageXPointer=function(_,p)return p end,
 getHTMLFromXPointers=function(_,a,z)assert(z==a+1);return a==3 and "<p>text</p>" or '<img src="figure.jpg"/>' end,
 drawCurrentPage=function(_,dest,_,night,smooth)assert(smooth and not dest.dead);draws=draws+1;if fail then error("decode failed") end;dest.id=pg;dest.night=night end}
local tasks={}
local ui={scheduleIn=function(_,t,f)assert(t==.75);tasks[f]=true end,unschedule=function(_,f)tasks[f]=nil end,
    getTopmostVisibleWidget=function(self)return self.top end,
    show=function(self,w) self.top=w end,close=noop,setDirty=noop}
local function idle()local f=assert(next(tasks));tasks[f]=nil;assert(not next(tasks));f()end
local device={canDoSwipeAnimation=noop}
local sync={atomic_write=yes,sync_history=yes,ensure_dir=noop,book_id=function()return "test" end,load_prefs=function()return {font="font",footer=1,size=50,margin=45,spacing=120,anim=true,night=false} end,resume=noop}
function dofile(p)
    if p:find("/engine.lua") then return {open=function()return doc end,resolve_font=function()return "font" end,bb=bb}end
    if p:find("/sync41.lua") then return sync end
    if p:find("/marks.lua") then return {load=empty,pages=empty}end
    if p:find("/legado63.lua") then return noop end
    if p:find("/trim69.lua") then return function()return 0,0,400,600 end end
    return real(p)
end
local s=dofile(root.."/session65.lua")(root,"test.epub")
ui.top={}
s.ahead=M.epub(s,bb,ui,device,ui.top,yes)
local function plan()s.ahead:plan(s.page+1,s:renderKey())end
local function turn()local _,dir=s:tap(1150,500);assert(dir=="next");return s:draw()end
assert(s:draw().id==1 and draws==1)
plan();plan();idle();assert(draws==2 and pg==1 and s.page==1 and s.turns==0 and alive==2)
assert(turn().id==2 and draws==2 and s.ahead.hits==1)
assert(s:draw().id==2 and draws==2)
plan();idle();assert(draws==2 and alive==1)
assert(turn().id==3 and draws==3)
plan();fail=true;idle();fail=false;assert(pg==3 and s.page==3 and alive==1)
assert(turn().id==4)
plan();idle();s.night=true;local before=draws
assert(turn().night and draws==before+1)
plan();idle();s.layout65=1;before=draws;assert(turn().id==6 and draws==before+1)
plan();before=draws;assert(turn().id==7 and not next(tasks) and draws==before+1)
plan();device.screen_saver_mode=true;idle();assert(draws==before+1)
device.screen_saver_mode=false;plan();s.ahead:clear();assert(not next(tasks))
s.checkpointed=true;s:close();assert(alive==0)
doc.getToc=function()return {{page=1,title="一"},{page=4,title="二"},{page=4,title="二·一"},{page=8,title="三"}} end
do
    local mock,resolve=dofile,doc.getPageFromXPointer
    local marks=real(root.."/marks.lua")
    local saved={"/missing","/same","/1","/2","/3","/4","/5","/6","/7","/8"}
    local failSave=true
    marks.load=function()return saved end
    marks.save=function(_,rows)if failSave then return false end;saved=rows;return true end
    doc.getPageFromXPointer=function(_,xp)return xp=="/same" and 1 or tonumber(xp:sub(2)) end
    dofile=function(p)if p:find("/marks.lua") then return marks end;return mock(p) end
    local r=dofile(root.."/session65.lua")(root,"test.epub")
    r.mode="marks";r.offset=8
    r:holdMark(200,350);r:tap(200,350)
    assert(r.warning and #saved==10 and r.offset==8 and #r.marked==9)
    failSave=false
    r:holdMark(200,350);r:tap(400,500);assert(#saved==10 and not r.pendingMark)
    r:holdMark(200,350);r:tap(200,350);assert(#saved==9 and r.offset==0)
    r:holdMark(200,350);r:tap(200,350)
    assert(#saved==8 and saved[1]=="/missing" and saved[2]=="/1" and r.page==1)
    r:tap(200,480);assert(r.page==2)
    r.checkpointed=true;r:close()
    dofile=mock;doc.getPageFromXPointer=resolve
    print("PASS bookmark cancel, write failure, pagination, exact deletion and jump")
end
local jump=dofile(root.."/session65.lua")(root,"test.epub")
local origin
jump.remember=function(x) origin=x end
assert(jump:remaining(1)=="本章还剩 2 页" and jump:remaining(3)=="本章最后一页")
assert(jump:chapter_for(4)==3 and jump:remaining(4)=="本章还剩 3 页")
assert(jump:remaining(9)=="全书最后一页")
jump.mode="toc";jump:tap(500,500);assert(jump.page==4 and origin=="1")
jump.mode="peek";jump.peek=8;jump:tap(600,800);assert(jump.page==8 and origin=="4")
jump:tap(1120,652);assert(jump.page==9 and origin=="4")
jump.checkpointed=true;jump:close();assert(alive==0)
do
    local function open(entries)
        doc.getToc=function()return entries end
        local r=dofile(root.."/session65.lua")(root,"test.epub")
        r.mode="menu";r:tap(650,125)
        assert(r.mode=="toc")
        return r
    end
    for _,flat in ipairs({false,true}) do
        local d=flat and 1 or 2
        local r=open{{title="第一卷 起程",depth=1,page=1},{title="第一章",depth=d,page=1},
            {title="第二章",depth=d,page=3},{title="第二卷",depth=1,page=4},
            {title="第三章",depth=d,page=4},{title="第四章",depth=d,page=7}}
        assert(#r.visibleToc==4 and #r.toc==6 and r.focus==2 and r.visibleToc[4]==4)
        r:tap(300,368)
        assert(#r.visibleToc==2 and r.page==1)
        r:tap(300,460)
        assert(#r.visibleToc==4 and r.page==1 and r.mode=="toc")
        r:tap(300,460);assert(#r.visibleToc==2 and r.page==1)
        r:tap(300,460);r:tap(300,644)
        assert(r.page==7 and r.mode=="read" and r:chapter()==6)
        r.mode="menu";r:tap(650,125)
        assert(#r.visibleToc==4 and r.visibleChapter==4 and r.visibleToc[r.focus]==6)
        r:tap(300,460)
        assert(#r.visibleToc==2 and r.visibleChapter==2)
        r:tap(636,1426);assert(r.focus==4 and r.visibleToc[r.focus]==6)
        r.checkpointed=true;r:close()
    end
    local r=open{{title="序",page=1},{title="第一章",page=2},{title="第二章",page=3}}
    assert(#r.visibleToc==3)
    r:tap(350,460);assert(r.page==2)
    r.checkpointed=true;r:close()
    local many={{title="书名",page=1,depth=1}}
    for v=1,30 do
        many[#many+1]={title="第"..v.."卷",page=v==1 and 1 or 2,depth=2}
        for i=1,60 do many[#many+1]={title="章",depth=3,page=2} end
    end
    r=open(many);assert(#r.visibleToc==91 and r.focus==2)
    r:tap(300,460);assert(#r.visibleToc==31)
    r:wheelAt(1333);assert(r.focus==31)
    r:tap(400,1288);assert(#r.visibleToc==91)
    r:wheelAt(1333);assert(r.focus==91 and r.visibleToc[91]==#many)
    r.page=2;r:openToc()
    assert(#r.visibleToc==91 and r.focus==91 and r.offset==80 and not r.tocTree.open[2])
    r.checkpointed=true;r:close()
    print("PASS folded volumes, flat titles, chapter jump, current chapter, 1831-row wheel")
end
print("PASS chapter boundaries, repeated TOC pages, jump origins and ordinary turns")
print("PASS EPUB: zero draw calls on prepared turn, skip text, fallback, fast turns, position, night, layout, cleanup")
package.loaded["ui/uimanager"]=ui
package.loaded["ffi/blitbuffer"]=bb
for _,m in ipairs{"ui/geometry","ui/widget/container/inputcontainer"}do package.loaded[m]={new=function(_,o)return o end}end
local images=0
package.loaded["ui/renderimage"]={renderImageData=function(_,data)
 images=images+1
 return {id=data:byte(25),getWidth=function()return 400 end,getHeight=function()return 600 end,free=noop}
end}
local function int(v)return string.char(0,0,math.floor(v/256),v%256)end
local function pad(n)return string.rep("\0",n)end
local str=pad(60).."BOOKMOBI"..pad(9)..string.char(4)
for _,n in ipairs{110,222,822,1422} do str=str..int(n)..pad(4) end
str=str..pad(16).."MOBI"..pad(88)..int(1)
for i=1,3 do str=str.."\137PNG\r\n\26\n"..pad(8)..int(400)..int(600)..string.char(i)..pad(575) end
local pos,saved,writes=0,nil,0
sync.atomic_write=function(p,v) writes=writes+1;saved=tonumber(v);return true end
io.open=function(p,m)
 if p:match("%.comic$") and saved then return {close=noop,read=function()return tostring(saved)end} end
 if p=="comic.mobi" then
  return {close=noop,seek=function(_,mode,n)pos=mode=="end" and #str or n;return pos end,
  read=function(_,n)local data=str:sub(pos+1,pos+n);pos=pos+n;return data end}
 end
end
local ctrl={powerGesture=noop,onSuspend=noop,onResume=noop}
local volume=dofile(root.."/comic69.lua")(root,device,ctrl,{},noop)
assert(volume("comic.mobi"))
local view=ui.top
local out={blitFrom=function(self,f)self.id=f.id end,paintRect=noop}
view:paintTo(out);assert(out.id==1 and images==1)
idle();assert(images==2 and out.id==1)
view:onGesture{ges="tap",pos={x=1100,y=700}}
view:paintTo(out);assert(images==2 and out.id==2)
view:onSuspend();assert(not next(tasks))
view:onResume();view:paintTo(out);idle();assert(images==3)
view:onBack();assert(alive==0 and not next(tasks))
assert(saved==2)
images=0;writes=0
assert(volume("comic.mobi"))
view=ui.top;view:paintTo(out);assert(out.id==2 and images==1 and writes==0)
assert(ctrl.comicCover() and images==2 and writes==0)
view:paintTo(out);assert(out.id==2 and ctrl.comicCover() and images==2)
view:onBack();assert(alive==0 and not next(tasks) and saved==2 and writes==0 and not ctrl.comicCover)
print("PASS MOBI single decode on resume, lazy jacket and unchanged progress")
print("PASS MOBI: zero image decodes on prepared turn, suspend, resume and exit")

-- Exercise the real comic controller with padded gray targets and synthetic records.
do
    local ffi=require("ffi")
    local original,newBuffer=str,bb.new
    local trimBox,scales
    local prev=dofile
    package.loaded["kios/test-ui"]=ui
    dofile=function(p)
        if p:find("/shot65.lua") then return {twoFingerHold=noop} end
        if p:find("/bookmarks65.lua") then return {reconcileComic=noop,mtime=noop} end
        if p:find("/trim69.lua") then return function() return unpack(trimBox) end end
        return prev(p)
    end
    function bb.new()
        local b=newBuffer()
        b.stride=1280
        b.data=ffi.new("uint8_t[?]",b.stride*1696)
        ffi.fill(b.data,b.stride*1696,123)
        function b:getType()return bb.TYPE_BB8 end
        function b:getWidth()return 1272 end
        function b:getHeight()return 1696 end
        function b:viewport(_,_,w,h)return {background=true} end
        function b:blitFrom(src,x,y,sx,sy,w,h)
            self.rect={x,y,sx,sy,w,h}
            self.data[y*self.stride+x]=20
            self.data[(y+h-1)*self.stride+x+w-1]=238
        end
        return b
    end
    local function image(w,h)
        return {getWidth=function()return w end,getHeight=function()return h end,
                free=noop,viewport=function()return {}end}
    end
    package.loaded["ui/renderimage"]={
        renderImageData=function(_,data,n,frames,w,h)return image(w,h) end,
        scaleBlitBuffer=function(_,src,w,h)
            if src.background then return newBuffer() end
            scales=scales+1
            return image(w,h)
        end
    }
    local function check(w,h,box,expected,count)
        str=original:sub(1,238)..int(w)..int(h)..original:sub(247)
        trimBox,scales,saved=box,0,nil
        device.kiosPort={nativeComic=true,w=1072,h=1448,canvas={},pageKeys=noop}
        local open=dofile(arg[1] or root.."/comic69.lua")(root,device,ctrl,{},noop)
        assert(open("comic.mobi"))
        local b=assert(ui.top:paintTo(device.kiosPort.canvas))
        assert(table.concat(b.rect,",")==expected,table.concat(b.rect,","))
        assert(scales==count)
        local x,y,_,_,dw,dh=unpack(b.rect)
        assert(b.data[y*b.stride+x]==0 and b.data[(y+dh-1)*b.stride+x+dw-1]==255)
        assert(b.data[1072]==123 and b.data[1279]==123)
        if w==1072 then
            local openFile,persisted,lastDirty=io.open
            io.open=function(path,mode)
                if path:match("comic69%.enh$") then
                    if mode=="w" then return {write=function(_,q) persisted=q;return true end,close=yes} end
                    if persisted then return {read=function()return persisted end,close=yes} end
                end
                return openFile(path,mode)
            end
            local function tap(x,y) ui.top:onGesture{ges="tap",pos={x=x,y=y}} end
            ui.setDirty=function(_,widget,mode)lastDirty=mode end
            assert(next(tasks))
            tap(638,800)
            for _,q in ipairs{"detail","off","on","detail"} do
                tap(648,1614)
                assert(persisted==q and lastDirty=="full" and not next(tasks))
            end
            tap(638,800)
            ui.top:paintTo(device.kiosPort.canvas)
            idle()
            tap(1100,700)
            assert(ctrl.comicAhead.hits==1)
            ui.top:onBack()
            saved=nil
            local reopen=dofile(arg[1] or root.."/comic69.lua")(root,device,ctrl,{},noop)
            assert(reopen("comic.mobi"))
            tap(638,800);tap(648,1614)
            assert(persisted=="off","quality was not restored")
            io.open=openFile
            ui.setDirty=noop
            print("PASS quality cycle, full redraw, cache reset, prefetched detail, restore")
        end
        ui.top:onBack()
        assert(alive==0 and not next(tasks))
    end
    check(1072,1448,{0,0,1072,1448},"0,0,0,0,1072,1448",0)
    check(1112,1488,{20,40,1072,1448},"0,0,20,40,1072,1448",0)
    check(2144,2896,{0,0,2144,2896},"0,0,0,0,1072,1448",1)
    check(400,600,{0,0,400,600},"53,0,0,0,965,1448",1)
    print("PASS native comic, offset crop, single fit, small scans and padded gray contrast")
end
