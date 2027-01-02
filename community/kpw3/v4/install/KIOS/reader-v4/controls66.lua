return function(device,root)
    local UI=assert(package.loaded["kios/test-ui"])
    local BB=require("ffi/blitbuffer")
    local Font=require("ui/font")
    local Text=require("ui/widget/textwidget")
    local black,white,gray=BB.COLOR_BLACK,BB.COLOR_WHITE,BB.COLOR_GRAY
    local power=device.powerd
    local panel=require("ui/widget/container/inputcontainer"):new{
        modal=true,covers_fullscreen=false,dimen=require("ui/geometry"):new{x=0,y=0,w=1272,h=588}}
    local runtime=dofile(root.."/runtime914.lua")(device,panel,UI)
    panel.runtime=runtime
    local function read(name)
        local f=io.open(root.."/"..name,"rb")
        if not f then return end
        local s=f:read("*l");f:close();return s
    end
    local function get(fn,default)
        local ok,v=pcall(fn);if ok and v~=nil then return v end
        return default
    end
    local function linked()
        local f=io.open("/proc/net/route","r")
        if not f then return false end
        local up=false
        for line in f:lines() do if line:match("^wlan%d+%s+00000000%s") then up=true;break end end
        f:close();return up
    end
    local function level() return tonumber(get(function()return power:getCapacity() end,0)) or 0 end
    local function charging() return get(function()return power:isCharging() end,false)==true end
    local function wifi() return get(function()return require("ui/network/manager"):isWifiOn() end,linked()) end
    local tip,wasUp,last,showing,asleep="",false,0,false,false
    local bookmarks=dofile(root.."/bookmarks65.lua")
    local shot=dofile(root.."/shot65.lua")
    local function refresh()
        if showing then UI:setDirty(panel,"ui",panel.dimen) end
    end
    function panel:apply() end
    function panel:syncBusy() return false end
    function panel:sync() end
    function panel:quiet() end
    function panel:activeAgain() end
    local clock=require("ui/time")
    local quick
    local beforeSleep
    local function sleepTotal()
        if not clock.boottime or clock.boottime_or_monotonic~=clock.boottime then return end
        local ok,value=pcall(function() return clock.to_number(clock.boottime()-clock.monotonic()) end)
        if ok then return value end
    end
    local function updateRadio()
        if asleep or device.screen_saver_mode then return end
        local was=quick.enabled
        quick:read()
        if was~=quick.enabled then
            UI:setDirty("all","ui",require("ui/geometry"):new{x=0,y=0,w=1272,h=showing and 588 or 70})
        end
    end
    function panel:onSuspend()
        UI:unschedule(updateRadio)
        if self.stats then self.stats:block("sleep",true) end
        if not asleep then beforeSleep=sleepTotal() end
        if self.cancelPowerHold then self.cancelPowerHold() end
        quick:cancel();runtime:suspend()
        self:idleStop();asleep=true
    end
    function panel:onResume()
        if self.stats then self.stats:block("sleep",false) end
        if self.cancelPowerHold then self.cancelPowerHold() end
        local after=sleepTotal()
        if beforeSleep and after then
            self.lastSlept=math.max(0,math.floor(after-beforeSleep))
            print("[power-key] suspended seconds",self.lastSlept)
        end
        beforeSleep=nil
        UI:unschedule(updateRadio);UI:scheduleIn(2.2,updateRadio)
        asleep=false;wasUp=false;runtime.audit();self:idleResume();self:activeAgain();refresh()
    end
    function panel:onCharging()
        if not asleep and not device.screen_saver_mode then
            UI:setDirty("all","ui",require("ui/geometry"):new{x=0,y=0,w=1272,h=showing and 588 or 70})
        end
    end
    function panel:onNotCharging()
        if not asleep and not device.screen_saver_mode then
            UI:setDirty("all","ui",require("ui/geometry"):new{x=0,y=0,w=1272,h=showing and 588 or 70})
        end
    end
    function panel:onNetworkConnected() self:sync("online"); refresh() end
    function panel:onNetworkDisconnected() wasUp=false;refresh() end
    function panel:begin() quick:read(); end
    local function label(b,str,x,y,size,c,w)
        local l=Text:new{text=str,face=Font:getFace("cfont",size),max_width=w or 1120,fgcolor=c or black}
        local d=l:getSize()
        l:paintTo(b,math.floor(x-d.w/2),math.floor(y-d.h/2)); l:free()
    end
    local function button(b,x,y,w,str,on)
        if on then b:paintRoundedRect(x,y,w,88,black,18)
        else b:paintBorder(x,y,w,88,3,black,18) end
        label(b,str,x+w/2,y+44,19,on and white or black,w-20)
    end
    quick=dofile(root.."/quick83.lua")(UI,BB,label,refresh)
    local networks=dofile(root.."/wifi66.lua")(panel,label,button,linked)
    local function light(warm)
        local max=warm and power.fl_warmth_max or power.fl_max
        local n=get(function()
            if warm then return power:toNativeWarmth(power:frontlightWarmth()) end
            return power:frontlightIntensity()
        end,0)
        return tonumber(n) or 0,tonumber(max) or 24
    end
    local powerPage,warning=false,""
    local cloud=false
    local marksPage=false
    local bmOffset,bmItems,bmPending=0,{},nil
    local function bookmarkItems()
        if panel.bmList then
            local ok,list=pcall(panel.bmList)
            if ok and list then return list end
        end
        return bookmarks.format(bookmarks.list(root,{}),34)
    end
    local function openBookmarks()
        bmItems=bookmarkItems()
        bmPending=nil
        bmOffset=0
        marksPage=true;powerPage=false;cloud=false
        refresh()
    end
    function panel:battery(b,x,y,w,h,charge,isChg)
        quick:drawBattery(b,x,y,w,h,charge,isChg)
    end
    function panel:bar(b,up)
        b:paintRect(0,0,1272,69,white)
        label(b,os.date("%H:%M"),99,35,15)
        quick:chevron(b,up)
        local conn=linked()
        quick:statusIcons(b,conn,conn or wifi(),level(),charging())
    end
    local function conflict()
        return not panel.reading and (read("status60") or ""):match("^conflict")
    end
    function panel:paintTo(b)
        b:paintRect(0,0,1272,self.dimen.h,white)
        self:bar(b,true)
        if powerPage=="restart" then
            label(b,"重新启动 Kindle？",636,156,28)
            label(b,"保存当前进度，退出阅读器，然后重启设备。",636,250,20)
            label(b,warning~="" and warning or "KOReadOS 不修改设备原有的启动设置。",636,322,17)
            button(b,52,406,558,"取消")
            button(b,662,406,558,"长按确认重启",true)
        elseif powerPage then
            label(b,"‹  返回",143,130,20)
            label(b,"电源",636,130,24)
            label(b,package.loaded["kios/test-label"].." 9.4 β1",1074,130,14,nil,280)
            label(b,"自动休眠由 Kindle 系统管理",636,226,21)
            if warning~="" then label(b,warning,636,290,18)
            elseif self.lastWakeMs then label(b,"上次唤醒后界面响应  "..self.lastWakeMs.." ms",636,290,16) end
            local seconds=self.lastSlept
            local stat=seconds and ("上次锁屏期间系统挂起 "..math.floor(seconds/60).." 分 "..(seconds%60).." 秒") or "本次启动暂无系统挂起记录"
            if self.lastKeyMs then stat=stat.."   ·   电源键 "..self.lastKeyMs.." ms" end
            label(b,stat,636,365,16)
            button(b,110,406,470,"立即休眠")
            button(b,692,406,470,"重启设备")
        elseif marksPage then
            label(b,"‹  返回",143,136,20)
            label(b,"全部书签",636,136,24)
            label(b,self.bmTitle and ("当前阅读 · "..self.bmTitle) or "全部书签 · 按时间排序",636,196,16,nil,1010)
            local total=#bmItems
            if total==0 then
                label(b,"还没有书签",636,320,21)
                label(b,"阅读时轻点屏幕右上角即可添加",636,384,16,nil,960)
            else
                local first=bmOffset+1
                local last=math.min(total,bmOffset+5)
                for i=first,last do
                    local it=bmItems[i]
                    local y=250+(i-first)*56
                    b:paintBorder(96,y-26,1080,52,2,gray,14)
                    label(b,bmPending==it and "再次轻点确认删除" or it.label or ("第 "..tostring(it.page).." 页"),548,y,17,nil,820)
                    label(b,it.timestr or "",1088,y,14,gray,150)
                end
                if total>5 then
                    label(b,("%d / %d"):format(math.floor(bmOffset/5)+1,math.ceil(total/5)),1184,196,14,gray,140)
                end
                label(b,"点击跳转  ·  长按后点按确认删除  ·  上下滑动翻页",636,524,14,gray,1020)
            end
        else
            quick:paint(b,wifi(),false,self.lockMode)
            for i,name in ipairs(device:hasNaturalLight() and {"亮度","暖光"} or {"亮度"}) do
                local y=335+(i-1)*104
                local n,m=light(i==2)
                label(b,name,103,y,20)
                b:paintBorder(192,y-22,64,44,2,gray,14)
                label(b,"−",224,y,26)
                local ratio=math.min(1,math.max(0,n/math.max(1,m)))
                local trackX,trackW,trackH=298,668,36
                local fillW=math.floor(trackW*ratio+.5)
                b:paintRoundedRect(trackX,y-trackH/2,trackW,trackH,white,18)
                b:paintBorder(trackX,y-trackH/2,trackW,trackH,2,gray,18)
                if fillW>=18 then
                    b:paintRoundedRect(trackX,y-trackH/2,fillW,trackH,black,18)
                    local kx=math.max(trackX+14,trackX+fillW-18)
                    b:paintRoundedRect(kx,y-10,6,20,white,3)
                elseif fillW>0 then
                    b:paintRoundedRect(trackX+4,y-12,math.max(10,fillW),24,black,10)
                end
                b:paintBorder(1008,y-22,64,44,2,gray,14)
                label(b,"+",1040,y,25)
                label(b,tostring(n),1168,y,19)
            end
            local info=quick.message or ((tip:find("网络") or tip:find("调节")) and tip)
            local mem=runtime:label()
            label(b,info or mem,465,511,15,nil,792)
            b:paintBorder(905,480,309,60,2,black,18)
            label(b,"一键清理",1059,510,16,nil,276)
        end
        b:paintRoundedRect(584,548,104,8,gray,4)
        b:paintRect(0,577,1272,2,black)
        b:paintRect(0,579,1272,9,gray)
    end
    function panel:show()
        if showing then return end
        if self.stats then self.stats:block("panel",true) end
        if quick.goal==nil then quick.message=nil;quick:read() end
        powerPage=false;warning="";cloud=false;marksPage=false;showing=true
        if device:canDoSwipeAnimation() then device.screen:setSwipeAnimations(false) end
        UI:show(self,"ui",self.dimen)
    end
    function panel:onBack()
        if self.stats then self.stats:block("panel",false) end
        showing=false;cloud=false;marksPage=false
        UI:close(self,"ui",self.dimen)
        return true
    end
    -- Unified swipe / diagonal-thumb / multiswipe / slow-pan recognizer for all KIOS views.
    function panel:swipe(g,pan)
        if not g then return nil end
        if g.ges=="pan" then
            if pan then
                if not pan.s then pan.s=g.start_pos or g.pos end
                pan.e=g.pos
            end
            return nil
        end
        local s,e
        if g.ges=="pan_release" then
            if not pan or not pan.s then return nil end
            s,e=pan.s,g.pos or pan.e
            pan.s,pan.e=nil,nil
        elseif g.ges=="swipe" or g.ges=="multiswipe" then
            if pan then pan.s,pan.e=nil,nil end
            s,e=g.pos,g.end_pos
        else
            if pan then pan.s,pan.e=nil,nil end
            return nil
        end
        if s and e then
            local dx,dy=e.x-s.x,e.y-s.y
            local ax,ay=math.abs(dx),math.abs(dy)
            if ax>=36 and ax>=ay*0.70 then return dx<0 and "west" or "east",s,e end
            if ay>=36 and ay>ax then return dy<0 and "north" or "south",s,e end
            return nil
        end
        local d=g.direction or ""
        if d:find("west",1,true) then return "west",s,e end
        if d:find("east",1,true) then return "east",s,e end
        if d=="south" or d=="north" then return d,s,e end
    end
    local panState={}
    function panel:onGesture(g)
        if not g or not g.pos then return true end
        local sdir,sp,ep=self:swipe(g,panState)
        if g.ges=="pan" then return true end
        local x,y=g.pos.x,g.pos.y
        if marksPage and (sdir=="north" or sdir=="south") then
            bmPending=nil
            local maxOffset=math.max(0,math.floor((#bmItems-1)/5)*5)
            if sdir=="south" then bmOffset=math.max(0,bmOffset-5) else bmOffset=math.min(maxOffset,bmOffset+5) end
            refresh();return true
        end
        if sdir=="north" then return self:onBack() end
        if powerPage then
            if g.ges=="tap" and (y<74 or y>=526) then return self:onBack() end
            local blocked=self.transferBusy or self.endTransfer or self:syncBusy()
            warning=""
            if powerPage=="restart" then
                if g.ges=="tap" and x<=610 and y>=406 and y<=494 then powerPage=true
                elseif g.ges=="hold" and x>=662 and x<=1220 and y>=406 and y<=494 then
                    if blocked then warning="传输或同步中，请稍后再试"
                    elseif device.screen_saver_mode then return self:onBack()
                    else
                        self:onBack()
                        if self.leaveReader then self.leaveReader(46) else UI:quit(46) end
                        return true
                    end
                end
            elseif g.ges=="tap" then
                if y<170 then powerPage=false
                elseif y>=406 and y<=494 then
                    if blocked then warning="传输或同步中，请稍后再试"
                    elseif x>=110 and x<=580 then
                        if self:sleepNow() then return self:onBack() end
                        warning="电源状态不可用，请短按电源键"
                    elseif x>=692 and x<=1162 then powerPage="restart"
                    end
                end
            end
            refresh();return true
        end
        if marksPage then
            if g.ges=="hold" then
                local first=bmOffset+1
                for i=first,math.min(#bmItems,bmOffset+5) do
                    local rowy=250+(i-first)*56
                    if y>=rowy-28 and y<=rowy+28 and bmItems[i] then
                        local it=bmItems[i]
                        bmPending=it
                        refresh();return true
                    end
                end
                return true
            end
            if g.ges=="tap" then
                if y<74 then return self:onBack() end
                if y<180 and x<320 then marksPage=false;refresh();return true end
                if y>=540 then return self:onBack() end
                local first=bmOffset+1
                for i=first,math.min(#bmItems,bmOffset+5) do
                    local rowy=250+(i-first)*56
                    if y>=rowy-28 and y<=rowy+28 and bmItems[i] then
                        local it=bmItems[i]
                        if bmPending then
                            if bmPending==it then
                                local ok,done=pcall(function()
                                    if self.bmDelete then return self.bmDelete(it) end
                                    return bookmarks.removeStore(root,it)
                                end)
                                bmItems=bookmarkItems()
                                bmOffset=math.min(bmOffset,math.max(0,math.floor((#bmItems-1)/5)*5))
                                if not ok or not done then quick.message="删除失败，请重开原书检查" end
                            end
                            bmPending=nil;refresh();return true
                        end
                        if not it.path or dofile(root.."/sync41.lua").book_id(it.path)~=it.bid then return true end
                        local check=io.open(it.path,"rb")
                        if not check then quick.message="原书已移动或删除";self:onBack();return true end
                        check:close()
                        self:onBack()
                        self:openBookmark(it)
                        UI:setDirty("all","full")
                        return true
                    end
                end
            end
            return true
        end
        if g.ges=="tap" and (y<74 or y>=526) then return self:onBack() end
        if not cloud and g.ges=="tap" and y>=477 and y<545 and x>=890 and x<1240 then
            local _,msg=runtime:trim(true)
            quick.message=msg.."  ·  "..runtime:label()
            refresh();return true
        end
        if not cloud and y<280 then
            local action=quick:hit(x,y)
            if g.ges=="hold" and action=="exit" then
                if self.transferBusy or self.endTransfer or self:syncBusy() then
                    quick.message="传输或同步中，请稍后再试";refresh()
                else
                    if self.leaveReader then self.leaveReader(0) else UI:quit(0) end
                end
            elseif g.ges=="tap" then
                if action=="wifi" then networks:show()
                elseif action=="shot" then self:takeScreenshot()
                elseif action=="refresh" then UI:setDirty("all","full")
                elseif action=="marks" then openBookmarks()
                elseif action=="lock" then self:nextLock();refresh()
                elseif action=="power" then self:openPower()
                elseif action=="exit" then quick.message="长按返回 Kindle 原生首页";refresh() end
            end
            return true
        end
        refresh();return true
    end
    function panel:openBookmark(it)
        if not it then return end
        if self.bmGo then
            self.bmGo(it)
            return
        end
        if self.openBook and it.path then
            local kind=it.kind=="comic" and "MOBI" or "EPUB"
            local target
            if it.kind=="comic" then
                target={page=tonumber(it.key) or it.page}
            else
                target={kind="epub",xp=it.key,page=it.page}
            end
            self.openBook(it.path,kind,target)
        end
    end
    function panel:takeScreenshot()
        if not showing then return end
        self:onBack()
        UI:scheduleIn(0.6,function()
            local path,err=shot.capture(device)
            local msg=path and ("截图已保存  "..path:gsub("^/mnt/us/","")) or ("截图失败  "..tostring(err or ""))
            print("[shot]",path or err)
            if panel.notify then pcall(panel.notify,msg) end
        end)
    end
    function panel:openPower()
        if asleep or device.screen_saver_mode or self.transferBusy or self.endTransfer then return false end
        if showing and UI:getTopmostVisibleWidget()~=self then return false end
        if not showing then self:show() end
        powerPage=true;cloud=false;marksPage=false;warning=""
        refresh()
        return true
    end
    function panel:powerGesture(g)
        if g.ges=="hold" and g.pos.y<74 and math.abs(g.pos.x-636)<160 then return self:openPower() end
    end
    -- Listen alongside powerd. No exclusive grab, polling, or synthetic
    -- button event: short press, wake, cover and emergency reset stay native.
    local function installPowerKey()
        local input=device.input
        if not input or not input.registerEventAdjustHook then return end
        local delay=2
        local down,shown,stamp,pulse
        local function eventTime(ev)
            local t=ev.time
            if t and t.sec and t.usec then return tonumber(t.sec)+tonumber(t.usec)/1000000 end
        end
        local function blocked()
            return asleep or device.screen_saver_mode or panel.transferBusy or panel.endTransfer
        end
        local function present()
            if not down or shown then return end
            if pulse then
                -- Key-only controller may emit one immediate press/release pair.
                -- A pulse cannot establish hold duration. Allow native sleep first.
                pulse=nil;down=nil;stamp=nil
                if blocked() then return end
                local ok,state=pcall(device.powerd.getPowerdState,device.powerd)
                if not ok or (state~="active" and state~="Active") then return end
                print("[power-key] pulse still active")
            end
            if blocked() then return end
            shown=panel:openPower()
            if shown then print("[power-key] menu") end
        end
        local function cancel()
            if down then UI:unschedule(present) end
            down=nil;shown=false;stamp=nil;pulse=nil
        end
        panel.cancelPowerHold=cancel
        local function observe(_,ev)
            if pulse and (ev.type==3 or (ev.type==1 and ev.value==1)) then cancel() end
            if ev.type~=1 or ev.code~=116 then return end -- EV_KEY / KEY_POWER
            if ev.value==0 then
                if down then
                    -- Both edges may be delivered together after a slow repaint.
                    local finish=eventTime(ev)
                    local elapsed=clock.to_number(clock.monotonic()-down)
                    if stamp and finish and finish>=stamp and finish-stamp<60 then
                        elapsed=finish-stamp
                    end
                    panel.lastKeyMs=math.floor(elapsed*1000+.5)
                    print("[power-key] release ms",panel.lastKeyMs)
                    if stamp and finish and panel.lastKeyMs<=10 and not shown and not blocked() then
                        pulse=true
                        return
                    end
                    if panel.lastKeyMs>=delay*1000 then present() end
                    cancel()
                end
            elseif ev.value==1 and not down and not blocked() then
                shown=false;stamp=eventTime(ev)
                down=clock.monotonic()
                UI:scheduleIn(delay,present)
                print("[power-key] down")
            end
        end
        input:registerEventAdjustHook(observe)
        -- FBInk sees this key-only device, but the default Kindle scan omits it.
        -- Identify by kernel name, as event numbers change across reboots.
        local fs=require("libs/libkoreader-lfs")
        for node in fs.dir("/sys/class/input") do
            if node:match("^event%d+$") then
                local f=io.open("/sys/class/input/"..node.."/device/name","r")
                if f then
                    local name=f:read("*l");f:close()
                    if name=="bd71828-pwrkey" then
                        local path="/dev/input/"..node
                        local fd=(input.opened_devices and input.opened_devices[path]) or input:open(path,name)
                        print("[power-key]",fd and "observing" or "not opened",node)
                        break
                    end
                end
            end
        end
    end
    local attached,reason=pcall(installPowerKey)
    if not attached then print("[power-key] input fallback",reason) end
    return panel
end
