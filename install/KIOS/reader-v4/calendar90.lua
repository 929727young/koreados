-- Read-only drill-down. Dates use local noon so DST does not shift a day.
return function(stats,shelf,text,title,refresh,weekDay)
    local B=require("ffi/blitbuffer")
    local black,white,gray=B.COLOR_BLACK,B.COLOR_WHITE,B.COLOR_GRAY
    local lfs=require("libs/libkoreader-lfs")
    local C={page=1}
    local function month(d) return d:sub(1,7) end
    local function timeLabel(n)
        if n<60 then return n.." 秒" end
        if n<3600 then return math.floor(n/60).." 分" end
        return math.floor(n/3600).." 时 "..math.floor(n/60%60).." 分"
    end
    local today,oldest=stats:date()
    local function noon(y,m,d)
        return os.time{year=y,month=m,day=d,hour=12,min=0,sec=0}
    end
    local function date(y,m,d)
        return os.date("%Y-%m-%d",noon(y,m,d))
    end
    local function selectDay(k)
        C.selected=k;C.page=1;C.rows={};C.warning=nil
        local day=stats.days[k] or {seconds=0,turns=0}
        C.day=day
        local sec,turns=day.seconds,day.turns
        for p,v in pairs(day.books or {}) do
            C.rows[#C.rows+1]={Path=p,seconds=v.seconds,turns=v.turns}
            sec=sec-v.seconds;turns=turns-v.turns
        end
        table.sort(C.rows,function(a,b)
            if a.seconds~=b.seconds then return a.seconds>b.seconds end
            return a.Path<b.Path
        end)
        -- Versions before 9 only kept daily totals. Never attribute them to a book.
        if sec>0 or turns>0 then
            C.rows[#C.rows+1]={seconds=math.max(sec,0),turns=math.max(turns,0)}
        end
        C.pages=math.max(1,math.ceil(#C.rows/3))
    end
    local function load(k)
        local y,m=tonumber(k:sub(1,4)),tonumber(k:sub(6,7))
        C.month=month(k)
        C.caption=("%d 年 %d 月"):format(y,m)
        C.prev=date(y,m,0)
        C.next=date(y,m+1,1)
        local first=(os.date("*t",noon(y,m,1)).wday+5)%7
        local n=os.date("*t",noon(y,m+1,0)).day
        C.cells={};C.seconds=0;C.turns=0;C.count=0;C.peak=1
        for d=1,n do
            local key=("%s-%02d"):format(C.month,d)
            local v=stats.days[key] or {}
            local sec,turns=v.seconds or 0,v.turns or 0
            C.cells[first+d]={key=key,d=d,seconds=sec,active=key>=oldest and key<=today}
            C.seconds=C.seconds+sec;C.turns=C.turns+turns
            C.peak=math.max(C.peak,sec)
            if sec>0 or turns>0 then C.count=C.count+1 end
        end
        selectDay(k)
    end
    local week=stats:week()
    load(week[weekDay or 7].key or today)
    local function move(delta)
        local k=delta<0 and C.prev or C.next
        if k<oldest or k>today then return end
        if month(k)==month(today) then k=today end
        load(k);refresh()
    end
    local function pill(b,x,y,w,h,str,size,active,dim)
        if active then
            b:paintRoundedRect(x,y,w,h,black,18)
        else
            b:paintBorder(x,y,w,h,2,dim and gray or black,18)
        end
        text(b,str,x+w/2,y+h/2,size or 18,w-20,active and white or dim and gray or black)
    end
    function C:paint(b)
        -- Unified header pills
        pill(b,52,102,190,68,"‹  首页",18)
        text(b,"阅读日历",636,136,25,580)
        pill(b,1046,102,174,68,"今天",18,self.selected==today)

        -- Rounded monthly calendar card
        b:paintRoundedRect(52,196,1168,804,white,26)
        b:paintBorder(52,196,1168,804,2,black,26)
        if self.prev>=oldest then pill(b,98,226,88,64,"‹",26) end
        text(b,self.caption,636,258,23,680)
        if self.next<=today then pill(b,1086,226,88,64,"›",26) end
        b:paintBorder(112,312,1048,56,2,gray,16)
        text(b,("读了 %d 天   ·   %s   ·   翻页 %d 次"):format(self.count,timeLabel(self.seconds),self.turns),636,340,16,1020)
        for i,v in ipairs({"一","二","三","四","五","六","日"}) do
            text(b,v,636+(i-4)*160,424,16,140)
        end
        b:paintRect(88,452,1096,1,gray)
        for i=1,42 do
            local v=self.cells[i]
            if v then
                local x=156+((i-1)%7)*160
                local y=506+math.floor((i-1)/7)*86
                local sel=v.key==self.selected
                if sel then b:paintRoundedRect(x-60,y-35,120,76,black,18)
                elseif v.key==today then b:paintBorder(x-60,y-35,120,76,2,black,18) end
                text(b,tostring(v.d),x,y-2,17,108,sel and white or v.active and black or gray)
                if v.seconds>0 then
                    local w=math.max(12,math.floor(80*v.seconds/self.peak))
                    b:paintRoundedRect(x-math.floor(w/2),y+23,w,7,sel and white or black,3)
                end
            end
        end

        -- Rounded daily breakdown card
        b:paintRoundedRect(52,1016,1168,408,white,26)
        b:paintBorder(52,1016,1168,408,2,gray,26)
        local dateBadge=self.selected:gsub("^%d+%-(%d+)%-(%d+)$","%1 / %2")
        b:paintRoundedRect(88,1044,168,54,black,14)
        text(b,dateBadge,172,1071,18,154,white)
        local summary=timeLabel(self.day.seconds).."   ·   翻页 "..self.day.turns.." 次"
        text(b,self.warning or summary,788,1071,17,760)
        b:paintRect(88,1116,1096,2,gray)
        if #self.rows==0 then text(b,"这一天还没有阅读记录",636,1268,20,1040) end
        for i=1,3 do
            local r=self.rows[(self.page-1)*3+i]
            if not r then break end
            local y=1172+(i-1)*96
            text(b,r.Path and title(r) or "旧版记录（未分书）",92,y,18,660,black,"left")
            text(b,timeLabel(r.seconds).."  ·  "..r.turns.." 次",1178,y,16,400,black,"right")
            if i<3 and self.rows[(self.page-1)*3+i+1] then b:paintRect(92,y+48,1088,1,gray) end
        end

        -- Unified pagination bar or clean hint pill
        if self.pages>1 then
            pill(b,52,1440,256,76,"‹  上一页",18,false,self.page<=1)
            b:paintBorder(546,1446,180,64,2,gray,18)
            text(b,self.page.." / "..self.pages,636,1478,18,164)
            pill(b,964,1440,256,76,"下一页  ›",18,false,self.page>=self.pages)
        elseif self.rows[1] and self.rows[1].Path then
            b:paintBorder(446,1446,380,64,2,gray,18)
            text(b,"点书名继续阅读",636,1478,16,350)
        end
    end
    function C:gesture(g)
        local x,y=g.pos.x,g.pos.y
        if g.ges=="swipe" then
            if g.direction=="west" then move(1) elseif g.direction=="east" then move(-1) end
        elseif g.ges=="tap" then
            if y<196 then
                if x<290 then return "close"
                elseif x>=980 then load(today);refresh() end
            elseif y<330 then
                if x<=286 then move(-1) elseif x>=986 then move(1) end
            elseif y>=466 and y<988 and x>=76 and x<1196 then
                local cell=self.cells[1+math.floor((x-76)/160)+7*math.floor((y-466)/86)]
                if cell and cell.active then selectDay(cell.key);refresh() end
            elseif y>=1124 and y<1416 then
                local r=self.rows[(self.page-1)*3+math.floor((y-1124)/96)+1]
                if not r or not r.Path then return end
                if lfs.symlinkattributes(r.Path,"mode")~="file" then
                    self.warning="原文件已移动或删除";refresh();return
                end
                for _,book in ipairs(shelf) do if book.Path==r.Path then return "open",book end end
                return "open",{Path=r.Path,format=r.Path:lower():match("%.mobi$") and "MOBI" or nil}
            elseif y>=1426 then
                local step=x<376 and -1 or x>=896 and 1 or 0
                local nextPage=self.page+step
                if step~=0 and nextPage>=1 and nextPage<=self.pages then self.page=nextPage;refresh() end
            end
        end
    end
    return C
end
