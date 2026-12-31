return function(device,open,controls,root)
    local UI=require("ui/uimanager")
    local BB=require("ffi/blitbuffer")
    local Text=require("ui/widget/textwidget")
    local Font=require("ui/font")
    local json=require("dkjson")
    local W,H=1272,1696
    local white,black,gray=BB.COLOR_WHITE,BB.COLOR_BLACK,BB.COLOR_GRAY
    local desk=require("ui/widget/container/inputcontainer"):new{
        covers_fullscreen=true,dimen=require("ui/geometry"):new{x=0,y=0,w=W,h=H}}
    controls.stats=dofile(root.."/stats84.lua")(root)
    local dashboard,find,calendar
    local jackets=dofile(root.."/covers91.lua")()
    local catalog=dofile(root.."/catalog90.lua")
    local books,rows,cache={}, {}, {}
    local loaded,tab,page,folder,notice=false,1,1,"",""
    local phone,state,misses,qr,url
    local function text(b,t,x,y,size,max,color,align)
        local l=Text:new{text=t,face=Font:getFace("cfont",size),max_width=max or 1140,fgcolor=color or black}
        local d=l:getSize()
        local left=align=="left" and x or align=="right" and x-d.w or x-d.w/2
        l:paintTo(b,math.floor(left),math.floor(y-d.h/2))
        l:free()
    end
    local function pillBtn(b,x,y,w,h,str,size,active,dim)
        if active then
            b:paintRoundedRect(x,y,w,h,black,18)
        else
            b:paintBorder(x,y,w,h,2,dim and gray or black,18)
        end
        text(b,str,x+w/2,y+h/2,size or 17,w-18,active and white or dim and gray or black)
    end
    local function title(r) return r.Path:match("([^/]+)%.[^%.]+$") or "EPUB" end
    local function percent(r) return (r.Pct or -1)<0 and "未读" or r.Pct.."%" end
    local grid
    local function per() return grid.on and 6 or 9 end
    local function pages() return math.max(1,math.ceil(#rows/per())) end
    local care=dofile(root.."/maintenance91.lua")(root,dofile(root.."/sync41.lua"),UI,device,controls,desk,text)
    controls.care=care
    local files=dofile(root.."/files69.lua")(root,device,desk,controls,open,text)
    local download=dofile(root.."/download69.lua")(root,desk,text,files)
    local comic,mobiThumb=dofile(root.."/comic69.lua")(root,device,controls,desk,text)
    local docs="/mnt/us/documents"
    local manga=docs.."/漫画"
    -- Only persist validated paths, never a transient navigation state.
    local lfs=require("libs/libkoreader-lfs")
    local pref=root.."/library81.txt"
    local function libraryLocation(t,p)
        if t==3 then return "" end
        if type(p)~="string" or p:find("[%c\\]") or p:find("//",1,true) then return end
        local absolute
        if t==2 and (p:sub(1,5)=="book/" or p:sub(1,10)=="documents/") and p:sub(-1)=="/" then
            absolute="/mnt/us/"..p:sub(1,-2)
        elseif t==4 and (p==docs or p:sub(1,#docs+1)==docs.."/") then absolute=p
        else return end
        local path="/mnt/us"
        for seg in absolute:sub(9):gmatch("[^/]+") do
            if seg:match("^%.") or seg:lower():match("%.sdr$") or seg=="dictionaries" then return end
            path=path.."/"..seg
            if lfs.symlinkattributes(path,"mode")~="directory" then return end
        end
        if absolute==path then return p end
    end
    local function preferred()
        local f=io.open(pref,"r")
        if f then
            local t=tonumber(f:read("*l"));local p=f:read("*l");f:close()
            if libraryLocation(t,p) then return t,p end
        end
        return 2,"book/"
    end
    local startTab,startFolder=preferred()
    local function setStart()
        if not libraryLocation(tab,folder) then return end
        local f=io.open(pref..".tmp","w")
        if f then
            local written=f:write(tab,"\n",folder,"\n")
            if f:close() and written and os.rename(pref..".tmp",pref) then
                startTab,startFolder=tab,folder;notice="";UI:setDirty(desk,"ui");return
            end
        end
        notice="未能保存起始页";UI:setDirty(desk,"ui")
    end
    local function comics()
        if folder==download.inbox then return download:scan() end
        local lfs=require("libs/libkoreader-lfs")
        local out={}
        if folder=="" then folder=lfs.symlinkattributes(manga,"mode")=="directory" and manga or docs end
        local ok=pcall(function()
            for n in lfs.dir(folder) do
                if not n:match("^%.") and not n:find("[\r\n]") and n~="dictionaries" then
                    local path=folder.."/"..n
                    local ext=(n:match("%.([^.]+)$") or ""):lower()
                    local mode=lfs.symlinkattributes(path,"mode")
                    if mode=="directory" and ext~="sdr" then
                        out[#out+1]={dir=n,Path=path}
                    elseif mode=="file" and (ext=="mobi" or ext=="azw3" or ext=="azw" or ext=="pdf" or ext=="cbz" or ext=="epub") then
                        out[#out+1]={Path=path,format=ext:upper()}
                    end
                end
            end
        end)
        if not ok then notice="文件夹不可用" end
        catalog.sort(out)
        print("[comic] folder entries",#out)
        return out
    end
    function desk:openFile(path,kind)
        if kind=="EPUB" then
            local row={Path=path}
            for _,b in ipairs(books) do if b.Path==path then row=b;break end end
            UI:close(self);open(row);return
        end
        if kind=="MOBI" then
            notice="正在读取图片…";UI:setDirty(self,"ui");UI:forceRePaint()
            local ok,opened=pcall(comic,path)
            if ok and opened then notice="";return end
            notice="非图片卷或文件异常，未打开"
            print("[comic] rejected");UI:setDirty(self,"ui");return
        end
        if path:find("[\r\n]") then return end
        local f=io.open("/var/tmp/pw6lab-reader.lock/book","w")
        if f then f:write(path,"\n");f:close();UI:quit(42) end
    end
    local function rebuild()
        if tab==1 then
            rows=controls.stats:books(books);page=1
            dashboard:set(rows)
            return
        end
        if tab==2 and not libraryLocation(2,folder) then folder="book/" end
        if tab==4 and folder~="" and folder~=download.inbox and not libraryLocation(4,folder) then folder="" end
        if tab==4 then rows=comics();page=math.min(page,pages());return end
        rows={}
        local dirs,byname={},{}
        for _,r in ipairs(books) do
            if tab==3 and r.Incoming then rows[#rows+1]=r
            elseif tab==2 then
                local p=r.Path:sub(9)
                if p:sub(1,#folder)==folder then
                    local dir=p:sub(#folder+1):match("^([^/]+)/")
                    if not dir then rows[#rows+1]=r
                    else
                        if not byname[dir] then
                            local item={dir=dir,count=0,Cover=r.Cover}
                            byname[dir]=item; dirs[#dirs+1]=item
                        end
                        if not byname[dir].Cover then byname[dir].Cover=r.Cover end
                        byname[dir].count=byname[dir].count+1
                    end
                end
            end
        end
        if tab==2 then
            -- Also include real empty subdirectories so newly created folders appear immediately.
            local lfs=require("libs/libkoreader-lfs")
            local scanBase=folder=="" and "/mnt/us/book" or ("/mnt/us/"..folder:gsub("/$",""))
            if lfs.symlinkattributes(scanBase,"mode")=="directory" then
                pcall(function()
                    for n in lfs.dir(scanBase) do
                        local p=scanBase.."/"..n
                        if not n:match("^%.") and not n:find("[\r\n]") and not n:lower():match("%.sdr$")
                           and n~="dictionaries" and p~="/mnt/us/book/Downloads"
                           and lfs.symlinkattributes(p,"mode")=="directory" then
                            if not byname[n] then
                                local item={dir=n,count=0,Cover=nil}
                                byname[n]=item;dirs[#dirs+1]=item
                            end
                        end
                    end
                end)
            end
            catalog.sort(dirs)
            catalog.sort(rows)
            for _,r in ipairs(rows) do dirs[#dirs+1]=r end
            rows=dirs
        end
        page=math.min(page,pages())
    end
    function desk:load(raw)
        local ok,list=pcall(function()
            if not raw then
                local f=assert(io.popen("/bin/sh /mnt/us/KIOS/BookArt/run.sh shelf","r"))
                raw=f:read("*a"); f:close()
            end
            assert(raw:match("^%s*%["))
            local data=assert(json.decode(raw))
            for i,r in ipairs(data) do
                assert(type(r.Path)=="string" and not r.Path:find("[\r\n%z]") and not r.Path:find("/../",1,true))
                assert((r.Path:match("^/mnt/us/book/") or r.Path:match("^/mnt/us/documents/")) and r.Path:lower():match("%.epub$"))
                r.order=i
            end
            table.sort(data,function(a,b)
                local x,y=a.Rank or 0,b.Rank or 0
                if x==y then return a.order<b.order end
                return x>0 and (y==0 or x<y)
            end)
            return data
        end)
        if ok then
            books=list; loaded=true; notice=""
            jackets:set(books)
            if find then find:set(books) end
        else print("[desk] shelf",list); notice="读取失败，请刷新" end
        rebuild()
    end
    local home
    local usbShelfRaw
    local function applyPendingShelf()
        if not usbShelfRaw then return end
        local raw=usbShelfRaw;usbShelfRaw=nil
        clear();desk:load(raw)
    end
    function desk:returned(path,pct,warning)
        find=nil;calendar=nil
        home.active=true;home:reset();tab,page,folder=1,1,""
        if usbShelfRaw then
            local raw=usbShelfRaw;usbShelfRaw=nil
            clear();self:load(raw)
        elseif not loaded then self:load() end
        for i,r in ipairs(books) do
            if r.Path==path then
                r.Pct=pct;r.Rank=1
                table.remove(books,i); table.insert(books,1,r)
                break
            end
        end
        if tab==1 then page=1 end
        notice=warning or ""
        rebuild()
    end
    function desk:failed()
        if not loaded then self:load() end
        notice="无法打开此书"
    end
    function desk:comicReturned()
        calendar=nil
        applyPendingShelf()
        if home.active then rebuild() end
    end
    local function thumb(r,hero)
        local path=r.Cover or ""
        if not (path:match("^/mnt/us/KIOS/BookArt/%x+%.jpg$") or path:match("^/mnt/us/KIOS/BookArt/%x+%.png$")) then return end
        local key=(hero and "big" or "small")..path
        if cache[key]==nil then
            local ok,img=pcall(function()
                local render=require("ui/renderimage")
                local raw=assert(render:renderImageFile(path,false))
                local w,h=raw:getWidth(),raw:getHeight()
                local scale=hero and math.min(386/w,516/h) or math.min(234/w,312/h)
                return render:scaleBlitBuffer(raw,w*scale,h*scale)
            end)
            cache[key]=ok and img or false
        end
        return cache[key]
    end
    grid=dofile(root.."/library69.lua")(root,controls,text,title,percent,thumb,mobiThumb)
    dashboard=dofile(root.."/dashboard84.lua")(controls.stats,controls.notes,text,title,function(r,big)
        local key="slide"..(big and "big" or "small")..r.Path
        if r.format=="MOBI" then
            if cache[key]==nil then
                local ok,img=pcall(function()
                    local raw=mobiThumb(r.Path)
                    if not raw then return end
                    local w,h=raw:getWidth(),raw:getHeight()
                    local scale=big and math.min(386/w,516/h) or math.min(222/w,314/h)
                    return require("ui/renderimage"):scaleBlitBuffer(raw,w*scale,h*scale)
                end)
                cache[key]=ok and img or false
            end
            return cache[key]
        end
        return thumb(r,big)
    end)
    local function clear()
        jackets:clear()
        grid:reset()
        for _,v in pairs(cache) do if v then v:free() end end
        cache={}
    end
    controls.releaseShelf=clear
    -- MTK consumes the flag at the next refresh. Keep existing dirty rectangles.
    local function slide(left)
        if device.screen_saver_mode or controls.usb or controls.transferBusy or controls.endTransfer
            or (device.kiosMemory and device.kiosMemory.low) then return end
        local screen=device.screen
        if screen and screen.setSwipeDirection and screen.setSwipeAnimations
            and device.canDoSwipeAnimation and device:canDoSwipeAnimation() then
            screen:setSwipeDirection(left)
            screen:setSwipeAnimations(true)
        end
    end
    function desk:region(top,bottom)
        UI:setDirty(self,"ui",require("ui/geometry"):new{x=0,y=top,w=W,h=bottom-top})
    end
    local function redraw() UI:setDirty(desk,"ui") end
    local marker="/var/tmp/pw6lab-reader.lock/transfer"
    local base=marker
    local transferChanged=false
    local function service()
        if not phone then return end
        local key=state.Key
        local fast=false
        if key and not device.screen_saver_mode then
            local prefix=marker.."."..key
            local f=io.open(prefix..".req","rb")
            if f then
                local data=f:read(65537);f:close()
                local ok,r=pcall(json.decode,data or "")
                local claimed=os.rename(prefix..".req",prefix..".work")
                if claimed and ok and type(r)=="table" and r.Key==key and type(r.Request)=="string"
                    and #r.Request==16 and r.Request:match("^%x+$") and type(r.Cmd)=="table"
                    and lfs.symlinkattributes(marker,"mode")=="file" then
                    fast=true;controls.activity()
                    local done,success,message,items=pcall(files.remote,files,r.Cmd)
                    if not done then success=false;message="操作未完成，请刷新核对文件" end
                    if success and r.Cmd.Op~="bin" and r.Cmd.Op~="reserve" then transferChanged=true end
                    local reply={Request=r.Request,OK=success==true,Message=message or "",Items=items}
                    local sync=dofile(root.."/sync41.lua")
                    pcall(function()sync.atomic_write(prefix..".res",json.encode(reply)) end)
                end
                if claimed then os.remove(prefix..".work") end
            end
        end
        if phone then UI:scheduleIn(fast and .14 or .48,service) end
    end
    local function reloadTransfer()
        if transferChanged then
            clear();home:reset(true);desk:load();transferChanged=false
        end
    end
    local function poll(checkOnly)
        if not phone then return end
        local f=io.open(base..".json","r")
        local data=f and f:read("*a")
        if f then f:close() end
        local live=io.open(marker,"r")
        if live then live:close() end
        local s=data and live and json.decode(data)
        if type(s)=="table" and type(s.Key)=="string" and s.Key:match("^%x+$") and type(s.IP)=="string" and s.IP:match("^%d+%.%d+%.%d+%.%d+$") then
            os.execute("touch -c "..marker)
            if state.Busy or s.Busy or s.Seq~=state.Seq or (state.Count and s.Count~=state.Count) then controls.activity() end
            if (s.Count or 0)>0 or (s.Changes or 0)>0 then transferChanged=true end
            controls.transferBusy=s.Busy==true
            if data~=state.raw then
                local repaint=false
                for _,k in ipairs({"IP","Key","Busy","Action","Count","Last","Error","Percent","Changes"}) do
                    if state[k]~=s[k] then repaint=true;break end
                end
                s.raw=data;state=s
                if repaint then redraw() end
            end
            misses=0
        else
            misses=misses+1
            if misses>=6 then
                desk:stop();reloadTransfer(); notice="请检查热点连接"; redraw(); UI:show(require("ui/widget/infomessage"):new{text="传书未启动，请让 Kindle 连接手机热点或 Wi-Fi 后重试。"}); return
            end
        end
        if checkOnly~=true then UI:scheduleIn(2,poll) end
    end
    function desk:stop()
        care:stop()
        if controls.stopUSB then controls:stopUSB(true) end
        UI:unschedule(poll);UI:unschedule(service)
        if phone then
            os.remove(marker)
            if controls.runtime then controls.runtime:closed() end
            if state.Key then
                for _,suffix in ipairs({".req",".res",".work"}) do os.remove(marker.."."..state.Key..suffix) end
            end
            phone=false;controls.transferBusy=false;controls.endTransfer=nil
            if qr then qr=nil end
            url=nil
        end
    end
    local receivingComic=false
    local transferSince
    local receiver="/mnt/us/KIOS/phone/receive"
    local function start(forComic)
        if controls.syncBusy and controls:syncBusy() then notice="同步中，请稍后开启传书";redraw();return end
        if controls.stopUSB then controls:stopUSB(true) end
        if lfs.attributes(receiver,"mode")~="file" then
            UI:show(require("ui/widget/infomessage"):new{text="传书组件缺失，请完整复制 KIOS 文件夹。"})
            return
        end
        receivingComic=forComic==true
        transferSince=os.time()
        if controls.runtime then
            controls.runtime.audit()
            if controls.runtime.workers.phone then notice="传书服务正在退出，请稍后重试";redraw();return end
        end
        local live=io.open(marker,"r")
        if live then live:close();notice="传书已在运行";redraw();return end
        os.remove(base..".json")
        local f=io.open(marker,"w")
        if not f then notice="无法启动传书";redraw();return end
        f:close()
        phone,state,misses=true,{},0;transferChanged=false
        controls.endTransfer=function()
            poll(true)
            if not phone or controls.transferBusy then return end
            desk:stop();reloadTransfer();notice="闲置已结束传书";redraw()
        end
        os.execute("chmod +x "..receiver.." 2>/dev/null")
        local arg=receivingComic and " comic" or " book"
        if controls.runtime then
            if not controls.runtime:launch("phone",receiver,arg) then
                desk:stop();notice="传书服务正在退出，请稍后重试";redraw();return
            end
        else os.execute(receiver..arg.." </dev/null >/dev/null 2>&1 &") end
        controls.activity()
        UI:scheduleIn(1,poll);UI:scheduleIn(1.1,service)
        redraw()
    end
    local function finish()
        poll(true)
        if not phone or controls.transferBusy then return end
        desk:stop()
        if receivingComic then tab,page,folder=4,1,download.inbox
        elseif (state.Count or 0)>0 then tab,page,folder=3,1,"" end
        if not receivingComic and state.Count and state.Count>0 then
            if state.SavedTo=="documents" or type(state.SavedTo)=="string" and state.SavedTo:match("^documents/") then
                local loc="/mnt/us/"..state.SavedTo
                if libraryLocation(4,loc) then tab,folder=4,loc end
            elseif state.Dir~="Downloads" and type(state.Dir)=="string" and not state.Dir:find("..",1,true) then
                tab,folder=2,"book/"..(state.Dir~="" and state.Dir.."/" or "")
            elseif state.Media then
                tab,folder=4,download.inbox
            end
        end
        local summary=receivingComic and download:organize(transferSince)
        clear();home:reset(true);desk:load();transferChanged=false;notice=summary or ((state.Changes or 0)>0 and "书库已更新" or "");redraw()
    end
    home=dofile(root.."/home68.lua")(desk,controls,open,text,title,root,jackets)
    local function navigate(active)
        local changed=home.active~=active
        find=nil;calendar=nil
        home.active=active;home:reset();clear()
        if not active then startTab,startFolder=preferred() end
        tab,page,folder,notice=active and 1 or startTab,1,active and "" or startFolder,""
        rebuild()
        if changed then desk:region(72,H) else redraw() end
    end
    local function inbox(arrange)
        local already=(tab==4 and folder==download.inbox)
        home.active=false;tab,page,folder,notice=4,1,download.inbox,""
        clear()
        if arrange then
            local summary=download:organize(type(arrange)=="number" and arrange or nil)
            desk:load();notice=summary
        else
            rebuild()
            if already then notice="已刷新 · 共 "..#rows.." 项" end
        end
        redraw()
    end
    function desk:afterBrowser()
        os.remove(root.."/browser-return70")
        local since=download:consume()
        if since then inbox(since) end
    end
    -- Smartphone-like automatic silent USB MTP daemon:
    -- Connects automatically on cable plug-in (without taking over the screen or
    -- requiring manual controls), ignores wall chargers silently after timeout,
    -- flushes & refreshes the bookshelf on unplug, and tears down cleanly on sleep/exit.
    local job
    local util=require("ffi/util")
    local ffi=require("ffi")
    local C=ffi.C
    local clock=require("ui/time")
    local function usbNow() return clock.to_number(clock.monotonic()) end
    local mtpCore="/mnt/us/koreader/plugins/kindlemtp.koplugin/kindlemtp_core.lua"
    local hasMtp=lfs.attributes(mtpCore,"mode")=="file"
    local chargerTimeout=false
    local function refreshBar()
        if not device.screen_saver_mode and UI.setDirty then
            UI:setDirty("all","ui",require("ui/geometry"):new{x=0,y=0,w=W,h=70})
        end
    end
    local function setUsbConnected(on)
        local was=controls.usb==true
        controls.usb=on==true
        if was~=controls.usb then refreshBar() end
    end
    local function hint(text)
        controls.usbHint=text
        if controls.refreshUSB then controls.refreshUSB() end
    end
    local function sysLine(path)
        local f=io.open(path,"r")
        if not f then return "" end
        local line=f:read("*l");f:close()
        return line or ""
    end
    local function supplyOnline()
        local online=false
        pcall(function()
            for n in lfs.dir("/sys/class/power_supply") do
                if n:sub(1,1)~="." then
                    local dir="/sys/class/power_supply/"..n.."/"
                    local kind=sysLine(dir.."type")
                    if (kind=="Mains" or (kind:match("^USB") and kind~="USB_WET"))
                        and sysLine(dir.."online")=="1" then online=true;break end
                end
            end
        end)
        return online
    end
    local function cableAttached()
        if supplyOnline() then return true end
        local okc,c=pcall(function() return device.powerd and device.powerd:isCharging() end)
        if okc and c==true then return true end
        local found=false
        pcall(function()
            for name in lfs.dir("/sys/class/udc") do
                if name:sub(1,1)~="." then
                    local f=io.open("/sys/class/udc/"..name.."/state","r")
                    if f then
                        local st=f:read("*l") or ""
                        f:close()
                        if st~="" and not st:match("^not attached") then found=true;break end
                    end
                end
            end
        end)
        return found
    end
    local function usbWorker(pid,outfd,infd,manual)
        local core
        local function send(s) assert(util.writeToFD(outfd,s)) end
        local stop=ffi.new("struct pollfd[1]")
        stop[0].fd=infd;stop[0].events=C.POLLIN
        local function cancelled(ms)
            return C.poll(stop,1,ms)>0
        end
        local function run()
            local dir="/mnt/us/koreader/plugins/kindlemtp.koplugin/"
            local M=dofile(dir.."kindlemtp_core.lua")
            local ipc=dir.."bin/kindlemtp-ipcf"
            os.execute("chmod +x "..ipc.." 2>/dev/null")
            local env=M.posix_env{ipcf=ipc,liblipc=false,now=usbNow}
            local shell=env.sh
            env.sh=function(cmd)
                -- A disconnected controller already has an empty binding.
                -- Avoid invoking the reset script on a non-existent device.
                if M.MTP_SH and M.GADGET and cmd==M.MTP_SH.." udc disable" and core and core.mode=="ipcf" then
                    local binding=env.read(M.GADGET.."/UDC")
                    if binding and binding:match("^%s*$") then return "",true end
                end
                local startTime=usbNow()
                local result,ok=shell(cmd)
                local ms=math.floor((usbNow()-startTime)*1000)
                if ms>=300 then
                    local what=cmd:find("lipc%-") and "power" or cmd:find("ipcf",1,true) and "ipcf"
                        or cmd:find("dbus",1,true) and "dbus" or cmd:find("udc",1,true) and "udc" or "other"
                    print("[usb914] slow",what,ms)
                end
                return result,ok
            end
            core=M.new(env,{pid=pid})
            if cancelled(0) then return "D" end
            if core.cable_in and not core:cable_in() then
                if not manual then print("[usb934] worker no cable");return "D" end
                -- Explicit user request: allow one bounded host detection window,
                -- still subject to the original marker, probe and MTP timeout.
                env.charging=function() return true end
            end
            local t=usbNow()
            -- On recent Kindles the IPCF responder may still be waking.
            -- Retry an inconclusive ping once before the slower LIPC fallback.
            if core.control and env.ipcf and core:control()=="lipc" and not core.mode then
                if cancelled(180) then return "D" end
            end
            local probe=core:probe(true)
            print("[usb914] probe_ms",math.floor((usbNow()-t)*1000))
            if not probe.ok then return "E"..tostring(probe.reason) end
            if cancelled(0) then return "D" end
            t=usbNow()
            local ok,why=core:start()
            if manual then env.charging=function() return false end end
            print("[usb914] start_ms",math.floor((usbNow()-t)*1000))
            if not ok then return "E"..tostring(why) end
            send("W")
            local connected,unplugged,hostStopped=false,0,false
            local waitingAt=usbNow()
            local udc
            -- Read the controller directly during a stable session instead of
            -- forking a shell every poll. Fall back to the plugin on ambiguity.
            pcall(function()
                local fs=require("libs/libkoreader-lfs")
                for name in fs.dir("/sys/class/udc") do
                    if name:sub(1,1)~="." then
                        if udc then udc=nil;break end
                        udc="/sys/class/udc/"..name.."/state"
                    end
                end
            end)
            local function cable()
                if udc and env.read then
                    local st=env.read(udc)
                    if st and st:match("^configured") then return true end
                    if st and st:match("^not attached") then return supplyOnline() end
                end
                return core:udc_configured() or core:cable_in()
            end
            while true do
                if cancelled(connected and 800 or 250) then hostStopped=true;break end
                local event,reason=core:poll()
                if not core:active() then
                    if event=="timeout" then return "T" end
                    if event=="failed" then return "E"..tostring(reason) end
                    if event=="released" then return "D" end
                    break
                end
                if event=="connected" then
                    connected=true;send("C")
                    print("[usb914] host_ms",math.floor((usbNow()-waitingAt)*1000))
                end
                if connected and usbNow()-core.connected_at>3 then
                    -- A full battery may produce NotCharging without a disconnect.
                    if cable() then unplugged=0
                    else unplugged=unplugged+1 end
                    if unplugged>=2 then break end
                end
            end
            if core:active() then core:stop() end
            if not connected or hostStopped then return "D" end
            -- MTP uses base-us. Allow fsp to invalidate its directory entries.
            util.usleep(1000000)
            local f=io.open("/mnt/us/KIOS/BookArt/run.sh","r")
            if f then
                f:close()
                local p=io.popen("/bin/sh /mnt/us/KIOS/BookArt/run.sh shelf","r")
                local raw=p and p:read("*a")
                if p then p:close() end
                if raw and raw:match("^%s*%[") then return "B"..raw end
            end
            return "D"
        end
        local ok,result=pcall(run)
        if not ok then
            if core and (core:active() or core.state=="starting" or core.state=="stopping") then pcall(core.stop,core) end
            result="Ebackend"
        end
        send(result)
    end
    local pollUSB,tryAutoUSB
    pollUSB=function()
        local j=job
        if not j then return end
        local done=util.isSubProcessDone(j.pid)
        local n=util.getNonBlockingReadSize(j.fd) or 0
        if n>0 then
            local buf=ffi.new("char[?]",n)
            local count=C.read(j.fd,buf,n)
            if count>0 then
                local chunk=ffi.string(buf,count)
                while not j.result and #chunk>0 do
                    local code=chunk:sub(1,1);chunk=chunk:sub(2)
                    if code=="W" or code=="C" then
                        print("[usb-auto]",code,math.floor((usbNow()-j.start)*1000))
                        if code=="C" then j.connected=true;controls.usbPending=false;setUsbConnected(true);hint(nil) end
                    else j.result=code end
                end
                if #chunk>0 then j.parts[#j.parts+1]=chunk end
            end
        end
        if not done then UI:scheduleIn(j.result and .02 or j.connected and .6 or .2,pollUSB);return end
        C.close(j.fd)
        if j.request then C.close(j.request) end
        job=nil
        local data=table.concat(j.parts)
        print("[usb-auto]",j.result or "done",math.floor((usbNow()-j.start)*1000))
        controls.usbPending=false
        setUsbConnected(false)
        hint(j.manual and not j.connected and (j.result=="E" and "USB 服务不可用" or "未检测到电脑，请重试") or nil)
        if j.result=="T" then
            -- Wall charger (no computer): stay quiet until cable is unplugged.
            chargerTimeout=true
        elseif j.result=="B" then
            chargerTimeout=false
            if not controls.reading and not controls.saveComic and not phone and not find and not calendar and UI:getTopmostVisibleWidget()==desk then
                clear();home:reset(true);desk:load(data);redraw()
            else
                usbShelfRaw=data
            end
        end
    end
    local watchCable,wasOnline
    local function stopUSB(waitDone)
        if waitDone and UI.unschedule then UI:unschedule(watchCable) end
        controls.usbPending=false;controls.usbHint=nil
        if UI.unschedule then UI:unschedule(tryAutoUSB) end
        local j=job
        if not j then setUsbConnected(false);return end
        if j.request then C.close(j.request);j.request=nil end
        setUsbConnected(false)
        if waitDone then
            if UI.unschedule then UI:unschedule(pollUSB) end
            for _=1,80 do
                if util.isSubProcessDone(j.pid) then break end
                if util.usleep then util.usleep(50000) end
            end
            if j.fd then C.close(j.fd);j.fd=nil end
            job=nil
        end
    end
    local function connect(manual)
        if not hasMtp then hint("缺少 USB 组件");return end
        if job or device.screen_saver_mode then return end
        if phone or controls.transferBusy or controls.endTransfer then
            if manual then hint("请先关闭手机传书") end
            return
        end
        if not manual and chargerTimeout then return end
        if controls.syncBusy and controls:syncBusy() then
            if manual then hint("同步中，请稍后重试")
            elseif UI.scheduleIn then UI:scheduleIn(4,tryAutoUSB) end
            return
        end
        if not manual and not cableAttached() then print("[usb934] no cable");return end
        print("[usb934] start",manual and "manual" or "auto")
        local ok,pid,fd,request=pcall(util.runInSubProcess,function(a,b,c) usbWorker(a,b,c,manual) end,"bidi")
        if not ok or not pid then hint("USB 启动失败");return end
        job={pid=pid,fd=fd,request=request,parts={},start=usbNow(),connected=false,manual=manual}
        controls.usbPending=true
        hint(manual and "请保持插线，等待电脑" or nil)
        if UI.scheduleIn then UI:scheduleIn(.2,pollUSB) end
    end
    tryAutoUSB=function() connect(false) end
    controls.manualUSB=function()
        if job then return end
        chargerTimeout=false
        UI:unschedule(tryAutoUSB)
        connect(true)
    end
    watchCable=function()
        if device.screen_saver_mode then return end
        if not job and not phone and UI:getTopmostVisibleWidget()==desk then
            local online=supplyOnline()
            if wasOnline~=online then
                if online then
                    print("[usb934] supply online")
                    chargerTimeout=false;tryAutoUSB()
                elseif wasOnline then chargerTimeout=false end
                wasOnline=online
            end
        end
        UI:scheduleIn(4.25,watchCable)
    end
    controls.desk=desk
    controls.checkUSB=function(_,delay)
        if not hasMtp or not UI.scheduleIn then return end
        UI:unschedule(tryAutoUSB)
        UI:scheduleIn(delay or 1.5,tryAutoUSB)
        UI:unschedule(watchCable);UI:scheduleIn(4.25,watchCable)
    end
    controls.usbCharging=function()
        chargerTimeout=false
        controls:checkUSB(1.5)
    end
    controls.usbNotCharging=function()
        if not cableAttached() then
            chargerTimeout=false
            if job and not job.manual and not job.connected and usbNow()-job.start>15 then stopUSB(false) end
        end
    end
    controls.stopUSB=function(_,waitDone) stopUSB(waitDone) end
    function desk:paintTo(b)
        if controls.wakePainted then controls.wakePainted() end
        b:fill(white)
        if phone then
            text(b,receivingComic and "传入漫画与整理文件" or "手机传书与文件管理",636,162,34)
            b:paintRoundedRect(268,260,736,716,white,28)
            b:paintBorder(268,260,736,716,3,black,28)
            if state.IP then
                local link="http://"..state.IP..":8088/"..state.Key
                if url~=link then
                    url=link
                    local ok,valid,grid=pcall(function() return require("ffi/qrencode").qrcode(link) end)
                    qr=ok and valid and grid or nil
                    if not qr then print("[desk] qr",valid,grid) end
                end
                if qr then
                    local step=math.floor(620/#qr)
                    local half=math.floor(step*#qr/2)
                    for x,column in ipairs(qr) do
                        for y,val in ipairs(column) do
                            if val>0 then b:paintRect(636-half+(x-1)*step,618-half+(y-1)*step,step,step,black) end
                        end
                    end
                end
                b:paintBorder(152,1004,968,72,2,gray,18)
                text(b,link,636,1040,20,920)
                local progress="已接收 "..(state.Count or 0).." 本  ·  已整理 "..(state.Changes or 0).." 项"
                if state.Busy then progress=state.Action=="上传" and ("正在接收  "..(state.Percent or 0).."%") or (state.Action or "处理中").."…" end
                text(b,progress,636,1158,22)
                text(b,state.Error~="" and state.Error or state.Last or "",636,1238,18,1080,state.Error~="" and black or gray)
            else text(b,"正在获取传书地址…",636,618,24) end
            text(b,"扫码可管理书库，请仅在可信热点使用",636,1360,18,1080,gray)
            b:paintRoundedRect(350,1460,572,124,black,22)
            text(b,controls.transferBusy and "处理中…" or "结束传书",636,1522,24,530,white)
            return
        end
        care:request()
        controls:bar(b,false)
        if find then find:paint(b);home:nav(b);return end
        if calendar then calendar:paint(b);home:nav(b);return end
        if home.active then
            if home:detailOpen() then home:paint(b);home:nav(b);return end
            home:tabs(b)
        else
            pillBtn(b,52,82,180,62,"搜索",17,true)
            pillBtn(b,258,82,156,62,grid.on and "列表" or "封面",17)
            pillBtn(b,436,82,160,62,"刷新",17)
            pillBtn(b,662,82,272,62,"文件管理",18)
            pillBtn(b,958,82,262,62,"手机传书",18)
            b:paintBorder(52,172,1168,94,3,black,22)
            local segW=380
            local activeSeg=tab-2
            if activeSeg>=0 and activeSeg<=2 then
                b:paintRoundedRect(62+activeSeg*384,182,segW,74,black,16)
            end
            for i,t in ipairs({"文件夹","手机收书","漫画"}) do
                local x=62+(i-1)*384+segW/2
                local on=(tab==i+1)
                text(b,t,x,219,21,340,on and white or black)
            end
        end
        if home.active then
            if home.notes then home:paint(b) else dashboard:paint(b,notice) end
            home:nav(b);return
        end
        local chosen=tab==startTab and folder==startFolder
        local pin=chosen and "已是起始页" or "设为起始页"
        if tab==2 then
            local top=folder=="book/" or folder=="documents/"
            local dest=folder=="book/" and "切到文档" or "切到书库"
            pillBtn(b,52,302,232,72,top and dest or "‹  上一级",17)
            b:paintBorder(304,302,600,72,2,gray,18)
            text(b,notice~="" and notice or ("/"..folder:gsub("/$","")),604,338,17,564)
            pillBtn(b,924,302,296,72,pin,17,chosen)
        elseif tab==3 then
            b:paintBorder(52,302,852,72,2,gray,18)
            text(b,notice~="" and notice or ("手机收书  ·  "..#rows.." 本"),478,338,18,808)
            pillBtn(b,924,302,296,72,pin,17,chosen)
        elseif tab==4 then
            local caption=folder==download.inbox and "‹  下载与传入" or folder==docs and "文档" or "‹  "..folder:match("([^/]+)$")
            pillBtn(b,52,304,226,70,caption,16)
            pillBtn(b,288,304,248,70,folder==download.inbox and "整理下载" or pin,16,chosen)
            pillBtn(b,546,304,292,70,folder==download.inbox and "刷新列表" or "查看下载",17)
            pillBtn(b,862,304,358,70,"KoXmoe  ›",18,true)
            if notice~="" then text(b,notice,636,390,14,1100) end
        else
            b:paintBorder(52,298,1168,72,2,gray,18)
            text(b,notice~="" and notice or ("共 "..#rows.." 项  ·  长按书籍可管理"),636,334,17,1100)
        end
        if not grid.on and not (tab==4 and notice~="") then
            b:paintRoundedRect(52,384,1168,1040,white,24)
            b:paintBorder(52,384,1168,1040,2,black,24)
        end
        if #rows==0 then
            if tab==4 and folder==download.inbox then
                text(b,"尚未找到下载的漫画",636,767,24)
                text(b,"传入 MOBI / EPUB 后点「刷新列表」，或到文件管理查看其他目录",636,876,17,1140,gray)
            else text(b,"暂无书籍",636,802,25) end
        end
        for i=0,per()-1 do
            local r=rows[(page-1)*per()+i+1]
            if not r then break end
            if grid.on then grid:paint(b,r,i)
            else
                local y=438+i*116
                if i>0 then b:paintRect(76,y-58,1120,1,gray) end
                if r.dir then
                    b:paintRoundedRect(74,y-24,30,13,black,5)
                    b:paintRoundedRect(74,y-16,60,38,black,8)
                    b:paintRect(82,y-10,44,2,white)
                else
                    b:paintBorder(82,y-27,42,54,3,black,8)
                    b:paintRect(91,y-25,2,50,gray)
                end
                text(b,r.dir or title(r),162,y,21,848,black,"left")
                b:paintBorder(1038,y-24,156,48,2,gray,14)
                text(b,r.dir and (r.count and r.count.." 本  ›" or "文件夹  ›") or r.format or percent(r),1116,y,16,144)
            end
        end
        local totalPages=pages()
        pillBtn(b,52,1440,256,76,"‹  上一页",18,false,page<=1)
        b:paintBorder(546,1446,180,64,2,gray,18)
        text(b,page.." / "..totalPages,636,1478,18,164)
        pillBtn(b,964,1440,256,76,"下一页  ›",18,false,page>=totalPages)
        home:nav(b)
    end
    local function switch(n)
        if n<1 or n>pages() or n==page then return end
        local forward=n>page
        page=n; clear(); slide(forward); desk:region(376,1536)
    end
    local function openEntry(r)
        if not r then return end
        if r.dir then folder=tab==4 and r.Path or folder..r.dir.."/";notice="";page=1;clear();rebuild();desk:region(290,1544)
        elseif r.format then desk:openFile(r.Path,r.format)
        else
            notice=""
            UI:close(desk)
            open(r)
        end
    end
    local function itemAt(x,y)
        local col=math.min(3,1+math.floor(x/424))
        if y<380 or y>=1425 then return nil end
        local index=grid.on and (col+3*math.floor((y-380)/523)) or (1+math.floor((y-380)/116))
        return rows[(page-1)*per()+index]
    end
    local function currentDir()
        if tab==2 then
            return folder=="" and "/mnt/us/book" or ("/mnt/us/"..folder:gsub("/$",""))
        elseif tab==3 then
            local lfs=require("libs/libkoreader-lfs")
            if lfs.symlinkattributes("/mnt/us/book/Downloads","mode")=="directory" then return "/mnt/us/book/Downloads" end
            return "/mnt/us/book"
        elseif tab==4 then
            return (folder=="" or folder==download.inbox) and docs or folder
        end
        return "/mnt/us/book"
    end
    function desk:onBack()
        if phone then finish()
        elseif find or calendar then find=nil;calendar=nil;redraw()
        elseif home.active then home:back()
        elseif tab==4 and folder==download.inbox then folder="";notice="";page=1;clear();rebuild();desk:region(290,1544)
        elseif tab==4 and folder~=docs then
            folder=folder:match("(.+)/") or docs;notice="";page=1;clear();rebuild();desk:region(290,1544)
        elseif tab==2 and folder~="" then
            if folder=="book/" or folder=="documents/" then return true end
            folder=folder:gsub("[^/]+/$","");notice="";page=1;clear();rebuild();desk:region(290,1544)
        else controls:show() end
        return true
    end
    local deskPan={}
    local function normSwipe(g)
        if controls.swipe then return controls:swipe(g,deskPan) end
        if g.ges=="pan" then
            if not deskPan.s then deskPan.s=g.start_pos or g.pos end
            deskPan.e=g.pos
            return nil
        end
        local s,e
        if g.ges=="pan_release" then
            if not deskPan.s then return nil end
            s,e=deskPan.s,g.pos or deskPan.e
            deskPan.s,deskPan.e=nil,nil
        elseif g.ges=="swipe" or g.ges=="multiswipe" then
            deskPan.s,deskPan.e=nil,nil
            s,e=g.pos,g.end_pos
        else
            deskPan.s,deskPan.e=nil,nil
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
    function desk:onGesture(g)
        if not g or not g.pos then return false end
        local sdir,sp,ep=normSwipe(g)
        if g.ges=="pan" then return true end
        if sdir then
            g={ges="swipe",pos=sp or g.pos,end_pos=ep or g.end_pos,direction=sdir}
        elseif g.ges=="pan_release" or g.ges=="multiswipe" then
            return true
        end
        local x,y=g.pos.x,g.pos.y
        local col=math.min(3,1+math.floor(x/424))
        if phone then
            if g.ges=="tap" and y>=1440 and x>=320 and x<=952 then finish() end
        elseif controls:powerGesture(g) then return true
        elseif g.ges=="swipe" and y<126 and g.direction=="south" then controls:show()
        elseif g.ges=="tap" and y>=1545 then navigate(x<636)
        elseif (find or calendar) and g.ges=="tap" and y<74 then controls:show()
        elseif find then
            local action,r=find:gesture(g)
            if action=="close" then find=nil;desk:region(72,1544)
            elseif action=="open" then openEntry(r)
            elseif action=="manage" then
                files:quickActions(r,function(changed,summary)
                    if changed then clear();self:load() end
                    if summary and summary~="" then notice=summary end
                    redraw()
                end,function() openEntry(r) end)
            end
        elseif calendar then
            local action,r=calendar:gesture(g)
            if action=="close" then calendar=nil;desk:region(72,1544)
            elseif action=="open" then openEntry(r) end
        elseif home.active and home:detailOpen() then home:gesture(g,books)
        elseif home.active and g.ges=="tap" and y<260 then
            if y<74 then controls:show()
            else
                local changed=(x>=636)~=(home.notes==true)
                if x<636 or home.notes then home:reset() end
                home.notes=x>=636
                if changed then desk:region(80,1544) else redraw() end
            end
        elseif home.active and home.notes then home:gesture(g,books)
        elseif home.active then
            local previous=dashboard.index
            local action,r=dashboard:gesture(g)
            if action=="library" then navigate(false)
            elseif action=="calendar" then
                calendar=dofile(root.."/calendar90.lua")(controls.stats,books,text,title,redraw,r)
                desk:region(72,1544)
            elseif action=="switch" then
                if g.ges=="swipe" then slide(g.direction=="west")
                else slide(dashboard.index>previous) end
                notice=""
                UI:setDirty(desk,"ui",require("ui/geometry"):new{x=0,y=260,w=1272,h=770})
            elseif action=="book" then
                if g.ges=="hold" then
                    files:quickActions(r,function(changed,summary)
                        if changed then clear();self:load() end
                        notice=summary or "";redraw()
                    end,function() openEntry(r) end)
                else openEntry(r) end
            end
        elseif g.ges=="hold" then
            local r=itemAt(x,y)
            if r and not r.dir and r.Path then
                files:quickActions(r,function(changed,summary)
                    if changed then clear();self:load() end
                    if summary and summary~="" then notice=summary end
                    redraw()
                end,function() openEntry(r) end)
            elseif r and r.dir and not home.active then
                local dirFull=tab==4 and r.Path or ("/mnt/us/"..folder..r.dir)
                files:folderMenu(dirFull,function(changed,summary)
                    if changed then clear();self:load() end
                    if summary and summary~="" then notice=summary end
                    redraw()
                end)
            elseif not r and not home.active and y>=380 and y<1425 and (tab==2 or (tab==4 and folder~=download.inbox)) then
                files:blankMenu(currentDir(),function(changed,summary)
                    if changed then clear();self:load() end
                    if summary and summary~="" then notice=summary end
                    redraw()
                end,function() clear();self:load();redraw() end)
            end
        elseif g.ges=="swipe" then
            if g.direction=="west" then switch(page+1) elseif g.direction=="east" then switch(page-1) end
        elseif g.ges=="tap" then
            if not home.active and y<160 then
                if y<74 then controls:show()
                elseif x>=950 then start()
                elseif x>=650 then files:show(currentDir())
                elseif x>=425 then clear();self:load();redraw()
                elseif x>=246 then
                    local first=(page-1)*per()
                    grid:toggle();page=1+math.floor(first/per());clear();redraw()
                elseif x>=34 then
                    find=catalog.new(text,title,redraw,function(options)
                        local ime=package.loaded["pw6/ime72"] or dofile(root.."/ime72.lua")
                        ime.show(options)
                    end)
                    find:set(books);desk:region(72,1544)
                end
            elseif not home.active and y<290 then
                local previous=tab
                tab,page,folder,notice=math.min(4,math.floor(x/424)+2),1,"",""
                if tab==2 then folder=startTab==2 and libraryLocation(2,startFolder) or "book/" end
                clear();rebuild()
                if previous~=tab then desk:region(160,1544) else redraw() end
            elseif not home.active and y<380 then
                if (tab==2 or tab==3) and x>=914 then setStart()
                elseif tab==2 and x<=290 then
                    if folder=="book/" or folder=="documents/" then
                        folder=folder=="book/" and "documents/" or "book/";page=1;notice="";clear();rebuild();redraw()
                    else self:onBack() end
                elseif tab==4 and x<284 and folder~=docs then self:onBack()
                elseif tab==4 and x>=284 and x<540 then
                    if folder==download.inbox then inbox(true) else setStart() end
                elseif tab==4 and x>=850 then download:show(function() start(true) end,inbox)
                elseif tab==4 and x>=530 then inbox() end
            elseif y>=1425 then
                if col~=2 then switch(page+col-2) end
            else
                openEntry(itemAt(x,y))
            end
        end
        return true
    end
    function desk:onNetworkConnected() controls:onNetworkConnected() end
    function desk:onNetworkDisconnected() controls:onNetworkDisconnected() end
    function desk:onCharging() controls:onCharging() end
    function desk:onNotCharging() controls:onNotCharging() end
    function desk:onSuspend() care:stop();controls:onSuspend();if phone then transferChanged=true;self:stop();notice="已暂停传书" end end
    function desk:onResume() controls:onResume();reloadTransfer();applyPendingShelf();if not controls.resumePaint then UI:setDirty(self,"full") end end
    if hasMtp then controls:checkUSB(1.5) end
    return desk
end
