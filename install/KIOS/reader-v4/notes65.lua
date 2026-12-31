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
    function N:bind(path,s,jump)
        local d=s.doc
        local selection,anchor,banner,cache,layout
        local hits,hitPage,editing,confirm={},nil,nil,nil
        local function page(xp)
            if d:isXPointerInDocument(xp) then return d:getPageFromXPointer(xp) end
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
        function s:selectGesture(g,back)
            local x,y=g.pos.x,g.pos.y
            if g.ges=="hold" then anchor={x,y};banner=nil;selection=nil;editing=nil;confirm=nil
            elseif anchor and (g.ges=="hold_pan" or g.ges=="hold_release") then
                if g.ges=="hold_pan" and math.abs(x-(anchor[3] or anchor[1]))<24 and math.abs(y-(anchor[4] or anchor[2]))<24 then return true,false end
            elseif g.ges=="tap" and (selection or banner) then
                if editing and y>=1590 and x>=636 then
                    if not confirm and editing.note and editing.note~="" then
                        confirm=true
                        return true,true
                    end
                    local ok=N:change(path,editing,"delete")
                    if not ok then banner="取消失败，划线已保留" end
                    cache=nil;hits={}
                elseif selection and not editing and y>=1490 and x>=636 then
                    local list={selection}
                    for _,v in ipairs(N.data[path] or {}) do
                        if v.pos0~=selection.pos0 or v.pos1~=selection.pos1 then list[#list+1]=v
                        else list[1]=v end
                    end
                    banner=not N:update(path,list) and "保存失败，请检查存储" or nil
                    cache=nil
                else banner=nil end
                editing,confirm=nil,nil
                selection,anchor=nil,nil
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
                if g.ges=="swipe" or g.ges=="multiswipe" or g.ges=="pan_release" then selection,anchor,banner,editing,confirm=nil,nil,nil,nil,nil end
                return false
            end
            anchor[3],anchor[4]=x,y
            local ok,v=pcall(d.getTextFromPositions,d,anchor[1],anchor[2],x,y,false,false)
            if ok and v and v.text and v.text:find("%S") and v.pos0 and v.pos1 then
                selection={text=v.text,pos0=v.pos0,pos1=v.pos1,chapter=s:chapter_title() or "",time=os.time()}
            end
            if g.ges=="hold_release" then anchor=nil;if not selection then banner="请长按正文并拖动选字" end end
            return true,true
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
            if (selection and not anchor) or banner then
                b:paintRect(0,1490,1272,206,BB.COLOR_WHITE)
                b:paintRect(0,1490,1272,3,BB.COLOR_BLACK)
                if banner then middle(b,banner,636,1590,20,1120)
                else
                    middle(b,confirm and "同时删除这条划线的笔记？" or selection.text:gsub("%s+"," "),636,1545,18,1120)
                    middle(b,"取消",318,1640,22,500);middle(b,editing and (confirm and "确认删除" or "取消划线") or "保存划线",954,1640,22,500)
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
