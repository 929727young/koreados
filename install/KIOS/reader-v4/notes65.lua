return function(root)
    local json=require("dkjson")
    local BB=require("ffi/blitbuffer")
    local file=root.."/highlights65.json"
    local N={data={}}
    local f,err,code=io.open(file,"rb")
    local function valid(data)
        if type(data)~="table" then return false end
        for path,list in pairs(data) do
            if type(path)~="string" or type(list)~="table" then return false end
            for _,v in ipairs(list) do
                if type(v)~="table" or type(v.text)~="string" or type(v.pos0)~="string" or type(v.pos1)~="string" or type(v.time)~="number" or type(v.chapter)~="string" or (v.note and type(v.note)~="string") then return false end
            end
        end
        return true
    end
    if f then
        local raw=f:read("*a"); f:close()
        local ok,data,endpos=pcall(json.decode,raw)
        if ok and valid(data) and not raw:sub(endpos):find("%S") then N.data=data else N.bad=true end
    elseif code~=2 then N.bad=true end
    function N:save()
        if self.bad then return false end
        local ok,done=pcall(function()
            local raw=json.encode(self.data)
            local out=assert(io.open(file..".tmp","wb"))
            local wrote=out:write(raw)
            local closed=out:close()
            return wrote and closed and os.rename(file..".tmp",file)
        end)
        return ok and done
    end
    function N:update(path,list)
        local old=self.data[path]
        self.data[path]=#list>0 and list or nil
        if self:save() then return true end
        self.data[path]=old
        return false
    end
    function N:move(path,to)
        if not self.data[path] then return true end
        if self.data[to] then return false end
        self.data[to],self.data[path]=self.data[path],nil
        if self:save() then return true end
        self.data[path],self.data[to]=self.data[to],nil
        return false
    end
    function N:change(path,item,action,value)
        local list={}
        for _,v in ipairs(self.data[path] or {}) do
            local c={}
            for k,a in pairs(v) do c[k]=a end
            if action=="pin" then c.pin=v==item and not v.pin end
            if v==item and action=="star" then c.star=not v.star end
            if v==item and action=="note" then c.note=value end
            if v~=item or action~="delete" then list[#list+1]=c end
        end
        return self:update(path,list)
    end
    function N:lines(str,width,max)
        local lines,line,n={},"",0
        for c in str:gsub("%s+"," "):gmatch("[\1-\127\194-\244][\128-\191]*") do
            local w=#c==1 and 0.61 or 1
            if n+w>width then
                if #lines==max-1 then return lines,line.."…" end
                lines[#lines+1]=line;line,n="",0
            end
            line=line..c;n=n+w
        end
        return lines,line
    end
    function N:wrap(str,width,max)
        local lines,last=self:lines(str,width,max)
        lines[#lines+1]=last
        return lines
    end
    local function tailPreview(str,maxChars)
        local clean=str:gsub("%s+"," ")
        local chars={}
        for c in clean:gmatch("[\1-\127\194-\244][\128-\191]*") do chars[#chars+1]=c end
        if #chars<=maxChars then return clean end
        return "…"..table.concat(chars,"",#chars-maxChars+1,#chars)
    end
    function N:bind(path,s,jump)
        local d=s.doc
        local selection,anchor,extending,banner,cache,layout
        local hits,hitPage,editing,confirm={},nil,nil,nil
        local function page(xp)
            if d:isXPointerInDocument(xp) then return d:getPageFromXPointer(xp) end
        end
        local function cornerDir(x,y)
            if x>=1120 and y>=1520 then return 1 end
            if x<=150 and y<=110 then return -1 end
        end
        local function turnPage(delta)
            local target=math.max(1,math.min(s.count,s.page+delta))
            if target==s.page then return false end
            d:gotoPage(target)
            s.page=d:getCurrentPage()
            s.turns=(s.turns or 0)+1
            return true
        end
        local function wordAt(x,y)
            local ok,v=pcall(d.getTextFromPositions,d,x,y,x,y,false,false)
            if ok and v and v.pos0 and v.pos1 then return v end
            if d.getNearestWordFromPosition then
                ok,v=pcall(d.getNearestWordFromPosition,d,x,y,0)
                if ok and v and v.pos0 and v.pos1 then return v end
            end
        end
        local function mergeSpan(a0,a1,b0,b1,fallbackChapter)
            if not (a0 and a1 and b0 and b1 and d.compareXPointers and d.getTextFromXPointers) then return nil end
            local ok1,c0=pcall(d.compareXPointers,d,a0,b0)
            local ok2,c1=pcall(d.compareXPointers,d,a1,b1)
            if not (ok1 and ok2 and c0 and c1) then return nil end
            local p0=c0==-1 and b0 or a0
            local p1=c1==1 and b1 or a1
            local okOrd,ord=pcall(d.compareXPointers,d,p0,p1)
            if okOrd and ord==-1 then p0,p1=p1,p0 end
            local ok3,txt=pcall(d.getTextFromXPointers,d,p0,p1,false,false)
            if not (ok3 and type(txt)=="string" and txt:find("%S")) then return nil end
            local okp,startPage=pcall(page,p0)
            local ch=(okp and type(startPage)=="number" and s:chapter_title(startPage)) or fallbackChapter or s:chapter_title() or ""
            return {text=txt,pos0=p0,pos1=p1,chapter=ch,time=os.time()}
        end
        local function saveSelection()
            if not selection then return end
            local list={selection}
            for _,v in ipairs(N.data[path] or {}) do
                if v.pos0~=selection.pos0 or v.pos1~=selection.pos1 then list[#list+1]=v
                else list[1]=v end
            end
            banner=not N:update(path,list) and "保存失败，请检查存储" or nil
            cache=nil
        end
        local function clearAll()
            editing,confirm,selection,anchor,extending=nil,nil,nil,nil,nil
        end
        if jump then
            local ok,p=pcall(page,jump)
            if ok and type(p)=="number" and p>=1 and p<=s.count then
                d:gotoPage(p);s.page=d:getCurrentPage()
            else s.quotePreview=nil;banner="原文位置已变化" end
        end
        function s:quote()
            for _,v in ipairs(N.data[path] or {}) do if v.pin then return v.text end end
        end
        function s:selecting()
            return anchor~=nil or extending~=nil
        end
        function s:selectGesture(g,back,sdir)
            local x,y=g.pos.x,g.pos.y
            if g.ges=="hold" then
                if extending then
                    if y>=1540 then return true,false end
                    anchor={
                        x=x,y=y,lx=x,ly=y,page=s.page,
                        pos0=extending.pos0,pos1=extending.pos1,chapter=extending.chapter,
                        cornerArmed=cornerDir(x,y)==nil,cornerPaused=false,fromExtend=true,
                    }
                    local cur=wordAt(x,y)
                    if cur then
                        local merged=mergeSpan(extending.pos0,extending.pos1,cur.pos0,cur.pos1,extending.chapter)
                        if merged then selection=merged;banner=nil end
                    end
                    return true,true
                end
                banner=nil;selection=nil;editing=nil;confirm=nil;extending=nil
                local w=wordAt(x,y)
                anchor={
                    x=x,y=y,lx=x,ly=y,page=s.page,
                    pos0=w and w.pos0,pos1=w and w.pos1,
                    chapter=s:chapter_title() or "",
                    cornerArmed=cornerDir(x,y)==nil,cornerPaused=false,
                }
                if w and w.text and w.text:find("%S") then
                    selection={text=w.text,pos0=w.pos0,pos1=w.pos1,chapter=anchor.chapter,time=os.time()}
                end
                return true,true
            elseif anchor and (g.ges=="hold_pan" or g.ges=="hold_release") then
                if g.ges=="hold_pan" then
                    local cdir=cornerDir(x,y)
                    if cdir~=anchor.pauseCorner then
                        anchor.cornerPaused=false
                        anchor.pauseCorner=nil
                    end
                    if not cdir then
                        anchor.cornerArmed=true
                    elseif anchor.cornerArmed and anchor.pos0 and anchor.pos1 then
                        if turnPage(cdir) then
                            anchor.cornerArmed=false
                            anchor.cornerPaused=true
                            anchor.pauseCorner=cdir
                            anchor.crossed=true
                            anchor.lx,anchor.ly=x,y
                            return true,"partial"
                        end
                    end
                    if anchor.cornerPaused then return true,false end
                    if math.abs(x-(anchor.lx or anchor.x))<24 and math.abs(y-(anchor.ly or anchor.y))<24 then
                        return true,false
                    end
                end
                anchor.lx,anchor.ly=x,y
                if not anchor.fromExtend and s.page==anchor.page then
                    local ok,v=pcall(d.getTextFromPositions,d,anchor.x,anchor.y,x,y,false,false)
                    if ok and v and v.text and v.text:find("%S") and v.pos0 and v.pos1 then
                        if not anchor.pos0 then anchor.pos0,anchor.pos1=v.pos0,v.pos1 end
                        selection={text=v.text,pos0=v.pos0,pos1=v.pos1,chapter=anchor.chapter,time=os.time()}
                    end
                elseif not anchor.cornerPaused then
                    local cur=wordAt(x,y)
                    if cur and anchor.pos0 and anchor.pos1 then
                        local merged=mergeSpan(anchor.pos0,anchor.pos1,cur.pos0,cur.pos1,anchor.chapter)
                        if merged then selection=merged;banner=nil end
                    end
                end
                if g.ges=="hold_release" then
                    local wasExtend=anchor.fromExtend
                    anchor=nil
                    if not wasExtend and not selection then banner="请长按正文并拖动选字" end
                end
                return true,true
            elseif extending then
                if g.ges=="tap" then
                    if y>=1540 then
                        if x<318 then
                            clearAll();banner=nil
                            return true,true
                        elseif x<636 then
                            if turnPage(-1) then return true,"partial" end
                            return true,false
                        elseif x<954 then
                            if turnPage(1) then return true,"partial" end
                            return true,false
                        else
                            saveSelection();clearAll()
                            return true,true
                        end
                    end
                    local cur=wordAt(x,y)
                    if cur then
                        local merged=mergeSpan(extending.pos0,extending.pos1,cur.pos0,cur.pos1,extending.chapter)
                        if merged then selection=merged;banner=nil;return true,true end
                    end
                    return true,false
                end
                local dir=sdir
                if not dir and (g.ges=="swipe" or g.ges=="multiswipe") then
                    local gd=g.direction or ""
                    dir=gd:find("west",1,true) and "west" or gd:find("east",1,true) and "east" or nil
                end
                if dir=="west" then
                    if turnPage(1) then return true,"partial" end
                    return true,false
                elseif dir=="east" then
                    if turnPage(-1) then return true,"partial" end
                    return true,false
                end
                return true,false
            elseif g.ges=="tap" and (selection or banner) then
                if editing and y>=1590 and x>=636 then
                    if not confirm and editing.note and editing.note~="" then
                        confirm=true
                        return true,true
                    end
                    local ok=N:change(path,editing,"delete")
                    if not ok then banner="取消失败，划线已保留" end
                    cache=nil;hits={}
                elseif selection and not editing and y>=1490 then
                    if x>=424 and x<848 then
                        local okp,p0=pcall(page,selection.pos0)
                        extending={
                            pos0=selection.pos0,pos1=selection.pos1,
                            page=(okp and type(p0)=="number") and p0 or s.page,
                            chapter=selection.chapter or s:chapter_title() or "",
                        }
                        banner=nil
                        local turned=turnPage(1)
                        return true,turned and "partial" or true
                    elseif x>=848 then
                        saveSelection()
                    else
                        banner=nil
                    end
                else
                    banner=nil
                end
                clearAll()
                return true,true
            else
                if g.ges=="tap" then
                    if self.quotePreview and y>=1615 then
                        if back and x<480 then return false end
                        if not self:finishQuote(x>=900) then banner="无法返回原进度" end
                        hits={}
                        return true,true
                    end
                    if hitPage==self.page and layout==self.layout65 and y<1615 then
                        for _,r in ipairs(hits) do
                            if x>=r[1]-5 and x<=r[2]+5 and y>=r[3]-4 and y<=r[4]+6 then
                                editing=r[5];selection=editing;confirm=nil
                                return true,true
                            end
                        end
                    end
                end
                if g.ges=="swipe" or g.ges=="multiswipe" or g.ges=="pan_release" then clearAll();banner=nil end
                return false
            end
        end
        function s:paintNotes(b,middle,back,popup)
            hits,hitPage={},self.page
            if popup then return end
            local function underline(v,h)
                local boxes=d:getWordBoxesFromPositions(v.pos0,v.pos1,true)
                for _,r in ipairs(boxes or {}) do
                    local x,x1,y=math.max(0,r.x0),math.min(1272,r.x1),r.y1-3
                    if y>=0 and y+h<=1696 and x1>x then
                        b:paintRect(x,y,x1-x,h,BB.COLOR_BLACK)
                        if h==3 then hits[#hits+1]={x,x1,r.y0 or y-32,r.y1,v} end
                    end
                end
            end
            if not cache or layout~=s.layout65 then
                cache,layout={},s.layout65
                for _,v in ipairs(N.data[path] or {}) do
                    pcall(function()
                        local a,z=page(v.pos0),page(v.pos1)
                        if a and z then
                            for i=math.max(1,a),math.min(s.count,z) do
                                cache[i]=cache[i] or {};table.insert(cache[i],v)
                            end
                        end
                    end)
                end
            end
            for _,v in ipairs(cache[s.page] or {}) do pcall(underline,v,3) end
            if selection then pcall(underline,selection,6) end
            if anchor and anchor.cornerPaused then
                b:paintRect(0,1626,1272,70,BB.COLOR_WHITE)
                b:paintRect(0,1626,1272,2,BB.COLOR_BLACK)
                middle(b,"已翻至第 "..s.page.." 页 · 移动手指到目标文字继续划线",636,1661,17,1180)
            elseif extending and not anchor then
                b:paintRect(0,1540,1272,156,BB.COLOR_WHITE)
                b:paintRect(0,1540,1272,3,BB.COLOR_BLACK)
                local head="跨页续划 · 点正文选终点"
                if selection and selection.text then head="续划中 · "..tailPreview(selection.text,22) end
                middle(b,head,636,1572,17,1180)
                b:paintRect(0,1602,1272,2,BB.COLOR_GRAY)
                b:paintRect(318,1616,2,64,BB.COLOR_GRAY)
                b:paintRect(636,1616,2,64,BB.COLOR_GRAY)
                b:paintRect(954,1616,2,64,BB.COLOR_GRAY)
                middle(b,"取消",159,1648,20,290)
                middle(b,"‹ 上页",477,1648,20,290)
                middle(b,"下页 ›",795,1648,20,290)
                middle(b,"保存划线",1113,1648,20,290)
            elseif (selection and not anchor) or banner then
                b:paintRect(0,1490,1272,206,BB.COLOR_WHITE)
                b:paintRect(0,1490,1272,3,BB.COLOR_BLACK)
                if banner then middle(b,banner,636,1590,20,1120)
                elseif editing then
                    middle(b,confirm and "同时删除这条划线的笔记？" or selection.text:gsub("%s+"," "),636,1545,18,1120)
                    b:paintRect(636,1608,2,64,BB.COLOR_GRAY)
                    middle(b,"取消",318,1640,22,500);middle(b,confirm and "确认删除" or "取消划线",954,1640,22,500)
                else
                    middle(b,selection.text:gsub("%s+"," "),636,1545,18,1120)
                    b:paintRect(424,1608,2,64,BB.COLOR_GRAY)
                    b:paintRect(848,1608,2,64,BB.COLOR_GRAY)
                    middle(b,"取消",212,1640,22,380)
                    middle(b,"跨页续划",636,1640,22,380)
                    middle(b,"保存划线",1060,1640,22,380)
                end
            elseif self.quotePreview and not anchor then
                local x=back and 480 or 0
                b:paintRect(x,1615,1272-x,81,BB.COLOR_WHITE)
                b:paintRect(x,1615,1272-x,2,BB.COLOR_BLACK)
                b:paintRect(899,1630,2,52,BB.COLOR_BLACK)
                middle(b,(back and "" or "摘录预览    ").."‹ 返回进度 "..self.quotePreview.pct.."%",math.floor((x+900)/2),1656,18,880-x)
                middle(b,"从此处读",1086,1656,18,352)
            end
        end
    end
    return N
end
