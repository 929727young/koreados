local root="install/KIOS/reader-v4"
local function noop()end
local ticks,now=100,1
os.time=function()return now end
local UI={show=noop,forceRePaint=noop,close=function(self,_,mode)self.paint=mode end,
    setDirty=function(self,_,_,rect)self.rect=rect end,
    scheduleIn=function(self,n,f)self.delay=n;self.cb=f end,unschedule=function(self,f)if self.cb==f then self.cb=nil end end,
    tickAfterNext=function(self,cb) self.tick=cb end}
package.loaded["ui/uimanager"]=UI
package.loaded["ui/time"]={monotonic=function()return ticks end,to_number=tonumber,s=function(n)return n end}
for _,k in ipairs{"ui/widget/container/inputcontainer","ui/geometry","ui/font","ui/widget/textwidget","ffi/blitbuffer"} do package.loaded[k]={new=function(_,t)return t end} end
package.loaded["libs/libkoreader-lfs"]={attributes=function()return now end}
local d={canDoSwipeAnimation=noop,hibernationDelay=3600,canDeepSleep=true,last_suspend_time=20}
local c={}
dofile(root.."/lock69.lua")(root,d,c)
local ss=package.loaded["ui/screensaver"]
ss:show();now=now+50;assert(ss:close()==false and UI.paint=="partial" and not UI.cb);ticks=ticks+.01;c.wakePainted();ticks=ticks+.01;UI.tick();assert(c.lastWakeMs==20 and not c.wakePainted)
ss:show();now=now+31906;ss:close();assert(UI.paint=="full" and UI.delay==1.65);UI.tick();UI.cb();assert(UI.rect.h==208 and UI.rect.y+UI.rect.h==1696)
d.last_suspend_time=4000;ss:show();now=now+4000;ss:close();assert(not UI.cb)
ss:show();UI.tick();assert(not c.resumePaint and not c.wakePainted)
d.last_suspend_time=0;now=now+4000;ss:close();assert(UI.cb);ss:show();assert(not UI.cb)
print("PASS short cover, long suspend, late banner cleanup, rapid re-close")
