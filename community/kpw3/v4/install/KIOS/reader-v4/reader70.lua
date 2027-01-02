local root, book = assert(arg[1]), assert(arg[2])
io.stdout:setvbuf("line")
os.setlocale("C", "numeric")
local function now()
    local f = assert(io.open("/proc/uptime"))
    local n = f:read("*n")
    f:close()
    return n
end
local start = now()
local function mark(tag)
    print(("[lab] %s %d ms"):format(tag, math.floor((now() - start) * 1000 + .5)))
end

local device, session, handoff, leaving, port
local function stamp(tag)
    if leaving then print(("[exit] %s %d ms"):format(tag,math.floor((now()-leaving)*1000+.5))) end
end
local function run()
    require("setupkoenv")
    G_defaults = require("luadefaults"):open()
    local settings = require("luasettings")
    -- In-memory settings optimized for PW6 e-ink Chinese Pinyin + English input.
    G_reader_settings = settings:wrap{
        language = "zh_CN",
        keyboard_layout = "zh_CN",
        keyboard_layout_default = "zh_CN",
        keyboard_layouts = { "zh_CN", "en" },
        keyboard_chinese_pinyin_settings = { show_candi = true },
        keyboard_key_font_size = 25,
        keyboard_key_bold = true,
        keyboard_key_border = true,
        keyboard_key_compact = false,
        keyboard_swipes_enabled = true,
        flash_keyboard = false,
        screensaver_type = "disable",
        closed_rotation_mode = 0,
        night_mode = false,
    }
    require("gettext").changeLang("zh_CN")
    local BB = require("ffi/blitbuffer")
    BB:setUseCBB(true)
    BB:enableCBB(true)
    device = require("device")
    -- Tune PW6 300ppi GestureDetector for crisp one-handed thumb swipes:
    -- 38px pan threshold prevents short flicks from misfiring as taps,
    -- disabling multiswipe stops curved thumb arcs from being dropped,
    -- and 1500ms swipe window lets unhurried drags emit swipe directly.
    pcall(function()
        local gd = device.input and device.input.gesture_detector
        if gd then
            gd.PAN_THRESHOLD = math.floor(38*device.screen:getWidth()/1272+.5)
            gd.MULTISWIPE_THRESHOLD = 99999
            local tm = require("ui/time")
            if tm and tm.ms then gd.ges_swipe_interval = tm.ms(1500) end
        end
    end)
    require("document/canvascontext"):init(device)
    require("ui/bidi").setup("zh_CN")
    local UI = require("ui/uimanager")
    local Input = require("ui/widget/container/inputcontainer")
    local Geom = require("ui/geometry")
    local Font = require("ui/font")
    -- Process-local UI faces. CREngine keeps its separate book selection.
    local uiFace="noto/NotoSansCJKsc-Regular.otf"
    local probe=io.open("./fonts/"..uiFace,"rb")
    if probe then
        probe:close()
        local ok,face=pcall(Font.getFace,Font,uiFace,18)
        if not ok or not face then uiFace="LXGWWenKai-Regular.ttf" end
    else uiFace="LXGWWenKai-Regular.ttf" end
    Font.fallbacks={uiFace,"nerdfonts/symbols.ttf"}
    if uiFace~="LXGWWenKai-Regular.ttf" then table.insert(Font.fallbacks,"LXGWWenKai-Regular.ttf") end
    Font.use_bold_font_for_bold=false
    Font.bold_font_variant[uiFace]=nil
    for key,name in pairs(Font.fontmap) do
        if not name:find("Mono",1,true) and not name:find("symbols",1,true) then
            Font.fontmap[key]=uiFace
        else
            local file=io.open("./fonts/"..name,"rb")
            if file then file:close() else Font.fontmap[key]=uiFace end
        end
    end
    Font.fontmap.cfont=uiFace
    print("[ui921]",uiFace)
    local Text = require("ui/widget/textwidget")
    assert(device.model=="KindlePaperWhite3","KPW3 community v4 only")
    port=dofile(root.."/viewport.lua").open(device,UI,BB,Geom)
    dofile(root.."/compat.lua").init(device)
    UI=port.ui
    package.loaded["kios/test-ui"]=UI
    package.loaded["kios/test-label"]=port.label
    local W,H=1272,1696
    mark("display")
    local create=dofile(root.."/session65.lua")
    package.loaded["pw6/ime72"]=dofile(root.."/ime72.lua")
    local desk
    local controls=dofile(root.."/controls66.lua")(device,root)
    local shot=dofile(root.."/shot65.lua")
    local bookmarks=dofile(root.."/bookmarks65.lua")
    local sync=dofile(root.."/sync41.lua")
    local function utf8cut(s,maxbytes)
        if #s<=maxbytes then return s end
        local i=1
        while i<=#s do
            local b=s:byte(i)
            local len=b<0x80 and 1 or b<0xE0 and 2 or b<0xF0 and 3 or 4
            if i+len-1>maxbytes then break end
            i=i+len
        end
        return s:sub(1,i-1).."…"
    end
    controls.notes=dofile(root.."/notes65.lua")(root)
    dofile(root.."/lock69.lua")(root,device,controls)
    dofile(root.."/idle64.lua")(root,device,controls,UI)
    controls:begin()
    local function readBook(book,art,jump,target)
        local bid=sync.book_id(book)
        local leave
        start=now()
        -- Keep one grayscale frame. No EPUB, file IO or decoding on exit.
        local cover
        local function showCover()
            if device:canDoSwipeAnimation() then device.screen:setSwipeAnimations(false) end
            port:present(cover,device.screen.bb)
            device.screen:refreshUI(0,0,port.w,port.h)
        end
        local ok,err=pcall(function()
            local frame=BB.new(W,H,BB.TYPE_BB8)
            frame:fill(BB.COLOR_WHITE)
            local path=art or ""
            local img
            if path:match("^/mnt/us/KIOS/BookArt/%x+%.png$") or path:match("^/mnt/us/KIOS/BookArt/%x+%.jpg$") then
                local loaded,result=pcall(function()
                    local render=require("ui/renderimage")
                    local raw=assert(render:renderImageFile(path,false))
                    local w,h=raw:getWidth(),raw:getHeight()
                    local scale=math.min(W/w,H/h)
                    return assert(render:scaleBlitBuffer(raw,math.max(1,w*scale),math.max(1,h*scale)))
                end)
                if loaded then img=result else print("[lab] cover unavailable",result) end
            end
            if img then
                local w,h=img:getWidth(),img:getHeight()
                frame:blitFrom(img,math.floor((W-w)/2),math.floor((H-h)/2),0,0,w,h)
                img:free()
            else
                local title=book:match("([^/]+)%.[^%.]+$") or "EPUB"
                local label=Text:new{text=title,face=Font:getFace("cfont",34),max_width=W-220}
                local size=label:getSize()
                frame:paintBorder(60,60,W-120,H-120,3,BB.COLOR_BLACK)
                label:paintTo(frame,math.floor((W-size.w)/2),math.floor((H-size.h)/2))
                label:free()
            end
            cover=frame
            showCover()
            mark(img and "cover" or "title_cover")
        end)
        if not ok then print("[lab] cover error",err) end

        controls.cover=cover
        controls.title=book:match("([^/]+)%.[^%.]+$") or "EPUB"
        controls:apply()
        controls.reading=true
        session = create(root, book, mark, {excerpt=jump,target=target})
        local s = session
        controls.book=s
        controls:sync("open")
        controls.notes:bind(book,s,jump)
        controls.bmTitle=utf8cut((book:match("([^/\\]+)$") or "EPUB"):gsub("%.[Ee][Pp][Uu][Bb]$",""),64)
        controls.bmList=function()
            local recs=bookmarks.list(root,{kind="epub",bid=bid})
            local live={}
            for _,t in ipairs(s.marked or {}) do
                live[t.xp]={page=t.page,title=t.title or s:chapter_title(t.page)}
            end
            for _,r in ipairs(recs) do
                if r.kind=="epub" and r.bid==bid then
                    local lv=live[r.key]
                    if lv then r.page=lv.page;r.label=lv.title end
                end
            end
            return bookmarks.format(recs,34)
        end
        controls.bmGo=function(item)
            if not item then return end
            if item.kind=="epub" and item.bid==bid then
                local page=item.page
                for _,t in ipairs(s.marked or {}) do
                    if t.xp==item.key then page=t.page;break end
                end
                if page and s.goPage then s:goPage(page) end
                return
            end
            if not item.path then return end
            local kind=item.kind=="comic" and "MOBI" or "EPUB"
            local target
            if item.kind=="comic" then
                target={page=tonumber(item.key) or item.page}
            else
                target={kind="epub",xp=item.key,page=item.page}
            end
            if leave then leave("bookmark") end
            if desk then desk:openFile(item.path,kind,target) end
        end
        controls.bmDelete=function(item)
            if not item then return false end
            if item.kind=="epub" and item.bid==bid then
                local page=item.page
                for _,t in ipairs(s.marked or {}) do
                    if t.xp==item.key then page=t.page;break end
                end
                if page then return s:removeMark(item.key) end
                return false
            end
            return bookmarks.removeStore(root,item)
        end

        local function apply_night(on)
            pcall(function()
                if device.screen and device.screen.night_mode ~= on then
                    if UI.ToggleNightMode then
                        UI:ToggleNightMode(on)
                    elseif device.screen.toggleNightMode then
                        device.screen:toggleNightMode()
                    end
                end
            end)
        end
        if s.night then apply_night(true) end

        local view = Input:new{ dimen = Geom:new{ x = 0, y = 0, w = W, h = H }, covers_fullscreen = true }
        local toast,toastFn
        local function notify(msg)
            toast=msg
            if toastFn then UI:unschedule(toastFn) end
            toastFn=function()
                toast=nil;toastFn=nil
                if not leaving and session==s then UI:setDirty(view,"ui",Geom:new{x=160,y=84,w=952,h=112}) end
            end
            UI:scheduleIn(1.6,toastFn)
            UI:setDirty(view,"ui",Geom:new{x=160,y=84,w=952,h=112})
        end
        controls.notify=notify
        local function label(bb, str, x, y, size, align, max)
            local text = Text:new{ text = str, face = Font:getFace("cfont", size), max_width = max or W - 128 }
            local dim = text:getSize()
            local dx = align == "right" and dim.w or align == "center" and math.floor(dim.w / 2) or 0
            text:paintTo(bb, x - dx, math.floor(y - dim.h / 2))
            text:free()
        end
        -- No timer or wakeup. Refresh on the next paint after a minute.
        local capacity,isCharging,checked=nil,false,0
        local function battery(b)
            local stamp=os.time()
            if stamp<checked or stamp-checked>=60 or checked==0 then
                local ok,n=pcall(function() return tonumber(device.powerd:getCapacity()) end)
                if ok and n and n>=0 and n<=100 then capacity=math.floor(n) end
                local okc,c=pcall(function() return device.powerd:isCharging() end)
                isCharging=okc and c==true
                checked=stamp
            end
            if capacity then
                local y=H-34
                label(b,capacity.."%",1144,y,14,"right",112)
                if controls.battery then
                    controls:battery(b,1156,y-12,54,24,capacity,isCharging)
                else
                    b:paintBorder(1156,y-12,54,24,2,BB.COLOR_BLACK,5)
                    b:paintRect(1211,y-5,4,10,BB.COLOR_BLACK)
                    if capacity>0 then b:paintRect(1161,y-7,math.max(1,math.floor(capacity*.44)),14,BB.COLOR_BLACK) end
                end
            end
        end
        local first = true
        local function rule(bb, x, y, w)
            bb:paintRect(x, math.floor(y), w, 2, BB.COLOR_GRAY)
        end
        local function middle(bb, str, x, y, size, max)
            label(bb, str, math.floor(x), math.floor(y), size, "center", max)
        end
        local black, white, gray = BB.COLOR_BLACK, BB.COLOR_WHITE, BB.COLOR_GRAY
        local function rect(b, x, y, w, h, c)
            if w > 0 and h > 0 then b:paintRect(math.floor(x), math.floor(y), math.floor(w), math.floor(h), c or black) end
        end
        local function line(b, x, y, u, v, t)
            local n = math.max(math.abs(x - u), math.abs(y - v))
            for j = 0, n do rect(b, x + (u - x) * j / n - t / 2, y + (v - y) * j / n - t / 2, t, t) end
        end
        local function cross(b, x, y)
            line(b, x - 17, y - 17, x + 17, y + 17, 5)
            line(b, x + 17, y - 17, x - 17, y + 17, 5)
        end
        local function arrow(b, x, y, sign)
            line(b, x - 10 * sign, y - 19, x + 9 * sign, y, 5)
            line(b, x + 9 * sign, y, x - 10 * sign, y + 19, 5)
        end
        local function flag(b, x, y, fill)
            if fill then
                rect(b, x - 20, y - 26, 40, 42)
                for i = 0, 19 do
                    rect(b, x - 20 + i, y + 16, 1, 20 - i)
                    rect(b, x + 19 - i, y + 16, 1, 20 - i)
                end
            else
                rect(b, x - 20, y - 26, 40, 4)
                for _, k in ipairs{-1, 1} do
                    rect(b, x + k * 18 - 2, y - 26, 4, 57)
                    line(b, x + k * 18, y + 29, x, y + 15, 4)
                end
            end
        end
        local function bar(b, l, r, y, f)
            local x = math.floor(l + f * (r - l))
            rect(b, l, y - 3, r - l, 6, gray)
            rect(b, l, y - 4, x - l, 8)
            b:paintCircle(x, y, 19, black)
        end
        local function panel(b, x, y, w, h)
            rect(b, x, y, w, h, white)
            b:paintBorder(x, y, w, h, 2, black, 0)
        end
        local function pill(b, x, y, w, h, str, active)
            rect(b, x, y, w, h, white)
            b:paintBorder(x, y, w, h, active and 5 or 2, active and black or gray, 10)
            middle(b, str, x + w / 2, y + h / 2, 18, w - 16)
        end

        local function tools(b)
            rect(b, 0, 0, W, 208, white)
            rule(b, 0, 206, W)
            controls:bar(b,false)
            arrow(b, 74, 141, -1)
            label(b,"首页",120,141,19)
            -- One segmented toolbar, with the same boundaries as the touch targets.
            b:paintBorder(400,89,854,102,2,black,12)
            for _,edge in ipairs{598,765,938,1114} do rect(b,edge,90,2,100,gray) end
            middle(b,"排版",498,141,19)
            middle(b,"目录",681,141,19)
            middle(b,"书签管理",852,141,19)
            middle(b,"搜索",1026,141,19)
            middle(b,"更多",1184,141,19)

            local n=s.peek or s.page
            local ch=s:chapter_for(n)
            local name=(s.book:match("([^/\\]+)$") or s.book):gsub("%.[Ee][Pp][Uu][Bb]$","")
            rect(b,0,1358,W,H-1358,white)
            rect(b,0,1358,W,3)
            label(b,name,62,1407,16,nil,799)
            label(b,("目录  %d / %d"):format(ch,#s.toc),1210,1407,16,"right",335)
            label(b,s.warning or s:chapter_title(n),62,1473,23,nil,808)
            label(b,s:remaining(n),1210,1473,16,"right",329)
            arrow(b,83,1543,-1)
            arrow(b,1189,1543,1)
            bar(b,177,1095,1543,(n-1)/math.max(1,s.count-1))
            label(b,("第 %d 页，共 %d 页"):format(n,s.count),62,1630,16,nil,410)
            local days=controls.stats:week()
            local today=days[7]
            middle(b,("今日 %d 分钟  ·  翻页 %d 次"):format(math.floor(today.seconds/60),today.turns),711,1630,16,520)
            label(b,("%.1f%%"):format(n*100/s.count),1210,1630,20,"right",180)

            if s.mode == "more" then
                panel(b, 580, 207, 664, 409)
                label(b, "翻页动画", 632, 277, 21)
                label(b, s.anim and "开" or "关", 1190, 277, 19, "right")
                rule(b, 612, 344, 598)
                label(b, "夜间模式", 632, 412, 21)
                label(b, s.night and "开" or "关", 1190, 412, 19, "right")
                rule(b, 612, 480, 598)
                label(b, "阅读进度", 632, 548, 21)
                label(b, ({ "页码", "章节", "隐藏", "剩余页数" })[s.footer], 1190, 548, 19, "right")
            end
        end

        local function list(b)
            -- The list owns the entire frame. Do not composite the book underneath.
            b:fill(white)
            controls:bar(b,false)
            local name=(s.book:match("([^/\\]+)$") or s.book):gsub("%.[Ee][Pp][Uu][Bb]$","")
            label(b,name,80,119,18,nil,855)
            label(b,("第 %d / %d 页"):format(s.page,s.count),1192,119,15,"right",295)
            rect(b,60,160,1152,2)
            rule(b,60,1508,1152)
            if s.mode=="toc" then
                middle(b,"上下滑动浏览目录   ·   拖动右侧快速定位   ·   点章节跳转",636,1588,15,1150)
            elseif s.mode=="marks" then
                middle(b,s.warning or (s.pendingMark and "再点同一条确认删除，点其他位置取消" or "轻点书签跳转 · 长按书签可删除"),636,1588,15,1150)
            end
            if s.mode == "matches" then
                label(b, "搜索结果   " .. (s.query or ""), 120, 235, 21, nil, 880)
            else
                middle(b, "目录", 308, 235, 22)
                middle(b, "书签", 745, 235, 22)
                label(b,tostring(#s.marked),827,235,16,nil,92)
                rect(b, s.mode == "toc" and 106 or 578, 301, 404, 8)
            end
            cross(b, 1125, 235)
            if s.mode=="toc" then
                if not s.visibleToc then s:openToc() end
                local total,current=#s.visibleToc,s.visibleChapter
                local tree=s.tocTree
                local focus=s.focus or current
                for slot=1,11 do
                    local idx=s.offset+slot
                    local source=s.visibleToc[idx]
                    local entry=s.toc[source]
                    if entry then
                        local y=368+(slot-1)*92
                        local chosen=idx==focus
                        local gap=math.abs(idx-focus)
                        if chosen then
                            rect(b,101,y-46,994,2)
                            rect(b,101,y+44,994,2)
                        end
                        if idx==current then rect(b,100,y-22,7,44) end
                        local left=235+math.min(3,tree.level[source])*32
                        local branch=tree.last[source]>source
                        if branch then
                            rect(b,155,y-2,30,4)
                            if not tree.open[source] then rect(b,168,y-15,4,30) end
                        else
                            label(b,("%02d"):format(source),204,y,14,"right",88)
                        end
                        local name=tostring(entry.title or ""):gsub("%s+"," ")
                        label(b,name:match("%S") and name or "未命名章节",left,y,chosen and 21 or (gap<3 and 18 or 16),nil,957-left)
                        local info=branch and ((tree.last[source]-source).." 项") or tostring(entry.page or "—")
                        label(b,info,1088,y,chosen and 18 or 15,"right",124)
                    end
                end
                if total>1 then
                    rect(b,1151,322,3,1012,gray)
                    local h=math.min(152,math.max(44,math.floor(1012/total)))
                    rect(b,1145,322+math.floor((1012-h)*(focus-1)/(total-1)),15,h)
                end
                rule(b,106,1350,1060)
                if focus>1 then middle(b,"‹  上一组",245,1426,17) end
                middle(b,("%d / %d  ·  回到当前章"):format(focus,total),636,1426,16,440)
                if focus<total then middle(b,"下一组  ›",1027,1426,17) end
                return
            end
            local items = s:items()
            if #items == 0 then
                middle(b, s.mode == "marks" and "还没有书签" or "未找到匹配内容", 636, 790, 21)
            end
            for i = 1, 8 do
                local y = 310 + 130 * (i - 1)
                local t = items[s.offset + i]
                if t then
                    rule(b, 106, y, 1060)
                    local current = (s.mode == "toc" and s.offset + i == s:chapter())
                        or (s.mode ~= "toc" and t.page == s.page)
                    if current then rect(b, 100, y + 36, 10, 58) end
                    local left = 140 + math.min(2, math.max(0, (t.depth or 1) - 1)) * 38
                    label(b, (s.pendingMark and t.xp==s.pendingMark) and "确认删除这条书签？" or t.title or "书签", left, y + 65, 20, nil, 955 - left)
                    label(b, tostring(t.page), 1136, y + 65, 17, "right")
                end
            end
            rule(b, 106, 1350, 1060)
            if s.offset > 0 then arrow(b, 185, 1426, -1) end
            if s.offset + 8 < #items then arrow(b, 1087, 1426, 1) end
            middle(b, ("%d / %d"):format(1 + s.offset / 8, math.max(1, math.ceil(#items / 8))), 636, 1426, 17)
        end

        local function font_sheet(b)
            rect(b, 0, 880, W, 816, white)
            rule(b, 0, 880, W)
            label(b, "字体与版式", 70, 944, 24)
            local fonts = s:fonts()
            local pages = math.max(1, math.ceil(#fonts / 6))
            local pg = math.min(pages, math.max(1, s.fontPage or 1))
            s.fontPage = pg
            label(b, ("字体 %d / %d"):format(pg, pages), 990, 944, 16, "right", 200)
            cross(b, 1170, 944)
            rule(b, 64, 992, 1144)

            if #fonts == 0 then
                middle(b, "未在 koreader/fonts 找到可用字体", 636, 1090, 18, 1000)
            else
                if pages > 1 then
                    if pg > 1 then arrow(b, 78, 1087, -1) end
                    if pg < pages then arrow(b, 1200, 1087, 1) end
                end
                for idx = 1, 6 do
                    local f = fonts[(pg - 1) * 6 + idx]
                    if f then
                        local col = (idx - 1) % 3
                        local row = math.floor((idx - 1) / 3)
                        local px = 110 + col * 364
                        local py = 1000 + row * 94
                        pill(b, px, py, 348, 80, utf8cut(f.label or f.face, 42), s.font == f.face)
                    end
                end
            end

            for k,r in ipairs(s:sliders()) do
                local y=1215+(k-1)*70
                local v=s[r.key]
                local active=math.floor((v-r.min)/r.step+.5)
                label(b,r.label.."  "..tostring(v)..(r.key=="spacing" and "%" or ""),68,y,16,nil,168)
                middle(b,"−",260,y,22)
                middle(b,"+",1150,y,22)
                rule(b,315,y,755)
                for j=0,r.count do
                    local width=j==active and 24 or 8
                    rect(b,315+math.floor(j*755/r.count)-width/2,y-width/2,width,width)
                end
            end
            rule(b,64,1530,1144)
            middle(b, "完成", 636, 1576, 21)
        end

        -- UI deadlines do not arm the Kindle RTC. Only refresh the clock area.
        local suspended=false
        local links
        s.ahead=dofile(root.."/ahead83.lua").epub(s,BB,UI,device,view,function()
            return not suspended and not leaving and session==s and not (links and links:active())
        end)
        local clockArea=Geom:new{x=548,y=H-56,w=176,h=46}
        local function minuteTick()
            if suspended or leaving or session~=s or device.screen_saver_mode then return end
            if s.mode=="read" and UI:getTopmostVisibleWidget()==view then
                if device:canDoSwipeAnimation() then device.screen:setSwipeAnimations(false) end
                UI:setDirty(view,"ui",clockArea)
            end
            UI:scheduleIn(60.1-os.time()%60,minuteTick)
        end
        local function startClock()
            UI:unschedule(minuteTick)
            UI:scheduleIn(60.1-os.time()%60,minuteTick)
        end
        function view:paintTo(b)
            if controls.wakePainted then controls.wakePainted() end
            controls.stats:block("menu",s.mode~="read")
            if s.mode=="toc" or s.mode=="marks" or s.mode=="matches" then
                list(b)
                return
            end
            if s.mode == "peek" then
                b:fill(BB.COLOR_GRAY)
                local small = s:preview()
                b:blitFrom(small, 261, 275, 0, 0, 750, 1000)
                small:free()
                middle(b, "点按预览页跳转", 636, 1330, 17)
                tools(b)
                return
            end
            b:blitFrom(s:draw(), 0, 0, 0, 0, W, H)
            if s.mode == "read" then
                if links and links:hasBack() then
                    -- The navigation chip occupies the left footer until dismissed.
                elseif s.footer == 4 then
                    label(b,s:remaining(),56,H-34,14,nil,475)
                elseif s.footer == 1 then
                    label(b, "第 " .. s.page .. " 页", 56, H - 34, 14)
                elseif s.footer == 2 then
                    label(b, s:chapter_title(), 56, H - 34, 14, nil, 475)
                end
                if s.footer ~= 3 then
                    label(b, math.floor(s.page * 100 / s.count) .. "%", W - 265, H - 34, 14, "right")
                end
                middle(b,os.date("%H:%M"),W/2,H-34,14,166)
                battery(b)
                if s:bookmark() then flag(b, 1198, 30, true) end
                if links then links:paint(b,label,middle,white,black,gray) end
                s:paintNotes(b,middle,links and links:hasBack(),links and links:active())
                if toast then
                    rect(b,180,96,912,92,white)
                    b:paintBorder(180,96,912,92,3,black,18)
                    middle(b,toast,636,142,19,860)
                end
                if not suspended and not leaving and not (links and links:active()) then
                    s.ahead:plan(s.page<s.count and s.page+1 or nil,s:renderKey())
                end
                if first then mark("first_blit"); first = false end
            elseif s.mode == "font" then
                font_sheet(b)
            elseif s.mode == "menu" or s.mode == "more" then
                tools(b)
            else
                list(b)
            end
        end

        local function search()
            local ime = dofile(root .. "/ime72.lua")
            ime.show({
                title = "搜索本书",
                input = s.query or "",
                ok_text = "搜索",
                on_confirm = function(query)
                    if query and query:match("%S") then
                        local ok_s = pcall(s.search, s, query)
                        if not ok_s then s.mode = "menu"; s.warning = "搜索失败" end
                        UI:setDirty(view, s.mode=="matches" and "full" or "ui")
                    end
                end,
            })
        end

        leave=function(reason,systemCode)
            if leaving then return end
            UI:unschedule(minuteTick)
            if links then links:release() end
            leaving=now()
            stamp(reason or "home")
            if s.night then apply_night(false) end
            if cover and not handoff and not device.screen_saver_mode and reason~="bookmark" then
                local shown,why=pcall(showCover)
                if not shown then print("[exit] cover error",why) end
            end
            stamp("feedback")
            controls.stats:finish(s:progressPct())
            if handoff then
                local f=assert(io.open("/var/tmp/pw6lab-reader.lock/book","w"))
                assert(f:write(book,"\n")); assert(f:close())
                UI:quit(42)
                return
            end
            UI:close(view)
            s:checkpoint()
            stamp("checkpoint")
            controls.leaveReader=nil
            controls.bmList=nil;controls.bmGo=nil;controls.bmDelete=nil;controls.bmTitle=nil
            controls.notify=nil
            if systemCode~=nil then
                s:close()
                session=nil
                controls.reading=false;controls.cover=nil;controls.title=nil;controls.book=nil
                if systemCode~=46 then controls:sync("close") end
                UI:quit(systemCode)
                return
            end
            desk:returned(book,s:progressPct(),s.warning)
            UI:show(desk,"full")
            UI:forceRePaint()
            stamp("desk_painted")
            s:close()
            session=nil
            controls.reading=false;controls.cover=nil;controls.title=nil;controls.book=nil
            controls:sync("close")
            stamp("engine_closed")
            leaving=nil
            collectgarbage("step",512)
        end
        controls.leaveReader=function(code) leave("system",code) end
        local function linkRefresh(y,h)
            if device:canDoSwipeAnimation() then device.screen:setSwipeAnimations(false) end
            if y then UI:setDirty(view,"ui",Geom:new{x=0,y=y,w=W,h=h})
            else UI:setDirty(view,"partial") end
        end
        local function linkImage(data)
            local render=require("ui/renderimage")
            local img=render:renderImageData(data,#data,false)
            if not img then return end
            local w,h=img:getWidth(),img:getHeight()
            local factor=math.min(W/w,H/h)
            local ok,res=pcall(render.scaleBlitBuffer,render,img,math.max(1,math.floor(w*factor)),math.max(1,math.floor(h*factor)),false)
            if not ok or res~=img then img:free() end
            if ok then return res end
        end
        local function browse(url)
            local out=io.open("/var/tmp/pw6lab-reader.lock/url","w")
            if not out then return false end
            local wrote=out:write(url,"\n")
            if not out:close() or not wrote then return false end
            leave("browser",44)
            return true
        end
        local function ensureLinks()
            if not links then
                links=dofile(root.."/links82.lua")(s,{
                    refresh=linkRefresh,image=linkImage,browser=browse,
                    em=Font:getFace("cfont",22).size,
                    plain=function(html) return require("util").htmlToPlainText(html) end,
                })
            end
            return links
        end
        s.remember=function(xp) ensureLinks():remember(xp) end
        local function linkGesture(g)
            if not links and g.ges~="tap" then return false end
            return ensureLinks():gesture(g)
        end
        local panState={}
        local wheelDrag
        local function dragWheel(pos)
            local drag=wheelDrag
            local distance=drag.y-pos.y
            if not drag.started and (math.abs(distance)<36 or math.abs(distance)<math.abs(drag.x-pos.x)) then return end
            drag.started=true
            local old=s.focus
            if drag.x>=1104 then s:wheelAt(pos.y)
            else
                local delta=math.floor(math.abs(distance)/92+.5)
                s:wheelTo(drag.focus+(distance<0 and -delta or delta))
            end
            if s.focus~=old then UI:setDirty(view,"ui",Geom:new{x=90,y=315,w=1090,h=1180}) end
        end
        function view:onGesture(g)
            if leaving then return true end
            if not g or not g.pos then return false end
            if g.ges=="pan" then
                if not panState.s then panState.s=g.start_pos or g.pos end
                panState.e=g.pos
                if s.mode=="toc" and panState.s.y>=322 and panState.s.y<1334 then
                    wheelDrag=wheelDrag or {x=panState.s.x,y=panState.s.y,focus=s.focus or s:chapter()}
                    dragWheel(g.pos)
                end
                return true
            end
            if wheelDrag then
                if wheelDrag.started and s.mode=="toc" and (g.ges=="pan_release" or g.ges=="swipe" or g.ges=="multiswipe") then
                    dragWheel(g.end_pos or (g.ges=="pan_release" and g.pos) or panState.e)
                    wheelDrag=nil;panState={};return true
                end
                wheelDrag=nil
            end
            controls.stats:touch(false,s:progressPct())
            local sdir,sp,ep
            if controls.swipe then
                sdir,sp,ep=controls:swipe(g,panState)
            elseif g.ges=="swipe" or g.ges=="multiswipe" then
                local d=g.direction or ""
                sdir=d:find("west",1,true) and "west" or d:find("east",1,true) and "east" or (d=="south" or d=="north") and d or nil
                sp,ep=g.pos,g.end_pos
            end
            if links and links:active() then return links:gesture(g) end
            if controls:powerGesture(g) then return true end
            if shot.twoFingerHold(g) then
                local path,err=shot.capture(device)
                notify(path and ("截图已保存  "..path:gsub("^/mnt/us/","")) or ("截图失败  "..tostring(err or "")))
                return true
            end
            if g.ges=="two_finger_hold_release" or g.ges=="two_finger_hold_pan" then return true end
            if (g.ges=="tap" and s.mode=="menu" and g.pos.y<85) or
                (sdir=="south" and (sp or g.pos).y<110) then
                controls:show();return true
            end
            if s.mode=="read" and g.ges=="tap" and g.pos.x>=1032 and g.pos.y<=230 then
                local added=s:toggle()
                if added==nil then notify(s.warning or "书签保存失败")
                else notify(added and "已添加书签" or "已取消书签") end
                UI:setDirty(self,"ui",Geom:new{x=1120,y=0,w=152,h=124})
                return true
            end
            if s.mode=="marks" and g.ges=="hold" and s:markAt(g.pos.x,g.pos.y) then
                s:holdMark(g.pos.x,g.pos.y)
                UI:setDirty(self,"ui")
                return true
            end
            if g.ges == "hold" and g.pos.x < W * .22 and g.pos.y > H * .8 then
                leave("hold")
                return true
            end
            if s.mode=="read" then
                local used,dirty=s:selectGesture(g,links and links:hasBack())
                if dirty then UI:setDirty(self,"ui") end
                if used then return true end
                if linkGesture(g) then return true end
            end
            local x, y = g.pos.x, g.pos.y
            local sy = (sp and sp.y) or y
            if sdir and s.mode=="toc" then
                local stop=ep or g.end_pos
                local old=s.focus
                if (sp or g.pos).x>=1104 and sy>=322 and sy<1334 and stop then
                    s:wheelAt(stop.y)
                else
                    local step=11
                    if sdir=="north" or sdir=="south" then
                        local distance=stop and math.abs(stop.y-sy) or tonumber(g.distance) or 92
                        step=math.min(11,math.max(1,math.floor(distance/92+.5)))
                    end
                    s:wheelTo((s.focus or s:chapter())+((sdir=="north" or sdir=="west") and step or -step))
                end
                if old~=s.focus then UI:setDirty(self,"ui",Geom:new{x=90,y=315,w=1090,h=1180}) end
                return true
            elseif sdir and (s.mode=="marks" or s.mode=="matches") then
                if sdir=="west" or sdir=="north" then x,y=1050,1425
                elseif sdir=="east" or sdir=="south" then x,y=210,1425
                else return false end
            elseif sdir and (s.mode == "menu" or s.mode == "peek") and sy >= 1430 and sy < 1600 and (ep or g.end_pos) then
                x, y = (ep or g.end_pos).x, sy
            elseif (sdir == "west" or sdir == "east") and s.mode == "read" then
                x, y = sdir == "west" and W - 1 or 1, H / 2
            elseif g.ges ~= "tap" then
                return false
            end
            local oldMode=s.mode
            local oldTurns=s.turns
            local t, dir = s:tap(x, y)
            if s.turns~=oldTurns then controls.stats:touch(true,s:progressPct()) end
            if device:canDoSwipeAnimation() then
                if device.kiosMemory and device.kiosMemory.low then dir=nil end
                if dir then device.screen:setSwipeDirection(dir == "next") end
                device.screen:setSwipeAnimations(dir ~= nil)
            end
            if t == "exit" then
                leave()
            elseif t == "handoff" then
                if s:handoff() then handoff=true; leave("handoff") else UI:setDirty(self,"ui") end
            elseif t == "night" then
                apply_night(s.night)
                UI:setDirty(self, "full")
            elseif t == "search" then
                local ok_k, err_k = pcall(search)
                if not ok_k then
                    print("input error", err_k)
                    s.warning = "无法打开键盘"
                    UI:setDirty(self, "ui")
                end
            elseif (oldMode=="toc" or oldMode=="marks" or oldMode=="matches") ~=
                   (s.mode=="toc" or s.mode=="marks" or s.mode=="matches") then
                UI:setDirty(self,"full")
            elseif oldMode=="toc" and s.mode=="toc" then
                UI:setDirty(self,"ui",Geom:new{x=90,y=315,w=1090,h=1180})
            elseif t then
                UI:setDirty(self, t)
            end
            return true
        end

        function view:onSuspend() s.pendingMark=nil;wheelDrag=nil;panState={};suspended=true;s.ahead:clear();UI:unschedule(minuteTick);controls:onSuspend();s:save(true) end
        function view:onNetworkConnected() controls:onNetworkConnected() end
        function view:onNetworkDisconnected() controls:onNetworkDisconnected() end
        function view:onCharging()
            checked=0;controls:onCharging()
            if s.mode=="read" and not suspended then UI:setDirty(self,"ui",Geom:new{x=1040,y=H-56,w=200,h=46}) end
        end
        function view:onNotCharging()
            checked=0;controls:onNotCharging()
            if s.mode=="read" and not suspended then UI:setDirty(self,"ui",Geom:new{x=1040,y=H-56,w=200,h=46}) end
        end
        function view:onResume() suspended=false;startClock();controls:onResume();if not controls.resumePaint then UI:setDirty(self,"full") end end
        function view:onBack()
            if s.mode=="toc" or s.mode=="marks" or s.mode=="matches" then
                s.mode="read";wheelDrag=nil;panState={};UI:setDirty(self,"full");return true
            end
            if s.mode=="read" and links and links:back() then return true end
            leave("back"); return true
        end

        port:pageKeys(view,function()
            return leaving or suspended or s.mode~="read" or (links and links:active())
        end)
        UI:show(view, "full")
        controls.stats:begin(book,s:progressPct())
        startClock()
    end
    local function open(row)
        local target=row.target
        if target then row.target=nil end
        local success,why=xpcall(function() readBook(row.Path,row.Cover,row.jump,target) end,debug.traceback)
        if not success then
            print("[desk] open",why)
            if session then pcall(session.close,session); session=nil end
            controls.reading=false;controls.cover=nil;controls.title=nil;controls.book=nil
            controls.leaveReader=nil
            controls.bmList=nil;controls.bmGo=nil;controls.bmDelete=nil;controls.bmTitle=nil
            controls.notify=nil
            desk:failed()
            UI:show(desk,"full")
        end
    end
    desk=dofile(root.."/desk69.lua")(device,open,controls,root)
    if book~="" then open{Path=book,Cover=os.getenv("PW6_ART")}
    else desk:load();desk:afterBrowser(); UI:show(desk,"full") end
    local ready=os.getenv("KIOS_READY")
    if ready then
        UI:scheduleIn(1.25,function()
            UI:forceRePaint()
            local f=io.open(ready,"w")
            if f then f:write("ready"); f:close() end
        end)
    end
    UI:run()
    desk:stop()
end
local ok,err=xpcall(run,debug.traceback)
if not ok then print(err) end
if session then pcall(session.close,session) end
if port then port.canvas:free() end
if device then pcall(device.exit,device) end
local code=require("ui/uimanager")._exit_code
os.exit(ok and (handoff and 42 or (code==42 or code==43 or code==44 or code==46) and code or 0) or 1,true)
