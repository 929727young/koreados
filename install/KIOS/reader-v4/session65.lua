local engine
-- Multi-book CREngine session with per-book progress/bookmarks, TOC fallback,
-- typography controls, and KOReader .sdr / history.lua sync.
local function create(root, book, mark, opts)
    opts = opts or {}
    engine = engine or dofile(root .. "/engine.lua")
    local marks = dofile(root .. "/marks.lua")
    local sync = dofile(root .. "/sync41.lua")

    local books_dir = root .. "/books"
    sync.ensure_dir(books_dir)
    local bid = sync.book_id(book)
    local pos_path = books_dir .. "/" .. bid .. ".pos"
    local mpath = books_dir .. "/" .. bid .. ".marks"
    local prefs_path = root .. "/prefs.txt"
    local hist_path = opts.history_path or "/mnt/us/koreader/history.lua"

    local prefs = sync.load_prefs(prefs_path)
    local s = {
        mode = "read",
        font = engine.resolve_font(prefs.font),
        size = prefs.size,
        spacing = prefs.spacing,
        margin = prefs.margin,
        anim = prefs.anim,
        footer = prefs.footer,
        night = prefs.night,
        offset = 0,
        turns = 0,
        book = book,
    }

    local base_name = (book:match("([^/\\]+)$") or "EPUB"):gsub("%.epub$", ""):gsub("%.EPUB$", "")
    local d = engine.open(book, s, mark)
    local buf = engine.bb.new(1272, 1696)

    local boundaries={}
    local hasChapters
    local function index()
        s.count = math.max(1, d:getPages() or 1)
        local toc = d:getToc()
        if type(toc) ~= "table" or #toc == 0 then
            s.toc = { { title = base_name, page = 1, depth = 1 } }
        else
            s.toc = toc
        end
        -- Layout changes invalidate page numbers. Keep the document's original
        -- TOC indices for bookmarks and Legado, and binary search a separate map.
        boundaries={}
        for i,entry in ipairs(s.toc) do
            local p=tonumber(entry.page)
            if p and p>=1 and p<=s.count then
                boundaries[#boundaries+1]={page=p,index=i}
            end
        end
        table.sort(boundaries,function(a,b)
            if a.page==b.page then return a.index<b.index end
            return a.page<b.page
        end)
        hasChapters=#boundaries>1 and boundaries[1].page~=boundaries[#boundaries].page
    end
    index()

    local xp = sync.resume(pos_path,book,function(p) return d:isXPointerInDocument(p) end)
    if xp then
        d:gotoXPointer(xp)
    else
        d:gotoPage(1)
    end
    s.page = d:getCurrentPage()

    function s:progressPct()
        return self.quotePreview and self.quotePreview.pct or math.floor(self.page*100/self.count)
    end
    if opts.excerpt then
        s.quotePreview={pos=xp or d:getXPointer(),pct=s:progressPct(),page=s.page}
    end
    function s:finishQuote(adopt)
        local origin=self.quotePreview
        if not origin then return end
        if not adopt then
            local ok,n=pcall(function()
                if origin.pos and origin.pos~="" and d:isXPointerInDocument(origin.pos) then
                    d:gotoXPointer(origin.pos)
                else d:gotoPage(math.min(origin.page,self.count)) end
                return d:getCurrentPage()
            end)
            if not ok or not n or n<1 or n>self.count then return false end
            self.page=n
        end
        self.quotePreview=nil
        if self.ahead then self.ahead:clear() end
        if adopt then self:save(true,true) end
        return true
    end

    local function boundary(n)
        local lo,hi=1,#boundaries
        while lo<=hi do
            local mid=math.floor((lo+hi)/2)
            if boundaries[mid].page<=n then lo=mid+1 else hi=mid-1 end
        end
        return hi
    end
    function s:chapter_for(page_num)
        local v=boundaries[boundary(page_num)]
        return v and v.index or 1
    end
    function s:remaining(page)
        page=page or self.page
        if page>=self.count then return "全书最后一页" end
        if not hasChapters then return "全书还剩 "..(self.count-page).." 页" end
        local i=boundary(page)
        local nextEntry=boundaries[i+1]
        local left=(nextEntry and nextEntry.page-1 or self.count)-page
        if i==0 then return "正文前还剩 "..left.." 页" end
        return left==0 and "本章最后一页" or "本章还剩 "..left.." 页"
    end

    function s:chapter()
        return self:chapter_for(self.page)
    end

    function s:chapter_title(page_num)
        local idx = self:chapter_for(page_num or self.page)
        local item = self.toc[idx]
        return (item and item.title and item.title ~= "") and item.title or base_name
    end

    local raw = marks.load(mpath)
    local function mapped()
        local list = marks.pages(raw, function(p) return d:getPageFromXPointer(p) end)
        for _, item in ipairs(list) do
            item.title = s:chapter_title(item.page)
        end
        s.marked = list
    end
    mapped()

    local function write(label, fn, ...)
        local ok, done, err = pcall(fn, ...)
        if not ok or not done then
            print("[lab] save error",label,ok and err or done)
            return false
        end
        return true
    end

    -- One history update per open. Retry failed writes, never discard a changed position.
    local history_ok, lastpos, lastmeta
    local function prefkey(p)
        return table.concat({p.font,p.size,p.spacing,p.margin,tostring(p.anim),p.footer,tostring(p.night)},"|")
    end
    local lastprefs=prefkey(prefs)
    local pf=io.open(prefs_path,"rb")
    if pf then pf:close() else lastprefs=nil end
    local function promote()
        if not opts.skip_history and not history_ok then
            history_ok=write("history",sync.sync_history,hist_path,book)
        end
    end
    function s:save(sync_hist, force)
        if not d then return false end
        local pos = d:getXPointer()
        if not pos or pos == "" then return false end
        local key=prefkey(self)
        if key~=lastprefs and write("prefs",sync.save_prefs,prefs_path,self) then lastprefs=key end
        if self.quotePreview then return false end
        local local_ok=lastpos==pos or write("position",sync.save_book_xp,pos_path,pos)
        if local_ok then lastpos=pos end
        local meta=pos.."|"..self.page.."|"..self.count
        local synced = not opts.skip_sdr and ((not force and meta==lastmeta) or
            write("sdr",sync.sync_sdr,book,pos,self.page,self.count))
        if synced then lastmeta=meta end
        if sync_hist then promote() end
        if self.legado then self:legado("save") end
        if not local_ok and not synced then self.warning="进度保存失败" end
        return synced and pos
    end

    function s:handoff()
        if self.quotePreview then self.warning="请先返回进度或选择从此处读";self.mode="menu";return false end
        local pos=self:save(true,true)
        if not pos or sync.read_sdr_xpointer(book)~=pos then
            self.warning="进度未同步，已留在本书"
            self.mode="menu"
            return false
        end
        self.handed_off=true
        return true
    end

    promote()

    function s:checkpoint()
        if not self.handed_off then self:save(true) end
        self.checkpointed=true
    end

    function s:close()
        if not d then return end
        if not self.checkpointed then self:checkpoint() end
        if self.ahead then self.ahead:close();self.ahead=nil end
        buf:free()
        d:close()
        d = nil
    end

    local drawnPage,drawnKey
    function s:renderKey()
        return (self.layout65 or 0)*2+(self.night and 1 or 0)
    end
    function s:draw()
        local page=self.mode=="peek" and self.peek or self.page
        local key=self:renderKey()
        if drawnPage~=page or drawnKey~=key then
            local cached=self.ahead and self.ahead:take(page,key,buf)
            if cached then buf=cached
            else
                local started=os.clock()
                local images=d:drawCurrentPage(buf,false,self.night,true,false)
                local ms=math.floor((os.clock()-started)*1000)
                if ms>=100 then print("[render] foreground cpu ms",ms,"images",images) end
            end
            drawnPage,drawnKey=page,key
        end
        return buf
    end

    function s:bookmark()
        for _, t in ipairs(self.marked) do
            if t.page == self.page then return t.xp end
        end
    end

    local function saveMarks(copy)
        if #copy > 100 or not marks.save(mpath, copy) then
            s.warning = "书签保存失败"
            return false
        end
        raw = copy
        mapped()
        return true
    end

    function s:toggle()
        local copy, remove = {}, {}
        for _, t in ipairs(self.marked) do
            if t.page == self.page then remove[t.xp] = true end
        end
        -- Keep unresolved positions. A different edition may resolve them later.
        for _, xp in ipairs(raw) do
            if not remove[xp] then copy[#copy + 1] = xp end
        end
        if not next(remove) then copy[#copy + 1] = d:getXPointer() end
        return saveMarks(copy)
    end

    function s:markAt(x,y)
        if self.mode=="marks" and x>=60 and x<1212 and y>=310 and y<1350 then
            return self.marked[self.offset+1+math.floor((y-310)/130)]
        end
    end

    function s:holdMark(x,y)
        local item=self:markAt(x,y)
        self.warning=nil
        self.pendingMark=item and item.xp
    end

    local function removeMark(xp)
        local copy={}
        for _,saved in ipairs(raw) do
            if saved~=xp then copy[#copy+1]=saved end
        end
        if #copy<#raw and saveMarks(copy) then
            s.offset=math.min(s.offset,math.max(0,math.floor((#s.marked-1)/8)*8))
        end
    end

    local function clamp(n, a, b) return math.max(a, math.min(n, b)) end
    local function go(n,jump)
        local dest=tonumber(n)
        if not dest then return end
        local old=s.page
        local origin=jump and s.remember and d:getXPointer()
        s.peek = nil
        d:gotoPage(clamp(dest, 1, s.count))
        s.page = d:getCurrentPage()
        if origin and old~=s.page then s.remember(origin) end
        s.mode = "read"
    end

    local function reflow()
        s.layout65=(s.layout65 or 0)+1
        local pos = d:getXPointer()
        engine.apply(d, s)
        d:renderDocument()
        index()
        if pos and pos ~= "" and d:isXPointerInDocument(pos) then
            d:gotoXPointer(pos)
        end
        s.page = d:getCurrentPage()
        mapped()
        s:save(false)
    end

    function s:preview()
        d:gotoPage(self.peek)
        local page_bb = self:draw():scale(750, 1000)
        d:gotoPage(self.page)
        return page_bb
    end

    function s:search(text)
        local items = d:findAllText(text, true, false, 50, true, 6, 0) or {}
        self.matches = {}
        for _, v in ipairs(items) do
            local n = d:getPageFromXPointer(v.start)
            if n and n > 0 then
                local snippet = ((v.prev_text or "") .. (v.text or v.matched_text or text) .. (v.next_text or "")):gsub("%s+", " ")
                table.insert(self.matches, { page = n, title = snippet })
            end
        end
        self.query = text
        self.mode = "matches"
        self.offset = 0
    end

    function s:items()
        if self.mode == "toc" then return self.toc
        elseif self.mode == "marks" then return self.marked
        else return self.matches or {} end
    end

    s.typefaces={{"LXGW WenKai","霞鹜文楷"},{"LXGW ZhenKai GB","霞鹜臻楷"},
        {"Source Han Serif CN","思源宋体"},{"Noto Sans CJK SC","思源黑体"}}
    function s:has_font(face) return engine.has_font(face) end

    -- The document TOC remains immutable for progress, notes and sync.
    -- Track only the visible indices in the wheel. A collapsed parent
    -- represents the current chapter until its ancestors are expanded.
    local function heading(title,unit)
        local n=tostring(title or ""):gsub("%s+",""):match("^第(.-)"..unit)
        if not n or n=="" then return false end
        for _,digit in ipairs({"零","〇","一","二","三","四","五","六","七","八","九","十","百","千","两","万"}) do
            n=n:gsub(digit,"")
        end
        return not n:find("%D")
    end
    function s:openToc()
        local toc=self.toc
        local tree={parent={},level={},last={},open={}}
        self.tocTree=tree
        local flat=true
        for i=2,#toc do
            if (tonumber(toc[i].depth) or 1)~=(tonumber(toc[1].depth) or 1) then flat=false;break end
        end
        local volume,stack=nil,{}
        for i,t in ipairs(toc) do
            local depth=tonumber(t.depth) or 1
            if flat then
                local name=tostring(t.title or "")
                if heading(name,"卷") and not name:match("卷.*第.-章") then
                    volume=i
                elseif volume and (heading(name,"章") or heading(name,"回") or heading(name,"节")) then
                    depth=depth+1
                else volume=nil end
            end
            while #stack>0 and stack[#stack].depth>=depth do
                tree.last[stack[#stack].index]=i-1
                stack[#stack]=nil
            end
            tree.parent[i]=stack[#stack] and stack[#stack].index
            tree.level[i]=#stack
            stack[#stack+1]={depth=depth,index=i}
        end
        for _,node in ipairs(stack) do tree.last[node.index]=#toc end
        -- Skip a single wrapper around the whole book, but keep a lone volume folded.
        if tree.last[1]==#toc and #toc>1 and not heading(toc[1].title,"卷") then
            tree.open[1]=true
        end
        self:tocCurrent()
    end
    function s:tocRows()
        local tree=self.tocTree
        local current=self:chapter()
        self.visibleToc={}
        self.visibleChapter=1
        local i=1
        while i<=#self.toc do
            local rows=self.visibleToc
            rows[#rows+1]=i
            if i<=current then self.visibleChapter=#rows end
            i=tree.open[i] and i+1 or tree.last[i]+1
        end
    end
    function s:tocCurrent()
        if not self.tocTree then return self:openToc() end
        -- Include the current row itself when reading a volume introduction.
        local i=self:chapter()
        while i do
            if self.tocTree.last[i]>i then self.tocTree.open[i]=true end
            i=self.tocTree.parent[i]
        end
        self:tocRows()
        self:wheelTo(self.visibleChapter)
    end
    function s:tocTap(row)
        local i=self.visibleToc and self.visibleToc[row] or (not self.visibleToc and row)
        if not i then return end
        local tree=self.tocTree
        if tree and tree.last[i]>i then
            tree.open[i]=not tree.open[i]
            self:tocRows()
            self.focus=row
            self.offset=clamp(self.offset,0,math.max(0,#self.visibleToc-11))
            if tree.open[i] and row-self.offset>8 then self.offset=math.min(row-5,math.max(0,#self.visibleToc-11)) end
        else
            local t=self.toc[i]
            if t and tonumber(t.page) and tonumber(t.page)>0 then go(t.page,true) end
        end
    end

    -- A single window for both hit testing and painting. The focus stays
    -- centered except at the ends, where empty slots would hide useful titles.
    function s:wheelTo(i)
        self.focus=clamp(i,1,math.max(1,#(self.visibleToc or self.toc)))
        self.offset=clamp(self.focus-6,0,math.max(0,#(self.visibleToc or self.toc)-11))
    end
    function s:wheelAt(y)
        self:wheelTo(1+math.floor(clamp((y-322)/1012,0,1)*math.max(0,#(self.visibleToc or self.toc)-1)+.5))
    end
    function s:tap(x, y)
        local m = self.mode
        self.warning = nil
        if self.pendingMark then
            local xp,item=self.pendingMark,self:markAt(x,y)
            self.pendingMark=nil
            if item and item.xp==xp then removeMark(xp) end
            return "ui"
        end
        if m == "read" then
            if y > 1600 and x < 530 then
                self.footer = ({4,3,1,2})[self.footer] or 1
                self:save(false)
            elseif y < 340 or (x >= 356 and x < 916) then
                self.mode = "menu"
            else
                local delta = x < 356 and -1 or 1
                if self.page + delta < 1 or self.page + delta > self.count then return end
                go(self.page + delta)
                self.turns = self.turns + 1
                if self.turns % 10 == 0 then self:save(false) end
                return self.turns % 8 == 0 and "full" or "partial",
                    self.anim and (delta == 1 and "next" or "prev") or nil
            end
        elseif m == "menu" or m == "peek" then
            if y < 74 then return
            elseif y < 208 then
                self.peek = nil
                self.mode = "menu"
                if x < 320 then return "exit"
                elseif x < 402 then return
                elseif x < 598 then self.mode = "font"
                elseif x < 765 then self.mode = "toc"; self:openToc()
                elseif x < 938 then self:toggle()
                elseif x < 1114 then return "search"
                else self.mode = "more" end
            elseif y >= 1500 and y < 1590 then
                local n = self.peek or self.page
                if x < 150 then n = n - 1
                elseif x > 1122 then n = n + 1
                else n = 1 + math.floor(clamp((x - 177) / 918, 0, 1) * (self.count - 1) + .5) end
                self.peek = clamp(n, 1, self.count)
                self.mode = "peek"
            elseif m == "peek" and x >= 261 and x < 1011 and y >= 275 and y < 1275 then
                go(self.peek,true)
            else
                self.peek = nil
                self.mode = "read"
            end
        elseif m == "more" then
            if x >= 580 and y >= 208 and y < 344 then
                self.anim = not self.anim
                self:save(false)
            elseif x >= 580 and y >= 344 and y < 480 then
                self.night = not self.night
                self:save(false)
                return "night"
            elseif x >= 580 and y >= 480 and y < 616 then
                self.mode = "marks"; self.offset = 0
            elseif x >= 580 and y >= 616 and y < 752 then
                self.footer = ({4,3,1,2})[self.footer] or 1
                self:save(false)
            else
                self.mode = "menu"
            end
        elseif m == "font" then
            -- Bottom Aa sheet: y in [880, 1696]
            if y < 880 or y >= 1600 or (y < 1000 and x > 1090) then
                self.mode = "read"
            elseif y >= 1020 and y < 1140 then
                local row=self.typefaces[1+math.floor((x-56)/290)]
                if row and row[1]~=self.font and self:has_font(row[1]) then
                    local resolved=engine.resolve_font(row[1])
                    if resolved==row[1] then self.font=resolved;reflow() end
                end
            elseif y >= 1160 and y < 1310 then
                -- Row 2: Font size slider (36..68, step 4)
                local size
                if x < 240 then size = self.size - 4
                elseif x > 1032 then size = self.size + 4
                else size = 36 + 4 * math.floor(clamp((x - 282) / 708, 0, 1) * 8 + .5) end
                size = clamp(size, 36, 68)
                if size ~= self.size then
                    self.size = size
                    reflow()
                end
            elseif y >= 1330 and y < 1450 then
                -- Row 3: Line spacing (105 | 120 | 140)
                local sp = x < 460 and 105 or (x < 812 and 120 or 140)
                if sp ~= self.spacing then
                    self.spacing = sp
                    reflow()
                end
            elseif y >= 1460 and y < 1580 then
                -- Row 4: Margin (45 | 70 | 95)
                local mg = x < 460 and 45 or (x < 812 and 70 or 95)
                if mg ~= self.margin then
                    self.margin = mg
                    reflow()
                end
            end
        else
            if x < 60 or x >= 1212 or y < 160 or y >= 1510 or (y < 310 and x >= 1040) then
                self.mode = "read"
            elseif y < 310 and m ~= "matches" then
                self.mode = x < 550 and "toc" or "marks"
                if self.mode=="toc" then self:openToc() else self.offset=0 end
            elseif m=="toc" then
                if y>=1350 then
                    if x<420 then self:wheelTo(self.focus-11)
                    elseif x>=852 then self:wheelTo(self.focus+11)
                    else self:tocCurrent() end
                elseif y>=322 and y<1334 then
                    if x>=1104 then self:wheelAt(y)
                    else
                        self:tocTap(self.offset+1+math.floor((y-322)/92))
                    end
                end
            elseif y >= 310 and y < 1350 then
                local item = self:items()[self.offset + 1 + math.floor((y - 310) / 130)]
                if item then go(item.page,true) end
            elseif y >= 1350 then
                self.offset = clamp(
                    self.offset + (x < 636 and -8 or 8),
                    0,
                    math.max(0, math.floor((#self:items() - 1) / 8) * 8)
                )
            end
        end
        return "ui"
    end

    dofile(root.."/legado63.lua")(root,bid,s,d,sync)
    s.doc=d
    return s
end

return create
