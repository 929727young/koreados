-- Query the in-memory EPUB index. No background walker, stored query or network.
local C={}
local function fold(s)
    return (s:lower():gsub("　"," "):gsub("[%s%p]+",""))
end
-- Prefix each digit run by its significant length, keeping arbitrary identifiers exact.
local function natural(s)
    return (s:lower():gsub("%d+",function(d)
        local n=d:gsub("^0+","")
        if n=="" then n="0" end
        return "\1"..("%04d"):format(#n)..n
    end))
end
function C.less(a,b)
    local x,y=natural(a),natural(b)
    if x==y then return a<b end
    return x<y
end
function C.sort(rows)
    local keys={}
    for _,v in ipairs(rows) do keys[v]=natural(v.dir or v.Path) end
    table.sort(rows,function(a,b)
        if (a.dir~=nil)~=(b.dir~=nil) then return a.dir~=nil end
        if keys[a]==keys[b] then return (a.dir or a.Path)<(b.dir or b.Path) end
        return keys[a]<keys[b]
    end)
end
local function state(row)
    if (row.Pct or -1)>=100 then return 4 end
    if (row.Rank or 0)>0 or (row.Pct or -1)>=0 then return 2 end
    return 3
end
local function words(q)
    local parts={}
    for v in q:gsub("　"," "):gmatch("%S+") do
        local t=fold(v)
        if t~="" then parts[#parts+1]=t end
    end
    return parts
end
function C.new(text,title,redraw,edit)
    local B=require("ffi/blitbuffer")
    local black,white,gray=B.COLOR_BLACK,B.COLOR_WHITE,B.COLOR_GRAY
    local F={query="",filter=1,page=1,byTitle=false,results={}}
    local names={"全部","在读","未读","已读完"}
    local function update()
        F.results={};F.counts={0,0,0,0}
        local tokens=words(F.query)
        for _,v in ipairs(F.index) do
            local match=true
            for _,token in ipairs(tokens) do
                if not v.key:find(token,1,true) then match=false;break end
            end
            if match then
                local i=state(v.row)
                F.counts[1]=F.counts[1]+1;F.counts[i]=F.counts[i]+1
                if F.filter==1 or i==F.filter then F.results[#F.results+1]=v end
            end
        end
        if F.byTitle then
            table.sort(F.results,function(a,b)
                if a.sort==b.sort then return a.row.Path<b.row.Path end
                return a.sort<b.sort
            end)
        end
        F.pages=math.max(1,math.ceil(#F.results/8))
        F.page=math.min(F.page,F.pages)
    end
    function F:set(books)
        self.index={}
        for _,r in ipairs(books) do
            local name=title(r)
            local folder=r.Path:match("^/mnt/us/(.+)/[^/]+$") or ""
            self.index[#self.index+1]={row=r,name=name,folder=folder,
                key=fold(folder).." "..fold(name),sort=natural(fold(name))}
        end
        update()
    end
    function F:search(q)
        self.query=q:gsub("^%s+",""):gsub("%s+$","")
        self.page=1;update();redraw()
    end
    function F:ask()
        edit{title="搜索图书馆",hint="按书名或文件夹搜索，空格分隔多个关键词",input=self.query,
            ok_text="搜索",on_confirm=function(q) self:search(q or "") end}
    end
    local function btn(b,x,y,w,h,t,on,dim)
        if on then b:paintRoundedRect(x,y,w,h,black,18)
        else b:paintBorder(x,y,w,h,2,dim and gray or black,18) end
        text(b,t,x+w/2,y+h/2,17,w-20,on and white or dim and gray or black)
    end
    function F:paint(b)
        -- Unified rounded header controls
        btn(b,52,96,174,80,"‹  返回",false)
        b:paintRoundedRect(244,91,976,90,white,22)
        b:paintBorder(244,91,976,90,3,black,22)
        text(b,self.query=="" and "输入书名或文件夹" or self.query,684,136,19,796,self.query=="" and gray or black)
        if self.query~="" then
            b:paintBorder(1124,108,68,56,2,gray,14)
            text(b,"×",1158,136,24,60)
        end
        for i,name in ipairs(names) do
            btn(b,52+(i-1)*296,210,278,78,name.."  "..self.counts[i],i==self.filter)
        end
        b:paintBorder(52,316,280,62,2,gray,16)
        text(b,"EPUB  ·  "..#self.results.." 本",192,347,16,260)
        btn(b,894,316,326,62,self.byTitle and "按书名排序  ›" or "最近阅读优先  ›",false)

        -- Rounded results container card
        b:paintRoundedRect(52,398,1168,1016,white,24)
        b:paintBorder(52,398,1168,1016,2,gray,24)
        if #self.results==0 then
            text(b,"没有匹配的图书",636,802,24,1060)
            text(b,"试试其他关键词，或切换到「全部」",636,886,17,1060)
        end
        for i=1,8 do
            local v=self.results[(self.page-1)*8+i]
            if not v then break end
            local y=402+(i-1)*126
            local p=v.row.Pct or -1
            text(b,v.name,88,y+40,20,880,black,"left")
            text(b,v.folder,88,y+90,14,880,black,"left")
            local label=p<0 and names[state(v.row)] or (p>=100 and "已读完" or p.."%")
            text(b,label,1100,y+48,16,196)
            if p>=0 then
                b:paintRoundedRect(1018,y+82,164,8,gray,4)
                if p>0 then b:paintRoundedRect(1018,y+82,math.min(164,math.max(8,math.floor(1.64*p))),8,black,4) end
            end
            if i<8 and self.results[(self.page-1)*8+i+1] then b:paintRect(84,y+124,1104,1,gray) end
        end
        -- Unified 3-pill pager
        btn(b,52,1440,256,76,"‹  上一页",false,self.page<=1)
        b:paintBorder(546,1446,180,64,2,gray,18)
        text(b,self.page.." / "..self.pages,636,1478,18,164)
        btn(b,964,1440,256,76,"下一页  ›",false,self.page>=self.pages)
    end
    function F:gesture(g)
        local x,y=g.pos.x,g.pos.y
        local step=0
        if g.ges=="swipe" then
            if g.direction=="east" then step=-1 elseif g.direction=="west" then step=1 end
        elseif g.ges=="tap" then
            if y<202 then
                if x<230 then return "close"
                elseif x>=1076 and self.query~="" then self:search("")
                else self:ask() end
            elseif y<306 and x>=42 and x<1226 then
                self.filter=1+math.floor((x-42)/296);self.page=1;update();redraw()
            elseif y>=306 and y<402 and x>=820 then
                self.byTitle=not self.byTitle;self.page=1;update();redraw()
            elseif y>=402 and y<1410 then
                local v=self.results[(self.page-1)*8+math.floor((y-402)/126)+1]
                if v then return "open",v.row end
            elseif y>=1425 then step=x<330 and -1 or x>940 and 1 or 0 end
        elseif g.ges=="hold" and y>=402 and y<1410 then
            local v=self.results[(self.page-1)*8+math.floor((y-402)/126)+1]
            if v then return "manage",v.row end
        end
        if step~=0 and self.page+step>=1 and self.page+step<=self.pages then self.page=self.page+step;redraw() end
    end
    return F
end
-- Only offer an actual consecutive numbered volume, in this directory.
-- A duplicate next number is ambiguous, so leave the choice to the shelf.
function C.nextVolume(path,lfs)
    if not path:match("^/mnt/us/book/") and not path:match("^/mnt/us/documents/") then return end
    if path:find("/%.") or path:find("[%c\\]") or path:find("//",1,true) then return end
    local parent,name=path:match("^(.*)/([^/]+)$")
    local function parse(n)
        if n:match("^%.") or n:find("[%c\\]") then return end
        local stem=n:lower():match("^(.*)%.mobi$")
        if not stem then return end
        stem=stem:gsub("^koxmoe[-_]",""):gsub("^kmoe[-_]",""):gsub("^kox[-_]","")
        local a,num,b=stem:match("^(.-)(%d+)(%D*)$")
        if not a or #num>6 then return end
        if a=="" and (parent=="/mnt/us/documents" or parent=="/mnt/us/book" or parent:match("/Downloads$")) then return end
        return a,tonumber(num),b
    end
    local a,n,b=parse(name)
    if not a then return end
    local found
    for candidate in lfs.dir(parent) do
        local prefix,number,suffix=parse(candidate)
        if prefix==a and suffix==b and number==n+1 then
            local p=parent.."/"..candidate
            if lfs.symlinkattributes(p,"mode")=="file" then
                if found then return end
                found=p
            end
        end
    end
    return found
end
return C
