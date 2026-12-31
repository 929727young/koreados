-- Foreground resource management. No periodic wakeup or process-name sweep.
return function(device,panel,ui,sys)
    local R={low=false,workers={}}
    local function read(path)
        local f=io.open(path,"rb")
        if not f then return end
        local s=f:read(4096);f:close();return s
    end
    local tm=not sys and require("ui/time")
    local function elapsed()
        if tm.monotonic and tm.to_number then return tm.to_number(tm.monotonic()) end
        return os.time()
    end
    sys=sys or {read=read,clock=elapsed,
        spawn=function(cmd)
            local f=io.popen(cmd.." </dev/null >/dev/null 2>&1 & echo $!","r")
            if not f then return end
            local pid=tonumber(f:read("*l"));f:close();return pid
        end,
        stop=function(pid)
            local ffi=require("ffi")
            pcall(ffi.cdef,"int kill(int pid, int sig);")
            return ffi.C.kill(pid,15)==0
        end}
    local function kb(s,k) return tonumber(s:match(k..":%s*(%d+)")) end
    function R:sample(force)
        local now=sys.clock()
        if not force and self.checked and now>=self.checked and now-self.checked<4 then return self.available end
        self.checked=now
        local s=sys.read("/proc/meminfo") or ""
        local available=kb(s,"MemAvailable")
        if not available and kb(s,"MemFree") then
            available=kb(s,"MemFree")+(kb(s,"Buffers") or 0)+(kb(s,"Cached") or 0)
        end
        self.available=available
        self.total=kb(s,"MemTotal")
        local was=self.low
        if available then self.low=available<(was and 128 or 96)*1024 end
        if self.low and not was and panel.releaseShelf then
            panel.releaseShelf()
            collectgarbage("step",256)
        end
        return available
    end
    function R:label()
        local a=self:sample(true)
        if not a then return "可用内存未知" end
        local mb=math.floor(a/1024)
        return "可用 "..mb..(self.total and " / "..math.floor(self.total/1024) or "").." MB"..(self.low and " · 预读已暂停" or "")
    end
    -- Only a direct child launched here can enter the registry. Check the
    -- kernel birth tick and full argv[0] again before signalling that PID.
    local function identity(pid)
        local path="/proc/"..pid.."/"
        local stat=sys.read(path.."stat") or ""
        local fields=stat:match("^%d+ %(.+%) (.+)$")
        if not fields or fields:match("^[ZX]") then return end
        local i=0
        for v in fields:gmatch("%S+") do
            i=i+1
            if i==20 then return tonumber(v), (sys.read(path.."cmdline") or ""):match("^([^%z]+)") end
        end
    end
    local function audit()
        if device.screen_saver_mode then return end
        for kind,w in pairs(R.workers) do
            local born,exe=identity(w.pid)
            if not born or born~=w.born or exe~=w.path then
                R.workers[kind]=nil
            elseif not w.signalled then
                local age=sys.clock()-w.since
                local expired=kind=="cloud" and age>=90 and not panel:syncBusy()
                    or kind=="phone" and w.closed and sys.clock()-w.closed>=12 and not panel.endTransfer
                if expired and not panel.transferBusy and not panel.usb then
                    local tick,arg=identity(w.pid)
                    if tick==w.born and arg==w.path then
                        local ok,sent=pcall(sys.stop,w.pid)
                        w.signalled=ok and sent
                        print("[runtime914] expired",kind,w.signalled)
                    end
                end
            end
        end
    end
    local function deadline()
        if not device.screen_saver_mode then audit() end
    end
    local function phoneDeadline() deadline() end
    local function cloudDeadline() deadline() end
    function R:suspend()
        ui:unschedule(phoneDeadline);ui:unschedule(cloudDeadline)
    end
    function R:launch(kind,path,arg)
        audit()
        if self.workers[kind] then return false end
        local ok,pid=pcall(sys.spawn,path..arg)
        if not ok or not pid or pid<=1 then return false end
        local born=identity(pid)
        if born then
            self.workers[kind]={pid=pid,born=born,path=path,since=sys.clock()}
            if kind=="cloud" then
                ui:unschedule(cloudDeadline);ui:scheduleIn(92,cloudDeadline)
            end
        end
        return true
    end
    function R:closed()
        local w=self.workers.phone
        if w then
            w.closed=sys.clock()
            if not device.screen_saver_mode then
                ui:unschedule(phoneDeadline);ui:scheduleIn(13,phoneDeadline)
            end
        end
    end
    function R:trim(manual)
        audit()
        if panel.transferBusy or panel.endTransfer or panel.usb or panel:syncBusy() then
            return false,"传输或同步中，稍后再试"
        end
        if panel.releaseShelf then panel.releaseShelf() end
        local ahead=panel.book and panel.book.ahead or panel.comicAhead
        if ahead then ahead:clear() end
        if manual then collectgarbage("collect") else collectgarbage("step",512) end
        self:sample(true)
        return true,"已清理缓存"
    end
    R.audit=audit
    device.kiosMemory=R
    return R
end
