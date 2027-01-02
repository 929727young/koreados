for i=1,#arg do assert(loadfile(arg[i])) end
local viewport=dofile("viewport.lua")
local BB={new=function(w,h)
    assert(w==1272 and h==1696)
    return {fill=function() end}
end}
local Geom={new=function(_,r) return r end}
local native={}
function native:show(w,m,r) assert(self==native);return r end
native.setDirty=native.show
native.close=native.show
local function open(model,w,h)
    return viewport.open({model=model,screen={getWidth=function() return w end,
        getHeight=function() return h end}},native,BB,Geom)
end
for _,model in ipairs({"KindleVoyage","KindlePaperWhite3","KindlePaperWhite4","KindleBasic4","KindleBasic5",
                       "KindlePaperWhite5","KindlePaperWhite5SE"}) do
    local w,h=1072,1448
    if model:find("White5") then w,h=1236,1648 end
    local freed=0
    package.loaded["ui/renderimage"]={scaleBlitBuffer=function(_,src,x,y,release)
        assert(x==w and y==h and release==false)
        return {free=function() freed=freed+1 end}
    end}
    local p=open(model,w,h)
    local widget={paintTo=function(_,b) assert(b==p.canvas) end,onGesture=function(_,g) return g end}
    local ui=p.ui
    ui:show(widget)
    ui:show(widget)
    widget:paintTo({blitFrom=function(_,frame,x,y,sx,sy,width,height)
        assert(width==w and height==h and x==0 and y==0)
    end})
    assert(freed==1)
    local original={}
    local comic={nativeComic=p.nativeComic,paintTo=function() return original end,onGesture=function() end}
    ui:show(comic)
    local seen=false
    comic:paintTo({blitFrom=function(_,page,x,y,sx,sy,width,height)
        assert(page==original and width==w and height==h and x==0 and y==0)
        seen=true
    end})
    assert(seen and freed==1,"comic was scaled twice")
    for _,x in ipairs({0,w-1,math.floor(w/2)}) do
        for _,y in ipairs({0,h-1,math.floor(h/2)}) do
            local g={pos={x=x,y=y},relative={x=-30,y=48},span=850,distance=50,direction="south"}
            local a=widget:onGesture(g)
            assert(g.span==850 and math.abs(a.span-425*(1272/w+1696/h))<0.001)
            assert(g.pos.x==x and g.pos.y==y and a.relative.x<0 and a.relative.y>0)
            assert(a.pos.x==math.floor((x+.5)*1272/w) and a.pos.y==math.floor((y+.5)*1696/h))
            local r=ui:setDirty(widget,"ui",{x=a.pos.x,y=a.pos.y,w=1,h=1})
            assert(r.x<=x and r.x+r.w>x and r.y<=y and r.y+r.h>y)
        end
    end
    local r={x=0,y=0,w=1272,h=588}
    local close=ui:close(widget,"ui",r)
    assert(close.w==w and close.h==math.ceil(588*h/1696))
    assert(ui:show({},"ui",r)==r and ui:setDirty("all","ui",r).w==w)
    assert(not pcall(open,model,h,w))
end
assert(not pcall(open,"KindlePaperWhite3",1272,1696))
assert(not pcall(open,"unknown",1072,1448))
local cache=dofile("ahead83.lua").new({},{model="KindlePaperWhite3"})
cache:plan(3,"test")
assert(cache.draws==0)
print("PASS: "..#arg.." Lua files, 7 model profiles, gesture/refresh, native dialogs, KPW3 prefetch")
local compat=dofile("compat.lua")
assert(not compat.supportsHelpers("3.0.35-lab126") and not compat.supportsHelpers(nil))
assert(compat.supportsHelpers("3.2.0") and compat.supportsHelpers("5.10.1-lab126"))
local tree={["/mnt/us/book"]={"测试","ignore.sdr","secret","b.epub",".hidden.epub"},
    ["/mnt/us/book/测试"]={"书.EPUB","doc.txt"},["/mnt/us/documents"]={"a.epub","dictionaries"}}
local rows=compat.scan{
    dir=function(path)
        local i=0
        return function() i=i+1;return tree[path][i] end
    end,
    symlinkattributes=function(path)
        if path:match("secret$") then return "link" end
        return tree[path] and "directory" or "file"
    end
}
assert(#rows==3 and rows[2].Path=="/mnt/us/book/测试/书.EPUB" and rows[3].Path=="/mnt/us/documents/a.epub")
package.loaded["ui/renderimage"]={scaleBlitBuffer=function(_,src,w,h,release)
    assert(w==1072 and h==1448 and release==false)
    return {free=function() end}
end}
local p=open("KindlePaperWhite3",1072,1448)
local popup={dimen={x=104,y=300,w=1064,h=1050},paintTo=function()end,onGesture=function()end}
p.ui:show(popup)
local region=p.ui:setDirty(popup,"ui",popup.dimen)
local checked=false
popup:paintTo({blitFrom=function(_,frame,x,y,sx,sy,w,h)
    assert(x==sx and y==sy and x>0 and y>0 and w==region.w and h==region.h)
    assert(x+w<1072 and y+h<1448)
    checked=true
end})
assert(checked)
print("PASS: legacy Linux fallback and bounded popup blit")
local voyage=open("KindleVoyage",1072,1448)
local events,blocked,rtl={},false,false
local reader={paintTo=function() end,onGesture=function(_,g)
    assert(g.ges=="swipe" and g.pos.x==636 and g.pos.y==848)
    table.insert(events,g.direction)
    return true
end}
local top=reader
function native:getTopmostVisibleWidget() return top end
voyage:pageKeys(reader,function() return blocked end,function() return rtl end)
voyage.ui:show(reader)
local function press(key) return reader:onKeyPress{key=key} end
assert(press("LPgFwd") and press("LPgBack"))
rtl=true
assert(press("RPgFwd") and press("RPgBack"))
blocked=true
press("LPgFwd")
blocked=false;top={}
press("LPgFwd")
assert(not press("Other") and table.concat(events,",")=="west,east,east,west")
local function delay(model,low)
    local scheduled
    local device={model=model,kiosMemory={sample=function() end,available=500*1024,low=low}}
    local cache=dofile("ahead83.lua").new({scheduleIn=function(_,dt) scheduled=dt end},device,
        {},{},{},{},function() return 2 end)
    cache:plan(1,"a")
    return scheduled
end
assert(not delay("KindleVoyage") and not delay("KindlePaperWhite3"))
assert(delay("KindlePaperWhite4")==1 and delay("KindlePaperWhite5")==.38)
assert(not delay("KindlePaperWhite5SE",true))
print("PASS: KV page keys, RTL, menu guards and PW3/4/5 prefetch limits")
