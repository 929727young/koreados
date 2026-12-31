-- One geometry for painting and hit testing. Only read Bluetooth on demand.
return function(UI,BB,label,refresh)
    local Q={}
    local service="com.lab126.btfd"
    local black,white=BB.COLOR_BLACK,BB.COLOR_WHITE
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
    local function icon(b,k,x,y,c,small)
        local scale=small and .51 or 1
        local w=small and 3 or 6
        local function line(a,b0,u,v)
            local n=math.ceil(math.max(math.abs(u-a),math.abs(v-b0))*scale/2)
            for i=0,n do
                b:paintRect(math.floor(x+scale*(a+(u-a)*i/n)-w/2),math.floor(y+scale*(b0+(v-b0)*i/n)-w/2),w,w,c)
            end
        end
        local function arc(cx,cy,r,a,z)
            for i=a,z,4 do
                local t=math.rad(i)
                b:paintRect(math.floor(x+cx+r*math.cos(t)-3),math.floor(y+cy+r*math.sin(t)-3),6,6,c)
            end
        end
        if k=="bt" then
            line(-19,-16,18,15);line(18,15,0,30);line(0,30,0,-30);line(0,-30,18,-15);line(18,-15,-19,16)
        elseif k=="wifi" then
            for r=18,46,14 do arc(0,24,r,226,314) end
            b:paintCircle(x,y+24,5,c)
        elseif k=="refresh" then
            arc(0,0,26,-29,306);line(16,-21,15,-35);line(16,-21,1,-19)
        elseif k=="cloud" then
            arc(-18,5,14,90,266);arc(1,-4,20,194,354);arc(19,7,12,-90,90);line(-18,19,19,19)
        elseif k=="lock" then
            arc(0,-8,15,180,360);line(-15,-8,-15,0);line(15,-8,15,0)
            b:paintBorder(x-23,y-3,46,34,5,c,5);line(0,10,0,16)
        elseif k=="power" then
            arc(0,2,26,-56,236);line(0,-30,0,0)
        elseif k=="usb" then
            line(0,23,0,-26);line(0,-26,-8,-16);line(0,-26,8,-16)
            line(0,12,-19,-3);line(-19,-3,-19,-12);b:paintCircle(x-19,y-13,5,c)
            line(0,4,19,-9);line(19,-9,19,-17);b:paintRect(x+14,y-22,10,10,c)
            b:paintCircle(x,y+24,7,c)
        else
            line(-28,0,10,0);line(-28,0,-14,-14);line(-28,0,-14,14)
            line(6,-25,25,-25);line(25,-25,25,25);line(25,25,6,25)
        end
    end
    function Q:bar(b)
        if self.enabled then icon(b,"bt",863,35,black,true) end
    end
    local function order(usb)
        if usb then return {"wifi","bt","refresh","cloud","lock","power","usb","exit"} end
        return {"wifi","bt","refresh","cloud","lock","power","exit"}
    end
    function Q:hit(x,y,usb)
        if y<84 or y>266 or x<28 or x>=1244 then return end
        local keys=order(usb)
        return keys[1+math.floor((x-28)*#keys/1216)]
    end
    function Q:paint(b,usb,wireless,conflict,lock)
        local keys=order(usb)
        local names={wifi="Wi-Fi",bt=self.goal~=nil and "切换中" or self.enabled==nil and "蓝牙 ?" or "蓝牙",
            refresh="刷新",cloud=conflict and "同步冲突" or "坚果云",lock=({stamp="邮票锁屏",title="书名锁屏",cover="封面锁屏"})[lock] or "锁屏",
            power="电源",usb="USB",exit="长按返回"}
        for i,k in ipairs(keys) do
            local x=math.floor(28+(i-.5)*1216/#keys)
            local on=k=="wifi" and wireless or k=="bt" and self.enabled or k=="cloud" and conflict
            b:paintCircle(x,148,55,black,on and 55 or 4)
            icon(b,k,x,148,on and white or black)
            label(b,names[k],x,239,15,black,146)
        end
        b:paintRect(50,279,1172,2,BB.COLOR_GRAY)
    end
    return Q
end
