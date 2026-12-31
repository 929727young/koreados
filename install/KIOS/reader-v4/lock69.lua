-- Local to this reader's Lua process. Powerd still owns suspend, resume and passcodes.
return function(root,device,controls)
    local UI=require("ui/uimanager")
    local BB=require("ffi/blitbuffer")
    local Font=require("ui/font")
    local Text=require("ui/widget/textwidget")
    local W,H=1272,1696
    local function text(b,str,y,n)
        local t=Text:new{text=str,face=Font:getFace("cfont",n),max_width=1090}
        local size=t:getSize()
        t:paintTo(b,math.floor((W-size.w)/2),math.floor(y-size.h/2));t:free()
    end
    local path=root.."/lock64.mode"
    local f=io.open(path,"r")
    controls.lockMode=f and f:read("*l") or "stamp"
    if f then f:close() end
    function controls:nextLock()
        self.lockMode=self.lockMode=="cover" and "stamp" or self.lockMode=="stamp" and "title" or "cover"
        local out=io.open(path,"w")
        if out then out:write(self.lockMode);out:close() end
    end
    local layer=require("ui/widget/container/inputcontainer"):new{
        modal=true,covers_fullscreen=true,dimen=require("ui/geometry"):new{x=0,y=0,w=W,h=H}}
    function layer:onGesture() return true end
    function layer:onBack() return true end
    function layer:paintTo(b)
        b:fill(BB.COLOR_WHITE)
        if not controls.book and not controls.reading and not controls.saveComic then
            local ok,logo=pcall(function()
                return require("ui/renderimage"):renderImageFile(root.."/chatgpt69.png",false,420,420)
            end)
            if ok and logo then
                b:alphablitFrom(logo,426,444,0,0,420,420);logo:free()
            else text(b,"ChatGPT",660,40) end
            text(b,"AI has changed my life.",952,29)
            text(b,"Thank you, ChatGPT.",1050,21)
            b:invertRect(0,0,W,H)
            return
        end
        local cover=controls.cover
        if not cover and controls.comicCover and controls.lockMode~="title" then
            local ok,img=pcall(controls.comicCover)
            if ok then cover=img end
        end
        local function excerpt()
            local s=controls.book
            local q=s and s.quote and s:quote()
            if q and controls.lockMode=="stamp" then
                for i,t in ipairs(controls.notes:wrap(q,24,3)) do text(b,t,1318+i*68,19) end
            end
        end
        if cover and controls.lockMode=="cover" then b:blitFrom(cover,0,0,0,0,W,H);return end
        if cover and controls.lockMode=="stamp" then
            local img=require("ui/renderimage"):scaleBlitBuffer(cover,510,680,false)
            if img then
                b:paintRect(336,371,600,770,BB.COLOR_BLACK)
                for x=336,936,30 do
                    b:paintCircle(x,371,9,BB.COLOR_WHITE);b:paintCircle(x,1140,9,BB.COLOR_WHITE)
                end
                for y=371,1140,30 do
                    b:paintCircle(336,y,9,BB.COLOR_WHITE);b:paintCircle(935,y,9,BB.COLOR_WHITE)
                end
                b:paintRect(358,393,556,726,BB.COLOR_WHITE)
                b:blitFrom(img,381,416,0,0,510,680);img:free()
                text(b,controls.title or "阅读",1264,26)
                excerpt()
                return
            end
        end
        text(b,controls.title or "我的书架",800,32)
        b:paintRect(555,908,162,4,BB.COLOR_BLACK)
        text(b,"休眠中",996,18)
        excerpt()
    end
    -- Kindle's native callbacks call these methods. Stock KOReader's
    -- screensaver requires ReaderUI, which this standalone app doesn't load.
    local saver={}
    local clock=require("ui/time")
    local since,started,cycle
    local function mono()
        return clock.to_number(clock.monotonic())
    end
    local function repaintBanner()
        if device.screen_saver_mode then return end
        UI:setDirty("all","ui",require("ui/geometry"):new{x=0,y=1488,w=1272,h=208})
    end
    function saver:setup() end
    function saver:show()
        if device.screen_saver_mode then return end
        UI:unschedule(repaintBanner)
        since=os.time();cycle=nil;controls.resumePaint=nil;controls.wakePainted=nil
        device.screen_saver_mode=true
        if device:canDoSwipeAnimation() then device.screen:setSwipeAnimations(false) end
        UI:show(layer,"full");UI:forceRePaint()
    end
    function saver:close()
        if not device.screen_saver_mode then return false end
        started=mono()
        local now=os.time()
        local elapsed=since and math.max(0,now-since) or 0
        local delay=tonumber(device.hibernationDelay) or 3600
        local deep=elapsed>=delay
        device.screen_saver_mode=false
        controls.resumePaint=deep and "full" or "partial"
        local token={}
        cycle=token
        local paintMs
        controls.wakePainted=function()
            paintMs=math.floor(1000*(mono()-started)+.5)
            controls.wakePainted=nil
        end
        UI:close(layer,controls.resumePaint)
        UI:tickAfterNext(function()
            if cycle~=token or device.screen_saver_mode then return end
            controls.lastWakeMs=math.floor(1000*(mono()-started)+.5)
            print("[wake90] lock_s",elapsed,"paint",controls.resumePaint,"paint_start_ms",paintMs or -1,"ui_ticks_ms",controls.lastWakeMs)
            controls.resumePaint=nil;controls.wakePainted=nil
        end)
        if deep then
            -- Kindle's banner can be drawn *after* our first frame. The
            -- engine already schedules a late cleanup for tracked hibernation.
            local ok,stock=pcall(function()
                if not device.canDeepSleep or device.last_suspend_time<=clock.s(delay) then return false end
                local t=require("libs/libkoreader-lfs").attributes("/var/local/system/powerd/hibernate_session_tracker","modification")
                return t and math.abs(now-t)<=60
            end)
            if not (ok and stock) then UI:scheduleIn(1.65,repaintBanner) end
        end
        -- UI:close has already dirtied the uncovered widgets. Suppress
        -- the additional next-tick full refresh requested for stock savers.
        return false
    end
    package.loaded["ui/screensaver"]=saver
end
