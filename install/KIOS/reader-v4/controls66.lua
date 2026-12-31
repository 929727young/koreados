return function(device,root)
    local UI=require("ui/uimanager")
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
    local auto=read("sync60.mode")=="on"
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
    local worker="/mnt/us/KIOS/reader-v4/pwcloud63"
    local function refresh()
        if showing then UI:setDirty(panel,"ui",panel.dimen) end
    end
    panel.refreshUSB=refresh
    local function status()
        local raw=read("status60") or ""
        local code=raw:match("^(%w+)") or ""
        local when=tonumber(raw:match(" (%d+)$")) or 0
        local label=({busy="同步中…",ok="已同步",pending="云端更新待载入",config="请在 KOReader 配置坚果云",
          http409="上次目录冲突，请点立即同步",get409="读取冲突，请检查云端路径",
          mkdir409="无法建立备份目录，请检查父目录",put409="写入冲突，已保留本地数据",
          http401="请检查应用密码",http403="请检查云端权限",http0="网络或证书异常",http412="云端已变化，稍后重试",
          conflict="两端都有修改，已保留两份",invalid="数据格式异常",missing="云端文件缺失，已暂停覆盖",
          etag="服务器未提供版本标识",["local"]="本地数据异常",large="备份超过大小限制"})[code]
        if code=="busy" and os.time()-when>35 then label="上次同步中断" end
        return code=="" and "尚未同步" or (label or code).."   "..os.date("%m/%d %H:%M",when)
    end
    function panel:apply()
        if self.usb or self.endTransfer or self.reading or (not auto and not self.manual) then return end
        local pending=io.open(root.."/pending60.json","rb")
        if pending then pending:close(); os.execute(worker.." apply >/dev/null 2>&1") end
    end
    local attempts,queued=0,false
    local function result()
        attempts=attempts+1
        if (read("status60") or ""):match("^busy") and attempts<12 then UI:scheduleIn(2,result);return end
        runtime.audit()
        panel:apply()
        refresh()
        if queued then queued=false;panel:sync("close") end
    end
    function panel:syncBusy()
        local s=read("status60") or ""
        return (last>0 and os.time()-last<3) or (s:match("^busy") and os.time()-(tonumber(s:match(" (%d+)$")) or 0)<35)
    end
    function panel:sync(reason)
        local manual=reason=="manual" or reason=="device" or reason=="cloud"
        if self.usb or self.endTransfer or asleep or (not manual and not auto) then return end
        local connected=linked()
        if not connected then wasUp=false; tip="离线，联网后同步";return end
        if not manual and level()<20 and not get(function() return power:isCharging() end,false) then
            tip="电量低于 20%，已延后";return
        end
        if reason=="online" and wasUp then return end
        wasUp=true
        self.manual=manual or self.manual
        self:apply()
        local sharing=read("legado63.mode")
        if self.book and sharing and sharing~="off" then self.book:legado("save") end
        if reason=="open" and (not sharing or sharing=="off") and os.time()-last<300 and (read("status60") or ""):match("^ok") then return end
        local raw=read("status60") or ""
        if raw:match("^busy") and os.time()-(tonumber(raw:match(" (%d+)$")) or 0)<26 then
            if reason=="close" then queued=true end
            return
        end
        tip="";last=os.time()
        local arg=(reason=="device" or reason=="cloud" or reason=="close") and " "..reason or ""
        if not runtime:launch("cloud",worker,arg) then
            tip="同步任务仍在运行或未能启动";return
        end
        UI:unschedule(result); attempts=0; UI:scheduleIn(2,result)
    end
    local function watch()
        UI:unschedule(watch)
        if asleep or not auto then return end
        if not device.screen_saver_mode then
            if not linked() then wasUp=false elseif not wasUp then panel:sync("online") end
        end
        UI:scheduleIn(90,watch)
    end
    function panel:quiet() UI:unschedule(watch) end
    function panel:activeAgain()
        if auto and not asleep then UI:unschedule(watch);UI:scheduleIn(3,watch) end
    end
    -- BOOTTIME counts suspended seconds; MONOTONIC excludes them.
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
        if self.stopUSB then self:stopUSB(true) end
        if self.stats then self.stats:block("sleep",true) end
        if not asleep then beforeSleep=sleepTotal() end
        if self.cancelPowerHold then self.cancelPowerHold() end
        quick:cancel();runtime:suspend()
        self:idleStop();asleep=true;UI:unschedule(watch);UI:unschedule(result)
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
        if self.checkUSB then self:checkUSB(1.8) end
    end
    function panel:onCharging()
        if not asleep and not device.screen_saver_mode then
            UI:setDirty("all","ui",require("ui/geometry"):new{x=0,y=0,w=1272,h=showing and 588 or 70})
        end
        if self.usbCharging then self:usbCharging() end
    end
    function panel:onNotCharging()
        if not asleep and not device.screen_saver_mode then
            UI:setDirty("all","ui",require("ui/geometry"):new{x=0,y=0,w=1272,h=showing and 588 or 70})
        end
        if self.usbNotCharging then self:usbNotCharging() end
    end
    function panel:onNetworkConnected() self:sync("online"); refresh() end
    function panel:onNetworkDisconnected() wasUp=false;refresh() end
    function panel:begin() quick:read();if auto then UI:scheduleIn(3,watch) end end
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
    local legado=false
    local function mode()
        local value=read("legado63.mode")
        return (value=="legado" or value=="root") and value or "off"
    end
    local function legStatus()
        local code=read("legado63.status") or "ready"
        return ({ready="打开 EPUB 后可同步",metadata="请检查书名、作者和目录",matched="章节已对齐",missing="云端未找到，长按本机可创建",
            incoming="有新进度，下次打开时采用",choose="进度不同，请选择",edition="版本不同，仅可按标题导入",
            identity="文件不匹配，已停止",etag="缺少版本标识",retry="请重试",clock="请校准时间",http412="云端已变化，请重试",http409="请先在阅读中同步一次"})[code] or code
    end
    function panel:battery(b,x,y,w,h,charge,isChg)
        quick:drawBattery(b,x,y,w,h,charge,isChg)
    end
    function panel:bar(b,up)
        b:paintRect(0,0,1272,69,white)
        label(b,os.date("%H:%M"),99,35,15)
        quick:chevron(b,up)
        local conn=linked()
        quick:statusIcons(b,conn,conn or wifi(),level(),charging(),self.usb==true)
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
            label(b,"KOReadOS  9.3.4",1074,130,14,nil,280)
            label(b,"自动休眠由 Kindle 系统管理",636,226,21)
            if warning~="" then label(b,warning,636,290,18)
            elseif self.lastWakeMs then label(b,"上次唤醒后界面响应  "..self.lastWakeMs.." ms",636,290,16) end
            local seconds=self.lastSlept
            local stat=seconds and ("上次锁屏期间系统挂起 "..math.floor(seconds/60).." 分 "..(seconds%60).." 秒") or "本次启动暂无系统挂起记录"
            if self.lastKeyMs then stat=stat.."   ·   电源键 "..self.lastKeyMs.." ms" end
            label(b,stat,636,365,16)
            button(b,52,406,368,"立即休眠")
            button(b,452,406,368,"重启设备")
            button(b,852,406,368,"返回 Kindle")
        elseif legado then
            label(b,"‹  返回",143,124,19)
            label(b,"Legado  章节共享",636,124,23)
            button(b,53,179,365,"关闭",mode()=="off")
            button(b,453,179,365,"legado 目录",mode()=="legado")
            button(b,853,179,365,"根目录",mode()=="root")
            local title=self.book and self.book:legado("title")
            label(b,mode()=="off" and "仅共享书名、作者和章节进度" or legStatus(),636,314,18)
            if mode()~="off" and title then
                label(b,title~="" and title or "首次创建进度文件",636,368,16)
                button(b,56,415,560,"长按采用本机")
                if title~="" then button(b,656,415,560,"长按采用 Legado") end
            else
                label(b,"请与开源阅读的 WebDAV 目录设置保持一致",636,384,17)
                if mode()~="off" then button(b,384,418,504,"立即同步") end
            end
        elseif cloud then
            label(b,"‹  返回",143,136,20)
            label(b,"坚果云",636,136,24)
            label(b,status(),636,216,18)
            button(b,56,267,560,auto and "自动同步   开" or "自动同步   关",auto)
            button(b,656,267,560,"立即同步")
            if conflict() then
                button(b,56,395,560,"长按保留本机修改")
                button(b,656,395,560,"长按采用云端修改")
            else
                label(b,tip~="" and tip or "联网、开书和关书时同步",345,449,17,nil,562)
                button(b,656,398,550,mode()=="off" and "Legado 共享  ›" or "Legado  已启用  ›")
            end
        else
            quick:paint(b,wifi(),conflict(),self.lockMode)
            for i,name in ipairs({"亮度","暖光"}) do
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
            label(b,self.usbHint or info or mem,312,511,15,nil,520)
            b:paintBorder(596,480,278,60,2,black,18)
            label(b,self.usb and "USB 已连接" or self.usbPending and "连接中…" or "USB 传书",735,510,16,nil,252)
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
        powerPage=false;warning="";cloud=false;legado=false;showing=true
        if device:canDoSwipeAnimation() then device.screen:setSwipeAnimations(false) end
        UI:show(self,"ui",self.dimen)
    end
    function panel:onBack()
        if self.stats then self.stats:block("panel",false) end
        showing=false;cloud=false;legado=false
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
                        if self.stopUSB then self:stopUSB(true) end
                        if self.leaveReader then self.leaveReader(46) else UI:quit(46) end
                        return true
                    end
                end
            elseif g.ges=="tap" then
                if y<170 then powerPage=false
                elseif y>=406 and y<=494 then
                    if blocked then warning="传输或同步中，请稍后再试"
                    elseif x>=52 and x<=420 then
                        if self:sleepNow() then return self:onBack() end
                        warning="电源状态不可用，请短按电源键"
                    elseif x>=452 and x<=820 then powerPage="restart"
                    elseif x>=852 and x<=1220 then
                        self:onBack()
                        if self.stopUSB then self:stopUSB(true) end
                        if self.leaveReader then self.leaveReader(0) else UI:quit(0) end
                        return true
                    end
                end
            end
            refresh();return true
        end
        if g.ges=="tap" and (y<74 or y>=526) then return self:onBack() end
        if legado then
            if g.ges=="tap" and y<167 then legado=false
            elseif g.ges=="tap" and y>=175 and y<274 then
                local val=x<434 and "off" or x<835 and "legado" or "root"
                local f=io.open(root.."/legado63.mode","w")
                if f then
                    f:write(val);f:close()
                    if self.book then self.book:legado("focus") end
                    if val~="off" then self:sync("open") end
                end
            elseif mode()~="off" and y>=411 and y<=512 then
                local title=self.book and self.book:legado("title")
                if title and g.ges=="hold" and (x<616 or x>656) then
                    local own=x<616
                    if self.book:legado(own and "device" or "remote") then
                        if not own then UI:setDirty("all","full") end
                        self:sync("manual")
                    end
                elseif not title and g.ges=="tap" then self:sync("manual") end
            end
            refresh();return true
        end
        if cloud and not conflict() and g.ges=="tap" and y>=398 and y<=494 and x>=656 then
            legado=true;refresh();return true
        end
        if not cloud and g.ges=="tap" and y>=477 and y<545 and x>=586 and x<884 then
            if self.manualUSB then self:manualUSB() end
            refresh();return true
        end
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
                    if self.stopUSB then self:stopUSB(true) end
                    if self.leaveReader then self.leaveReader(0) else UI:quit(0) end
                end
            elseif g.ges=="tap" then
                if action=="wifi" then networks:show()
                elseif action=="bt" then quick:toggle()
                elseif action=="refresh" then UI:setDirty("all","full")
                elseif action=="cloud" then cloud=true;refresh()
                elseif action=="lock" then self:nextLock();refresh()
                elseif action=="power" then self:openPower()
                elseif action=="exit" then quick.message="长按返回 Kindle 原生首页";refresh() end
            end
            return true
        end
        if cloud then
            if g.ges=="hold" and y>=395 and y<=483 and conflict() then
                self:sync(x<636 and "device" or "cloud");refresh();return true
            end
            if g.ges~="tap" then return true end
            if y<185 then cloud=false;refresh();return true end
        elseif (sdir=="east" or sdir=="west") and (ep or g.end_pos) and ((sp and sp.y) or y)>=285 and ((sp and sp.y) or y)<489 then
            x=math.max(305,math.min(961,(ep or g.end_pos).x))
            y=(sp and sp.y) or y
        elseif g.ges~="tap" then return true end
        if not cloud and y>=285 and y<489 then
            local warm=y>=387
            local n,m=light(warm)
            local value=math.floor(math.min(1,math.max(0,(x-305)/656))*m+.5)
            if x<283 then value=math.max(0,n-1) elseif x>989 then value=math.min(m,n+1) end
            local ok=pcall(function()
                if warm then power:setWarmth(power:fromNativeWarmth(value)) else power:setIntensity(value) end
            end)
            if not ok then tip="当前设备不支持此调节" end
        elseif cloud and y>=254 and y<372 then
            if x<636 then
                local f=io.open(root.."/sync60.mode","w")
                if f then
                    auto=not auto;f:write(auto and "on" or "off");f:close()
                    wasUp=false;tip="";self.manual=false;queued=false;watch()
                end
            else self:sync("manual") end
        end
        refresh();return true
    end
    function panel:openPower()
        if asleep or device.screen_saver_mode or self.transferBusy or self.endTransfer then return false end
        if showing and UI:getTopmostVisibleWidget()~=self then return false end
        if not showing then self:show() end
        powerPage=true;cloud=false;legado=false;warning=""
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
