return function(N,text,title)
    local BB=require("ffi/blitbuffer")
    local Font=require("ui/font")
    local Text=require("ui/widget/textwidget")
    local per,start,stride,height=6,385,171,155
    local widget={page=1,onlyStars=false,items={},pages=1}
    local function left(b,s,x,y,size,width)
        local w=Text:new{text=s,face=Font:getFace("cfont",size),max_width=width,fgcolor=BB.COLOR_BLACK}
        w:paintTo(b,x,math.floor(y-w:getSize().h/2));w:free()
    end
    function widget:reset()
        self.page=1;self.onlyStars=false;self.folder=nil;self.parentPage=1;self.parentStars=false
        self.items={};self.pages=1
    end
    function widget:back()
        if not self.folder then return false end
        self.folder=nil;self.page=self.parentPage;self.onlyStars=self.parentStars;self.items={}
        return true
    end
    local function folderRow(b,row,y)
        local c=BB.COLOR_BLACK
        b:paintRoundedRect(69,y+50,93,68,c,9)
        b:paintRoundedRect(69,y+36,46,30,c,8)
        b:paintRect(77,y+62,77,4,BB.COLOR_WHITE)
        left(b,title(row),196,y+46,22,738)
        local info=#row.items.." 条摘录   ·   "..row.notes.." 条摘要   ·   "..row.stars.." 条收藏"
        if row.duplicate then info=(row.Path:match("(.+)/[^/]+$") or ""):gsub("^/mnt/us/","").."   ·   "..info end
        left(b,info,196,y+107,16,855)
        text(b,os.date("%Y.%m.%d",row.time),1060,y+46,14,246)
        text(b,"›",1170,y+100,22)
        b:paintRect(54,y+height,1164,2,BB.COLOR_GRAY)
    end
    function widget:paint(b)
        if self.folder and not (N.data[self.folder] or {})[1] then self:back() end
        local rows,total={},0
        if self.folder then
            for _,v in ipairs(N.data[self.folder]) do
                if not self.onlyStars or v.star then
                    rows[#rows+1]={Path=self.folder,v=v,index=#rows+1}
                end
            end
            left(b,"‹  全部书籍",58,330,18,245)
            text(b,title{Path=self.folder}.."  ·  "..#rows.." 条",618,330,19,610)
        else
            local names={}
            for path,items in pairs(N.data) do
                if items[1] then
                    local row={Path=path,items=items,notes=0,stars=0,time=0}
                    for _,v in ipairs(items) do
                        if v.star then row.stars=row.stars+1 end
                        if v.note and v.note:find("%S") then row.notes=row.notes+1 end
                        if not self.onlyStars or v.star then row.time=math.max(row.time,v.time) end
                    end
                    if not self.onlyStars or row.stars>0 then
                        local name=title(row)
                        if names[name] then names[name].duplicate=true;row.duplicate=true end
                        names[name]=row
                        rows[#rows+1]=row
                        total=total+(self.onlyStars and row.stars or #items)
                    end
                end
            end
            table.sort(rows,function(a,c)
                if a.time==c.time then return a.Path<c.Path end
                return a.time>c.time
            end)
            left(b,N.bad and "摘录文件异常" or #rows.." 本书  ·  "..total..(self.onlyStars and " 条收藏" or " 条摘录"),58,330,17,730)
        end
        self.items=rows;self.pages=math.max(1,math.ceil(#rows/per))
        self.page=math.min(self.page,self.pages)
        text(b,self.onlyStars and "查看全部" or "只看收藏",1090,330,18,276)
        if #rows==0 then
            text(b,self.onlyStars and "暂无收藏" or "长按正文并拖动，松手后点「保存划线」",636,810,22,1120)
        end
        for i=0,per-1 do
            local row=rows[(self.page-1)*per+i+1]
            if not row then break end
            local y=start+i*stride
            if not self.folder then folderRow(b,row,y) else
                local v=row.v
                b:paintBorder(47,y,1178,height,3,BB.COLOR_BLACK,12)
                b:paintRect(47,y+10,10,height-20,BB.COLOR_BLACK)
                left(b,v.chapter~="" and v.chapter or "正文",87,y+32,16,696)
                local state=(v.star and "收藏  " or "")..(v.pin and "锁屏  " or "")
                text(b,state..os.date("%Y.%m.%d",v.time),988,y+32,14,410)
                left(b,v.text:gsub("%s+"," "),100,y+78,19,1070)
                local sub=v.note and v.note:find("%S") and "摘要  ·  "..v.note:gsub("%s+"," ") or "点按查看详情或写摘要"
                left(b,sub,100,y+122,15,980);text(b,"›",1160,y+120,21)
            end
        end
        text(b,"‹  上一页",200,1480,19);text(b,self.page.." / "..self.pages,636,1480,18)
        text(b,"下一页  ›",1072,1480,19)
    end
    function widget:gesture(g)
        local x,y=g.pos.x,g.pos.y
        local delta=0
        if g.ges=="swipe" then delta=g.direction=="west" and 1 or g.direction=="east" and -1 or 0
        elseif g.ges=="tap" then
            if y>=1420 then delta=x<424 and -1 or x>=848 and 1 or 0
            elseif y>=260 and y<start and x<320 and self.folder then self:back()
            elseif y>=260 and y<start and x>935 then self.onlyStars=not self.onlyStars;self.page=1
            elseif y>=start and x>=47 and x<=1225 and (y-start)%stride<height then
                local row=self.items[(self.page-1)*per+1+math.floor((y-start)/stride)]
                if self.folder then return row end
                if row then
                    self.parentPage,self.parentStars=self.page,self.onlyStars
                    self.folder=row.Path;self.page=1;self.items={}
                    return
                end
            end
        end
        self.page=math.max(1,math.min(self.pages,self.page+delta))
    end
    return widget
end
