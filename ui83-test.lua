local root="install/KIOS/reader-v4"
local function nop() end
local names,buttons,scheduled={},0,{}
local ui={event_hook={register=nop},setDirty=nop,show=function(self,w)self.top=w end,close=function(self)self.top=nil end,
    scheduleIn=function(_,t,cb) scheduled[cb]=t end,unschedule=function(_,cb)scheduled[cb]=nil end,
    getTopmostVisibleWidget=function(self)return self.top end,quit=function(self,c)self.exit=c end}
local function tick(t)
    for cb,n in pairs(scheduled) do if n==t then scheduled[cb]=nil;cb();return end end
    error("timer "..t.." missing")
end
package.loaded["ui/uimanager"]=ui
package.loaded["ui/time"]={}
package.loaded["ui/font"]={getFace=nop}
package.loaded["ui/network/manager"]={isWifiOn=function()return true end}
package.loaded["ffi/blitbuffer"]={COLOR_BLACK=0,COLOR_WHITE=255,COLOR_GRAY=128}
for _,n in ipairs{"ui/geometry","ui/widget/container/inputcontainer"} do package.loaded[n]={new=function(_,v)return v end} end
local function collect(_,s)names[#names+1]=s end
package.loaded["ui/widget/textwidget"]={new=function(_,v)collect(nil,v.text);return {getSize=function()return {h=22,w=100}end,paintTo=nop,free=nop}end}
local b={paintRect=nop,paintBorder=nop,paintCircle=nop,paintRoundedRect=function(_,x,y,w,h,_,r) if w==132 and h==110 and r==30 then buttons=buttons+1;assert(y==96 and x>=42 and x+w<=1230)end end}
local function paint(o)names={};buttons=0;o:paintTo(b);return table.concat(names,"|")end
local function g(x,y,kind)return {ges=kind or "tap",pos={x=x,y=y}}end
local N={data={}}
for i=1,8 do N.data["book/"..i.."/A.epub"]={{time=i,text="正文"..i,note="摘要",chapter="开头",star=i==7}} end
local path="book/8/A.epub"
N.data[path][2]={time=4,text="第二条",chapter="结尾",star=true}
local card=dofile(root.."/excerpts68.lua")(N,collect,function()return "A" end)
local function draw()names={};card:paint(b);return table.concat(names,"|")end
assert(draw():find("8 本书") and card.pages==2 and card.items[1].Path==path and card.items[1].duplicate)
card:gesture(g(550,420));assert(draw():find("第二条") and card.folder==path)
card:gesture(g(1030,330));assert(not draw():find("正文8") and card:gesture(g(510,420)).v.star)
card:gesture(g(112,330));assert(draw():find("8 本书") and not card.onlyStars)
card:gesture(g(1100,1480));draw();assert(card.page==2)
card:gesture(g(520,405));draw();assert(card:back());draw();assert(card.page==2)
card:gesture(g(1050,330));assert(draw():find("2 本书") and card.items[1].Path=="book/7/A.epub")
card:gesture(g(550,435));draw();N.data[card.folder]=nil;draw();assert(card.folder==nil)
print("PASS book folders: counts, same title, stars, paging, back and empty group")
local bt="0"
package.loaded.liblipclua={init=function()return {close=nop,
 get_string_property=function(_,srv,key)assert(srv=="com.lab126.btfd" and key=="BTstate");return bt end,
 set_string_property=function(_,srv,key,v)assert(srv=="com.lab126.btfd" and key=="BTenable");bt=v end}end}
local sleep,ended=0,0
local power={getCapacity=function()return 78 end,getPowerdState=function()return "active" end,
 toggleSuspend=function()sleep=sleep+1 end,frontlightIntensity=function()return 10 end,
 setIntensity=function(self,v)self.light=v end,setWarmth=function(self,v)self.warm=v end,fromNativeWarmth=function(_,v)return v end}
local device={powerd=power,canDoSwipeAnimation=nop}
local raw=dofile
function dofile(p)if p:find("wifi66") then return function()return {show=function()ui.wifi=true end}end end;return raw(p) end
local panel=dofile(root.."/controls66.lua")(device,root)
dofile(root.."/idle64.lua")(root,device,panel,ui)
local function tap(x,y,k)panel:onGesture(g(x,y,k))end
panel:begin();panel:show()
assert(paint(panel):find("蓝牙") and buttons==7)
assert(paint(panel):find("一键清理"))
tap(1050,511);assert(paint(panel):find("已清理缓存"))
panel.transferBusy=true;tap(1050,511);assert(paint(panel):find("传输或同步中"));panel.transferBusy=false
tap(114,150);assert(ui.wifi)
tap(287,150);assert(bt=="1");tick(.7);assert(paint(panel):find("蓝牙已开启"))
tap(287,150);tick(.7);assert(bt=="0" and paint(panel):find("蓝牙已关闭"))
bt=nil;tap(287,150);assert(paint(panel):find("未读取到蓝牙状态") and bt==nil)
tap(626,335);tap(630,438);assert(power.light==12 and power.warm==12)
tap(1155,150);assert(not ui.exit)
tap(984,150);assert(paint(panel):find("自动休眠由 Kindle 系统管理") and not panel.setIdle)
tap(450,211);assert(sleep==0)
tick(60);assert(not next(scheduled) or scheduled[next(scheduled)]==3)
panel.endTransfer=function()ended=ended+1;panel.endTransfer=nil end
panel.activity();tick(60);tick(120);assert(sleep==0 and ended==1)
tap(260,455);assert(sleep==1)
panel.desk={};ui.top=panel.desk
panel:show();paint(panel);assert(buttons==7)
panel:show();tap(1155,150,"hold");assert(ui.exit==0)
print("PASS native idle only, manual sleep, receiver timeout, 7 squircle controls, Bluetooth readback, sliders and hold exit")
