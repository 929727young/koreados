-- All credentials go through the firmware hash-array API, never the shell.
return function(panel,label,button,linked)
    local UI=require("ui/uimanager")
    local BB=require("ffi/blitbuffer")
    local W,C="com.lab126.wifid","com.lab126.cmd"
    local sheet=require("ui/widget/container/inputcontainer"):new{
        modal=true,covers_fullscreen=false,dimen=require("ui/geometry"):new{x=0,y=0,w=1272,h=1110}}
    local function prop(action)
        local h=assert(require("liblipclua").init("com.github.koreader.networkmgr"))
        local ok,value=pcall(action,h)
        h:close()
        if not ok then error("wireless service") end
        return value
    end
    local function hash(key,row,password)
        local h=assert(require("libopenlipclua").open_no_name())
        local a,out
        local ok,value=pcall(function()
            a=h:new_hasharray()
            if row then
                a:add_hash()
                a:put_string(0,"essid",row.name)
                a:put_string(0,"secured",password and "yes" or "no")
                if password then
                    a:put_string(0,"psk",password)
                    a:put_int(0,"store_nw_user_pref",0)
                end
            end
            out=assert(h:access_hash_property(W,key,a))
            if not row then return out:to_table() or {} end
        end)
        if out then out:destroy() end
        if a then a:destroy() end
        h:close()
        if not ok then error("wireless profile") end
        return value
    end
    local function current()
        if not linked() then return end
        local ok,data=pcall(hash,"currentEssid")
        if ok and data[1] then return data[1].essid end
    end
    local function clean(name) return (name:gsub("%c"," ")) end
    local function rows(data)
        local result,seen={},{}
        for _,n in ipairs(data) do
            local name=n.essid
            if type(name)=="string" and #name>0 and not name:find("%z") then
                local flags=tostring(n.key_mgmt or ""):upper()
                local kind="系统设置"
                if flags:find("PSK") or flags=="WPA" or flags=="WPA2" then kind="密码"
                elseif (flags=="NONE" or flags=="OPEN" or flags=="") and n.secured=="no" then kind="开放" end
                local key=name.."\0"..kind
                local r=seen[key]
                if not r then
                    r={name=name,kind=kind,quality=0}
                    seen[key]=r;result[#result+1]=r
                end
                r.saved=r.saved or n.known=="yes"
                r.quality=math.max(r.quality,math.min(5,math.floor(5*(tonumber(n.signal) or 0)/math.max(1,tonumber(n.signal_max) or 5)+.5)))
            end
        end
        table.sort(result,function(a,b)
            if a.quality~=b.quality then return a.quality>b.quality end
            return a.name<b.name
        end)
        return result
    end
    local list,page,enabled,connected,message,phase,target,tries,visible
    local tick
    local function repaint() if visible then UI:setDirty(sheet,"ui",sheet.dimen) end end
    local function status(msg)
        phase,target=nil,nil
        UI:unschedule(tick);message=msg;repaint()
    end
    local function begin(mode,msg,row)
        UI:unschedule(tick)
        phase,message,target,tries=mode,msg,row,0
        repaint();UI:scheduleIn(1,tick)
    end
    local function scan()
        if not enabled then return end
        begin("start","正在搜索附近网络…")
    end
    tick=function()
        if not visible or not phase then return end
        tries=tries+1
        local ok=pcall(function()
            if phase=="start" then
                prop(function(h) h:set_string_property(W,"scan","") end)
                phase="scan"
            elseif phase=="scan" then
                if prop(function(h) return h:get_string_property(W,"scanState") end)=="idle" then
                    list=rows(hash("scanList"));page=1;connected=current()
                    status(#list>0 and "轻点连接，长按已保存网络可重输密码" or "未找到网络，请打开热点后刷新")
                end
            elseif phase=="join" then
                local name=current()
                if name==target.name then
                    connected=name;target.saved=true;status("已连接到所选网络")
                    panel:onNetworkConnected()
                end
            end
        end)
        if not phase then return end
        if tries>=20 then
            connected=current()
            status(phase=="join" and "连接未确认，请检查密码或热点后重试" or "扫描超时，请刷新")
        elseif not ok and tries>=4 then status("网络服务暂不可用，请重试")
        else UI:scheduleIn(1,tick) end
    end
    local function join(row,password,save)
        local ok=pcall(function()
            if save then hash("createProfile",row,password) end
            prop(function(h) h:set_string_property(C,"ensureConnection","wifi:"..row.name) end)
        end)
        if ok then begin("join","正在连接 "..clean(row.name).."…",row)
        else status("无法提交连接，请在系统设置中检查网络") end
    end
    local function choose(row,edit)
        if not row then return end
        if panel.transferBusy and row.name~=connected then status("传书中，请稍后切换网络");return end
        if row.saved and not edit then join(row,nil,false);return end
        if row.kind=="系统设置" then status("此网络类型请在 Kindle 系统设置中连接");return end
        local open=row.kind=="开放"
        local dialog
        local function submit()
            local pass=not open and dialog:getInputText() or nil
            if not open and (#pass<8 or (#pass>63 and not (#pass==64 and pass:match("^%x+$")))) then
                require("ui/uimanager"):show(require("ui/widget/infomessage"):new{text="密码需为 8–63 字节或 64 位十六进制",timeout=3})
                return
            end
            if not open then UI:close(dialog) end
            join(row,pass,true)
        end
        if open then
            dialog=require("ui/widget/confirmbox"):new{text="连接开放网络「"..clean(row.name).."」？",ok_text="连接",ok_callback=submit}
            UI:show(dialog)
        else
            local ime=package.loaded["pw6/ime72"] or dofile("/mnt/us/KIOS/reader-v4/ime72.lua")
            ime.show({
                title="Wi-Fi 密码 · "..clean(row.name),
                input="",
                ok_text="连接",
                password=true,
                mode="en",
                validate=function(pass)
                    if #pass<8 or (#pass>63 and not (#pass==64 and pass:match("^%x+$"))) then
                        return false,"密码需为 8–63 字节或 64 位十六进制"
                    end
                    return true
                end,
                on_confirm=function(pass) join(row,pass,true) end,
            })
        end
    end
    local function power(on)
        if not on and panel.transferBusy then status("传书中，请稍后关闭 Wi-Fi");return end
        local ok=pcall(prop,function(h)
            if on then h:set_int_property(C,"wirelessEnable",1);h:set_int_property(W,"enable",1)
            else h:set_int_property(W,"enable",0);h:set_int_property(C,"wirelessEnable",0) end
        end)
        if not ok then status("无法切换 Wi-Fi，请检查系统设置");return end
        enabled=on;connected=nil;list={};page=1
        if on then scan() else panel:onNetworkDisconnected();status("无线网络已关闭") end
    end
    function sheet:show()
        visible=true;list={};page=1;message=""
        local ok,n=pcall(prop,function(h) return h:get_int_property(W,"enable") end)
        enabled=ok and n==1 or linked()
        connected=current()
        UI:show(self,"ui",self.dimen)
        if enabled then scan() else status(ok and "点「开启」后搜索附近网络" or "网络服务不可用") end
    end
    function sheet:onBack()
        visible=false;status("")
        UI:close(self,"ui",self.dimen);UI:setDirty(panel,"ui",panel.dimen)
        return true
    end
    function sheet:onSuspend() status("已暂停，请刷新") end
    local function count() return math.max(1,math.ceil(#list/5)) end
    function sheet:paintTo(b)
        b:paintRect(0,0,1272,1110,BB.COLOR_WHITE);panel:bar(b,false)
        label(b,"‹  返回",143,143,21);label(b,"Wi-Fi",470,143,25)
        button(b,708,98,229,"刷新");button(b,966,98,242,enabled and "关闭" or "开启",enabled)
        label(b,connected and "当前网络  ·  "..clean(connected) or enabled and "尚未连接" or "Wi-Fi 已关闭",636,257,22,nil,1130)
        label(b,message,636,335,17,nil,1140)
        for i=1,5 do
            local r=list[(page-1)*5+i]
            if r then
                local y=326+i*119
                b:paintRect(50,y-58,1172,2,BB.COLOR_GRAY)
                for j=1,5 do b:paintRect(66+j*15,y+23-j*10,10,j*10,j<=r.quality and BB.COLOR_BLACK or BB.COLOR_GRAY) end
                label(b,clean(r.name),535,y,21,nil,730)
                label(b,r.name==connected and "已连接" or r.saved and "已保存" or r.kind,1072,y,18,nil,275)
            end
        end
        if #list>5 then
            label(b,"‹  上一页",195,1028,18);label(b,page.." / "..count(),636,1028,17);label(b,"下一页  ›",1077,1028,18)
        end
        b:paintRect(0,1102,1272,6,BB.COLOR_BLACK)
    end
    function sheet:onGesture(g)
        if not g or not g.pos then return true end
        local x,y=g.pos.x,g.pos.y
        local tap=g.ges=="tap"
        if (tap and (y>=1110 or y<200 and x<340)) or g.ges=="swipe" and g.direction=="north" then return self:onBack() end
        if tap and y>=80 and y<201 then
            if x>=950 then power(not enabled) elseif x>=690 and enabled then scan() end
        elseif y>=386 and y<981 and (tap or g.ges=="hold") and not phase then
            choose(list[(page-1)*5+1+math.floor((y-386)/119)],g.ges=="hold")
        elseif tap and y>=981 then
            page=math.max(1,math.min(count(),page+(x<424 and -1 or x>848 and 1 or 0)));repaint()
        end
        return true
    end
    return sheet
end
