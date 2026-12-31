-- One geometry for painting and hit testing. Modern smartphone-inspired
-- e-ink status bar and 7-tile squircle dropdown control center.
return function(UI,BB,label,refresh)
    local Q={}
    local service="com.lab126.btfd"
    local black,white,gray=BB.COLOR_BLACK,BB.COLOR_WHITE,BB.COLOR_GRAY
    local function access(fn)
        local ok,h=pcall(function() return require("liblipclua").init("com.github.kios.bluetooth") end)
        if not ok or not h then return end
        local good,result=pcall(fn,h)
        pcall(h.close,h)
        if good then return result end
    end
    function Q:read()
        self.enabled=access(function(h)
            for _,fn in ipairs({"get_string_property","get_int_property"}) do
                local ok,value=pcall(h[fn],h,service,"BTstate")
                if ok then
                    local v=tostring(value):lower():gsub("%s","")
                    if v=="on" or v=="true" or v=="1" or v=="yes" then return true end
                    if v=="off" or v=="false" or v=="0" or v=="no" then return false end
                end
            end
        end)
    end
    local tries=0
    local function verify()
        Q:read()
        tries=tries+1
        if Q.enabled==Q.goal then
            Q.message=Q.enabled and "蓝牙已开启" or "蓝牙已关闭"
            Q.goal=nil
        elseif tries>=4 then
            Q.message="蓝牙状态未确认，请在 Kindle 设置中检查"
            Q.goal=nil
        else UI:scheduleIn(1.5,verify) end
        refresh()
    end
    function Q:cancel()
        UI:unschedule(verify)
        self.goal=nil;self.message=nil
    end
    function Q:toggle()
        if self.goal~=nil then return end
        self:read()
        if self.enabled==nil then self.message="未读取到蓝牙状态，请在 Kindle 设置中检查";refresh();return end
        local want=not self.enabled
        local wrote=access(function(h)
            local v=want and 1 or 0
            local ok,result=pcall(h.set_string_property,h,service,"BTenable",tostring(v))
            if not ok or result==false then ok,result=pcall(h.set_int_property,h,service,"BTenable",v) end
            return ok and result~=false
        end)
        if wrote then
            self.message=want and "正在开启蓝牙…" or "正在关闭蓝牙…"
            self.goal=want;tries=0;UI:scheduleIn(.7,verify)
        else self.message="无法切换蓝牙，请在 Kindle 设置中检查" end
        refresh()
    end

    -- Smooth rounded-cap vector stroke primitives (crisp on 300ppi Carta 1300)
    local function dot(b,px,py,t,c)
        local r=math.max(1,math.floor(t/2+.5))
        if r>=2 then
            b:paintCircle(math.floor(px+.5),math.floor(py+.5),r,c)
        else
            local s=math.max(1,math.floor(t+.5))
            b:paintRect(math.floor(px-s/2+.5),math.floor(py-s/2+.5),s,s,c)
        end
    end
    local function stroke(b,x0,y0,x1,y1,t,c)
        local dx,dy=x1-x0,y1-y0
        local n=math.max(1,math.ceil(math.sqrt(dx*dx+dy*dy)/math.max(1,t*.35)))
        for i=0,n do
            dot(b,x0+dx*i/n,y0+dy*i/n,t,c)
        end
    end
    local function arc(b,cx,cy,rad,a0,a1,t,c)
        local step=math.max(1.5,math.min(3.5,84/math.max(10,rad)))
        local a=a0
        while a<=a1 do
            local r=math.rad(a)
            dot(b,cx+rad*math.cos(r),cy+rad*math.sin(r),t,c)
            a=a+step
        end
        local r=math.rad(a1)
        dot(b,cx+rad*math.cos(r),cy+rad*math.sin(r),t,c)
    end

    -- Modern slender Bluetooth rune
    local function drawBluetooth(b,x,y,scale,t,c)
        local function l(ax,ay,ux,uy)
            stroke(b,x+ax*scale,y+ay*scale,x+ux*scale,y+uy*scale,t,c)
        end
        l(0,-24,0,24)
        l(0,-24,13,-12);l(13,-12,-12,11)
        l(0,24,13,12);l(13,12,-12,-11)
    end

    -- Modern SF-Symbols / phone-grade Wi-Fi arcs
    local function drawWifi(b,x,y,scale,t,c,off)
        local cy=y+18*scale
        local wc=off and gray or c
        arc(b,x,cy,13*scale,228,312,t,wc)
        arc(b,x,cy,24*scale,228,312,t,wc)
        arc(b,x,cy,35*scale,228,312,t,wc)
        b:paintCircle(math.floor(x+.5),math.floor(cy+.5),math.max(2,math.floor(3.8*scale+.5)),wc)
        if off then
            local dx,dy=23*scale,18*scale
            stroke(b,x-dx,y-dy,x+dx,y+dy,t+3,white)
            stroke(b,x-dx,y-dy,x+dx,y+dy,math.max(2,t-.4),black)
        end
    end

    -- Modern pill-capsule smartphone battery (shared by status bar & EPUB footer)
    function Q:drawBattery(b,x,y,w,h,charge,charging)
        local pct=math.max(0,math.min(100,math.floor(charge or 0)))
        local rad=math.max(6,math.floor(h*.32))
        local bw=2
        local capW=h>=26 and 4 or 3
        local capH=math.max(8,math.floor(h*.42))
        local capY=y+math.floor((h-capH)/2)
        b:paintRoundedRect(x,y,w,h,white,rad)
        b:paintBorder(x,y,w,h,bw,black,rad)
        -- Detached subtle rounded terminal nub (iOS / HarmonyOS style)
        b:paintRoundedRect(x+w+3,capY,capW,capH,black,2)
        local pad=bw+2
        local innerW,innerH=w-pad*2,h-pad*2
        if pct>0 and innerW>0 and innerH>0 then
            local fw=math.max(4,math.floor(innerW*pct/100+.5))
            b:paintRoundedRect(x+pad,y+pad,fw,innerH,black,math.max(2,rad-3))
        end
        if charging then
            -- Sleek modern lightning bolt with crisp white knockout halo
            local cx,cy=x+w/2,y+h/2
            local s=h/28
            local function bolt(t,col)
                stroke(b,cx+2.5*s,cy-10*s,cx-4.5*s,cy+0.8*s,t,col)
                stroke(b,cx-4.5*s,cy+0.8*s,cx+3.5*s,cy+0.8*s,t,col)
                stroke(b,cx+3.5*s,cy+0.8*s,cx-2.5*s,cy+10*s,t,col)
            end
            bolt(math.max(4,math.floor(5.5*s+.5)),white)
            bolt(math.max(2,math.floor(2.6*s+.5)),black)
        end
    end

    -- Minimalist smartphone top grabber pill (collapsed) / fine upward chevron (expanded)
    function Q:chevron(b,up)
        local cx,cy=636,35
        if up then
            stroke(b,cx-14,cy+5,cx,cy-5,3,black)
            stroke(b,cx,cy-5,cx+14,cy+5,3,black)
        else
            b:paintRoundedRect(cx-28,cy-3,56,6,gray,3)
        end
    end

    function Q:statusIcons(b,connected,wifiOn,charge,charging,usbOn)
        -- Modern airy right cluster at y=35: [USB pill] [BT] [Wi-Fi] [78%] [Capsule Battery]
        local cursor=972
        if self.enabled then
            drawBluetooth(b,cursor,35,.48,2.4,black)
            cursor=cursor-46
        end
        if usbOn then
            b:paintRoundedRect(cursor-48,22,56,26,black,8)
            label(b,"USB",cursor-20,35,11,white,52)
        end
        if connected then
            drawWifi(b,1022,35,.64,2.8,black,false)
        elseif wifiOn then
            drawWifi(b,1022,35,.64,2.8,gray,false)
        else
            drawWifi(b,1022,35,.64,2.8,black,true)
        end
        local pct=math.max(0,math.min(100,math.floor(charge or 0)))
        label(b,pct.."%",1104,35,14)
        self:drawBattery(b,1154,21,58,28,pct,charging)
    end

    -- Modern refined 4px vector icons for the 7 control center squircle tiles
    local function icon(b,k,x,y,c)
        local t=4.2
        local function l(a,b0,u,v) stroke(b,x+a,y+b0,x+u,y+v,t,c) end
        if k=="bt" then
            drawBluetooth(b,x,y,.92,t,c)
        elseif k=="wifi" then
            drawWifi(b,x,y,.92,t,c,false)
        elseif k=="refresh" then
            arc(b,x,y,21,-28,295,t,c)
            l(13,-17,13,-29);l(13,-17,1,-16)
        elseif k=="cloud" then
            arc(b,x-16,y+5,11,90,266,t,c)
            arc(b,x,y-4,17,194,352,t,c)
            arc(b,x+16,y+6,10,-90,90,t,c)
            l(-16,16,16,16)
        elseif k=="lock" then
            arc(b,x,y-7,12,180,360,t,c)
            l(-12,-7,-12,-1);l(12,-7,12,-1)
            b:paintBorder(x-20,y-2,40,28,3,c,8)
            l(0,9,0,15)
        elseif k=="power" then
            arc(b,x,y+2,20,-52,232,t,c)
            l(0,-23,0,-2)
        else
            l(-21,0,8,0);l(-21,0,-10,-11);l(-21,0,-10,11)
            l(4,-20,20,-20);l(20,-20,20,20);l(20,20,4,20)
        end
    end

    function Q:bar(b)
        if self.enabled then drawBluetooth(b,972,35,.48,2.4,black) end
    end

    -- Always 7 clean balanced tiles (USB runs silently like a smartphone)
    local keys={"wifi","bt","refresh","cloud","lock","power","exit"}
    function Q:hit(x,y)
        if y<84 or y>274 or x<42 or x>=1230 then return end
        return keys[1+math.floor((x-42)*#keys/1188)]
    end
    function Q:paint(b,wireless,conflict,lock)
        local names={wifi="Wi-Fi",bt=self.goal~=nil and "切换中" or self.enabled==nil and "蓝牙 ?" or "蓝牙",
            refresh="刷新",cloud=conflict and "同步冲突" or "坚果云",lock=({stamp="邮票锁屏",title="书名锁屏",cover="封面锁屏"})[lock] or "锁屏",
            power="电源",exit="长按返回"}
        local tileW,tileH,rad=132,110,30
        local stride=1188/#keys
        for i,k in ipairs(keys) do
            local x=math.floor(42+(i-.5)*stride)
            local on=k=="wifi" and wireless or k=="bt" and self.enabled or k=="cloud" and conflict
            local lx,ty=x-math.floor(tileW/2),96
            if on then
                b:paintRoundedRect(lx,ty,tileW,tileH,black,rad)
            else
                b:paintRoundedRect(lx,ty,tileW,tileH,white,rad)
                b:paintBorder(lx,ty,tileW,tileH,2,black,rad)
            end
            icon(b,k,x,ty+math.floor(tileH/2),on and white or black)
            label(b,names[k],x,238,14,black,152)
        end
        b:paintRect(52,276,1168,2,gray)
    end
    return Q
end
