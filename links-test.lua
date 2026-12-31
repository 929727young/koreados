local s={page=3,count=80,doc={},toc={{page=30,title="第七章"}}}
local doc=s.doc
local target,reads,calls,jumps="/note",0,0,0
local top,height,external,freed
local function noop()end
function doc:getPageLinks(internal)
    assert(internal==false)
    reads=reads+1
    return {
        {section=target,a_xpointer="/src",segments={{x0=500,y0=301,x1=517,y1=319}}},
        {section="/chapter",segments={{x0=552,y0=301,x1=720,y1=335}}},
        {uri="https://example.org/?a=1&b=2",segments={{x0=210,y0=1222,x1=510,y1=1265}}},
        {section="/pic",segments={{x0=220,y0=900,x1=500,y1=1000}}},
        {uri="file:///etc/passwd",segments={{x0=100,y0=500,x1=150,y1=580}}},
    }
end
function doc:getPageFromXPointer(x)
    return ({["/src"]=3,["/note"]=72,["/chapter"]=30,["/pic"]=43})[x] or tonumber(x:match("p(%d+)"))
end
function doc:getXPointer()return "p"..s.page end
function doc:gotoXPointer(x)jumps=jumps+1;s.page=self:getPageFromXPointer(x) end
function doc:getCurrentPage()return s.page end
function doc:isXPointerInDocument(x)return self:getPageFromXPointer(x)~=nil end
function doc:isLinkToFootnote(src,t,flags,max)
    calls=calls+1
    if src=="/src" and t=="/note" then return true,"ok",nil,"start","end" end
end
function doc:getHTMLFromXPointers(a,b)if a=="start" and b=="end" then return "<p>"..string.rep("测试长脚注",120).."</p>" end end
function doc:getHTMLFromXPointer(x)
    if x=="/chapter" then return "<h2>第七章</h2>" end
    if x=="/pic" then return '<img src="images/a.png"/>' end
    return "<p>普通解释</p>"
end
function doc:getDocumentFileContent(x)if x=="images/a.png" then return "data" end end
local links=dofile("install/KIOS/reader-v4/links82.lua")(s,{
    em=42,refresh=function(y,h) top,height=y,h end,
    plain=function(x)return x:gsub("<[^>]*>","") end,
    image=function(data) return {free=function()freed=true end,getWidth=function()return 80 end,getHeight=function()return 80 end} end,
    browser=function(url)external=url;return true end})
local function tap(x,y,g,dir) return links:gesture({ges=g or "tap",pos={x=x,y=y},direction=dir}) end
local function painted()
    local spans={}
    local function label(_,str)spans[#spans+1]=str end
    links:paint({paintRect=noop,paintBorder=noop,blitFrom=noop},label,label)
    return table.concat(spans," ")
end
assert(not tap(20,500) and not tap(200,150) and reads==1)
assert(not tap(511,302,"swipe","west") and not tap(511,302,"hold"))
assert(tap(491,301) and links:active() and top>900 and height<=763)
assert(painted():find("注释") and painted():find("下一页") and s.page==3)
assert(tap(510,1311,"swipe","west") and painted():find("上一页"))
assert(tap(10,20) and not links:active() and jumps==0)
assert(tap(506,310) and calls==1)
assert(tap(1000,1660) and s.page==72 and painted():find("返回原文"))
assert(tap(115,1650) and s.page==3 and not links:active())
assert(tap(550,305) and s.page==30 and not links:active())
assert(links:back() and s.page==3 and not links:back())
links:remember("/src");assert(links:hasBack())
assert(tap(416,1650) and not links:hasBack())
assert(tap(290,1240) and top==0 and not external and painted():find("外部链接"))
assert(links:back() and not external)
assert(tap(290,1240) and tap(1030,height-50) and external=="https://example.org/?a=1&b=2")
assert(tap(120,520) and painted():find("不可用") and links:back())
assert(tap(230,930) and height==1696)
painted()
assert(tap(300,1200) and freed)
target="/src";s.layout65=2
assert(tap(511,310) and painted():find("书内预览") and painted():find("普通解释"))
assert(links:back() and s.page==3)
doc.getPageLinks=function()error("older engine")end
s.layout65=3
assert(not tap(100,400))
doc.getLinkFromPosition=function()return "/note","/src" end
assert(tap(511,310) and links:active())
print("PASS links: tap priority, hit slop, cache, pages, return, browser, blocked URI, image, fallback")
