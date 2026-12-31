-- koreados maintenance. No wake alarm, no background service.
-- The only book files this module can remove are in the two koreados trash layouts.
return function(root,sync,UI,device,controls,desk,text)
    local fs=require("libs/libkoreader-lfs")
    local attr=fs.symlinkattributes
    local week=7*24*60*60
    local function mode(p) return attr(p,"mode") end
    local function valid(t)
        return type(t)=="number" and t>=1577836800 and t<4102444800
    end
    local function read(p,n)
        if mode(p)~="file" then return end
        local f=io.open(p,"rb")
        if not f then return end
        local v=f:read(n+1);f:close()
        if v and #v<=n then return v end
    end
    local function isdir(p)
        local prefix=""
        for part in p:gmatch("[^/]+") do
            prefix=prefix=="" and (p:sub(1,1)=="/" and "/" or "")..part or prefix.."/"..part
            if mode(prefix)~="directory" then return false end
        end
        return true
    end
    local function regularOrNew(p)
        local kind=mode(p)
        return not kind or kind=="file"
    end
    local config=root.."/maintenance91.cfg"
    local report=root.."/maintenance91.txt"
    local log=root.."/reader.log"
    local C={logs=false,trash=false,cleared=0,skipped=0,lastRun=0,lastLog=0}
    local pref=read(config,32)
    if pref then
        local a,b=pref:match("^([01]) ([01])%s*$")
        C.logs=a=="1";C.trash=b=="1"
    elseif mode(config) then C.trash=false end
    local line=read(report,100) or ""
    local a,b,c,d=line:match("^(%d+) (%d+) (%d+) (%d+)%s*$")
    if a then C.lastRun=tonumber(a);C.lastLog=tonumber(b);C.cleared=tonumber(c);C.skipped=tonumber(d) end
    local function save()
        if regularOrNew(report) then
            return sync.atomic_write(report,("%d %d %d %d\n"):format(C.lastRun,C.lastLog,C.cleared,C.skipped))
        end
    end
    local function rotate(now)
        if not C.logs or not isdir(root) then return end
        if not valid(C.lastLog) or C.lastLog>now then C.lastLog=now;save() end
        if mode(log)~="file" then return end
        io.stdout:flush();io.stderr:flush()
        local size=attr(log,"size")
        local due=now-C.lastLog>=week
        if not size or (not due and size<=65536) then return end
        -- The launcher and reader both append to this inode. Never unlink it.
        local tail=""
        if not due then
            local f=io.open(log,"rb")
            if not f then return end
            if f:seek("end",-32768) then tail=f:read(32768) end
            f:close()
            if not tail or #tail~=32768 then return end
            tail=tail:gsub("^[^\n]*\n","",1)
        end
        if mode(log)~="file" then return end
        local f=io.open(log,"wb")
        if not f then return end
        local ok=f:write(tail)
        if f:close() and ok then
            if due then C.lastLog=now;save() end
            print("[care91] log",due and "weekly" or "size")
        end
    end
    local bins={
        {base="/mnt/us/book/.pw-trash",meta="original.txt",book="book.epub",side="book.sdr",epub=true},
        {base=root.."/recycle69",meta="origin",book="media",side="side"},
    }
    local formats={epub=true,mobi=true,azw=true,azw3=true,txt=true,cbz=true,pdf=true}
    local function inspect(bin,id,now)
        if bin.epub then
            if not id:match("^item%-%d+$") or #id>30 then return end
        elseif #id~=16 or not id:match("^%x+$") then return end
        local dir=bin.base.."/"..id
        if not isdir(dir) then return end
        local meta=dir.."/"..bin.meta
        local p=read(meta,4096)
        if not p or not (p:match("^/mnt/us/book/") or p:match("^/mnt/us/documents/")) or
            p:find("/%.") or p:find("//",1,true) or p:find("[%c\\]") or p:lower():find("%.sdr/") then return end
        local ext=p:lower():match("%.([^/%.]+)$")
        if not formats[ext] or bin.epub and ext~="epub" then return end
        if not bin.epub and sync.book_id(p)~=id then return end
        if mode(dir.."/"..bin.book)~="file" then return end
        local mt,dt=attr(meta,"modification"),attr(dir,"modification")
        if not valid(mt) or not valid(dt) then return end
        -- Never consult the original book's age. A file from years ago can
        -- have been placed in the bin a moment ago. Allow two FAT clock ticks.
        local at=math.max(mt,dt)
        if at>now then return end
        return {bin=bin,id=id,at=at,dir=dir,path=p,expires=at+week+4}
    end
    local function purge(snapshot,now)
        local bin=snapshot.bin
        local r=inspect(bin,snapshot.id,now)
        if not r or r.at~=snapshot.at or r.path~=snapshot.path or r.expires>now then return false end
        local dir=r.dir
        local side=dir.."/"..bin.side
        local sideFiles={}
        -- Unknown objects or nested trees are left for the manual recycle bin.
        for n in fs.dir(dir) do
            if n~="." and n~=".." and n~=bin.book and n~=bin.meta and n~=bin.side then return false end
        end
        if mode(side) then
            if mode(side)~="directory" then return false end
            for n in fs.dir(side) do
                if n~="." and n~=".." then
                    if n:find("[/%c\\]") or mode(side.."/"..n)~="file" or #sideFiles>=64 then return false end
                    if not (n:match("^metadata%.%w+%.lua$") or n:match("^metadata%.%w+%.lua%.old$")
                        or n:match("^cover%.%w+$") or n=="custom_metadata.lua") then return false end
                    sideFiles[#sideFiles+1]=side.."/"..n
                end
            end
        end
        -- Active positions, notes, history, reading statistics and a replacement
        -- at the original path are outside this directory and are never targets.
        if not os.remove(dir.."/"..bin.book) then return false end
        for _,p in ipairs(sideFiles) do if not os.remove(p) then return false end end
        if mode(side) and not fs.rmdir(side) then return false end
        if not os.remove(dir.."/"..bin.meta) then return false end
        return fs.rmdir(dir) and true or false
    end
    local nextCheck,scheduled,queue,lastCheck=0,false,nil,0
    local function idle()
        return not device.screen_saver_mode and not controls.usb and not controls.endTransfer
            and not controls.transferBusy and not controls.reading and not controls.saveComic
            and UI:getTopmostVisibleWidget()==desk
    end
    local step
    local function schedule(delay)
        if not scheduled then scheduled=true;UI:scheduleIn(delay,step) end
    end
    local function run()
        local now=os.time()
        if not valid(now) or not idle() then return end
        if controls.syncBusy and controls:syncBusy() then
            nextCheck=0
            schedule(40);return
        end
        if not queue then
            lastCheck=now;nextCheck=now+3600
            rotate(now)
            if not C.trash or valid(C.lastRun) and C.lastRun>now then return end
            queue={};C.skipped=0;C.cleared=0
            for _,bin in ipairs(bins) do
                if isdir(bin.base) then
                    for id in fs.dir(bin.base) do
                        if id~="." and id~=".." then
                            local r=inspect(bin,id,now)
                            if not r then C.skipped=C.skipped+1
                            elseif r.expires<=now then queue[#queue+1]=r
                            else nextCheck=math.min(nextCheck,r.expires) end
                        end
                    end
                end
            end
        end
        if not C.trash then queue=nil;return end
        local r=table.remove(queue)
        if r then
            local ok,done=pcall(purge,r,now)
            if ok and done then C.cleared=C.cleared+1 else C.skipped=C.skipped+1 end
        end
        if #queue>0 then schedule(.45);return end
        queue=nil
        if C.cleared>0 or C.skipped>0 or now-C.lastRun>=86400 then
            C.lastRun=now;save()
            print("[care91] expired",C.cleared,"skipped",C.skipped)
        end
    end
    step=function()
        scheduled=false
        local ok=pcall(run)
        if not ok then queue=nil;nextCheck=os.time()+3600;print("[care91] maintenance skipped") end
    end
    function C:request()
        if not UI.scheduleIn or not UI.getTopmostVisibleWidget or scheduled then return end
        local now=os.time()
        if (queue or now>=nextCheck or now<lastCheck) and idle() then schedule(4) end
    end
    local lastIdle=0
    function C:idleLog()
        local t=os.time()
        if valid(t) and (t-lastIdle>=3600 or t<lastIdle) and not device.screen_saver_mode and not controls.usb and not controls.endTransfer then
            lastIdle=t
            pcall(rotate,t)
        end
    end
    function C:stop()
        if scheduled then UI:unschedule(step);scheduled=false end
        queue=nil;nextCheck=0
    end
    function C:toggle(which)
        if which~="logs" and which~="trash" then return false end
        local logs,trash=self.logs,self.trash
        if which=="logs" then logs=not logs else trash=not trash end
        if not regularOrNew(config) or not sync.atomic_write(config,(logs and "1" or "0").." "..(trash and "1" or "0").."\n") then return false end
        self.logs,self.trash=logs,trash
        self:stop()
        return true
    end
    function C:show()
        local BB=require("ffi/blitbuffer")
        local black,white,gray=BB.COLOR_BLACK,BB.COLOR_WHITE,BB.COLOR_GRAY
        local dialog=require("ui/widget/container/inputcontainer"):new{
            modal=true,dimen=require("ui/geometry"):new{x=56,y=368,w=1160,h=932}}
        local warning=""
        local function close() UI:close(dialog,"ui",dialog.dimen);return true end
        function dialog:paintTo(b)
            b:paintRoundedRect(63,375,1146,918,white,27)
            b:paintBorder(63,375,1146,918,3,black,27)
            text(b,"自动维护",636,463,26,780)
            text(b,"×",1110,463,28,110)
            local function row(y,title,sub,on)
                b:paintRect(122,y-98,1028,2,gray)
                text(b,title,460,y-23,21,710)
                text(b,sub,460,y+49,15,720)
                if on then b:paintRoundedRect(878,y-41,228,86,black,20)
                else b:paintBorder(878,y-41,228,86,2,black,20) end
                text(b,on and "已开启" or "已关闭",992,y,17,200,on and white or black)
            end
            row(636,"运行日志","每 7 天清空，超过 64 KiB 保留末尾约 32 KiB",C.logs)
            row(855,"回收站","满 7 天删除书及随书旁注，长按右侧开关",C.trash)
            b:paintRect(122,968,1028,2,gray)
            text(b,"保留阅读统计、进度、书签和独立摘录",636,1035,17,1040)
            local info=C.lastRun>0 and os.date("%m/%d %H:%M",C.lastRun).."  ·  清理 "..C.cleared.." 本  ·  跳过 "..C.skipped.." 项" or "下次回到书架时检查"
            text(b,warning~="" and warning or info,636,1118,16,1032)
            text(b,"完成",636,1222,21,620)
        end
        function dialog:onGesture(g)
            if not g or not g.pos then return true end
            local x,y=g.pos.x,g.pos.y
            if g.ges=="tap" and (x<63 or x>1209 or y<375 or y>1170 or (x>1000 and y<540)) then return close() end
            local which
            if x>=835 and x<=1150 then
                if y>=562 and y<718 and g.ges=="tap" then which="logs"
                elseif y>=774 and y<=940 then
                    if g.ges=="hold" then which="trash" elseif g.ges=="tap" then warning="请长按回收站开关";UI:setDirty(self,"ui",self.dimen) end
                end
            end
            if which then
                warning=C:toggle(which) and "设置已保存" or "未能保存，请检查存储"
                UI:setDirty(self,"ui",self.dimen)
            end
            return true
        end
        dialog.onBack=close
        UI:show(dialog,"ui",dialog.dimen)
    end
    return C
end
