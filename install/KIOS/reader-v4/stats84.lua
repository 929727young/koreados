-- Local daily totals. Count only on transitions and gestures, with no timer.
return function(root,now)
    local json=require("dkjson")
    local sync=dofile(root.."/sync41.lua")
    local lfs=require("libs/libkoreader-lfs")
    local file=root.."/reading84.json"
    local S={days={},recent={},blocks={}}
    now=now or os.time
    local function key(t) return os.date("%Y-%m-%d",t) end
    local function validPath(p)
        return type(p)=="string" and (p:match("^/mnt/us/book/") or p:match("^/mnt/us/documents/"))
            and not p:find("/%.") and not p:find("[%c\\]") and not p:find("//",1,true)
            and (p:lower():match("%.epub$") or p:lower():match("%.mobi$"))
    end
    local function isComic(p)
        if type(p)~="string" then return false end
        local lo=p:lower()
        if lo:match("%.mobi$") or lo:match("%.cbz$") or lo:match("%.cbr$") or lo:match("%.cbt$") or lo:match("%.cb7$") then
            return true
        end
        return p:find("/漫画/",1,true)~=nil or lo:find("/manga/",1,true)~=nil or lo:find("/comics/",1,true)~=nil
    end
    local function validCount(x)
        return type(x)=="number" and x>=0 and x<1e9 and x==math.floor(x)
    end
    local f,_,code=io.open(file,"rb")
    if f then
        local data=f:read("*a");f:close()
        local ok=pcall(function()
            local obj,pos=json.decode(data)
            assert(type(obj)=="table" and type(obj.days)=="table" and type(obj.recent)=="table" and not data:sub(pos):find("%S"))
            for k,v in pairs(obj.days) do
                assert(k:match("^%d%d%d%d%-%d%d%-%d%d$") and validCount(v.seconds) and validCount(v.turns))
                for p,r in pairs(v.books or {}) do
                    assert(validPath(p) and validCount(r.seconds) and validCount(r.turns))
                end
            end
            for _,v in ipairs(obj.recent) do assert(validPath(v.Path) and type(v.Pct)=="number") end
            S.days=obj.days;S.recent=obj.recent
        end)
        S.bad=not ok
    elseif code and code~=2 then S.bad=true end
    local function day(k)
        S.days[k]=S.days[k] or {seconds=0,turns=0}
        return S.days[k]
    end
    local function record(k,seconds,turns)
        if seconds==0 and turns==0 then return end
        local v=day(k)
        v.seconds=v.seconds+seconds;v.turns=v.turns+turns
        local path=S.current.Path
        v.books=v.books or {}
        local r=v.books[path] or {seconds=0,turns=0}
        r.seconds=r.seconds+seconds;r.turns=r.turns+turns
        v.books[path]=r
    end
    local function save()
        if S.bad then return end
        local ok,wrote=pcall(function()
            return sync.atomic_write(file,json.encode{days=S.days,recent=S.recent})
        end)
        S.writeError=not (ok and wrote)
        return not S.writeError
    end
    local function settle(t)
        local from=S.start
        if not from or t<=from then return end
        local stop=math.min(from+180,t)
        local a,b=key(from),key(stop)
        local n=stop-from
        if a~=b then
            local d=os.date("*t",stop)
            local after=math.min(n,d.hour*3600+d.min*60+d.sec)
            record(b,after,0);n=n-after
        end
        record(a,n,0)
    end
    function S:begin(path,pct)
        if not validPath(path) then return end
        self.current={Path=path,Pct=pct}
        if not isComic(path) then
            for i=#self.recent,1,-1 do if self.recent[i].Path==path then table.remove(self.recent,i) end end
            table.insert(self.recent,1,self.current)
            while #self.recent>12 do table.remove(self.recent) end
        end
        self.blocks={};self.start=now();self.saved=self.start
    end
    function S:block(reason,blocked)
        if not self.current or (self.blocks[reason]==true)==blocked then return end
        local t=now()
        settle(t)
        self.blocks[reason]=blocked or nil
        self.start=not next(self.blocks) and t or nil
        if reason=="sleep" and blocked then save() end
    end
    function S:touch(turn,pct)
        if not self.current then return end
        local t=now()
        if pct then self.current.Pct=pct end
        if not self.start then return end
        settle(t);self.start=t
        if turn then
            record(key(t),0,1)
        end
        if t-self.saved>=120 then save();self.saved=t end
    end
    function S:finish(pct)
        if not self.current then return end
        if pct then self.current.Pct=pct end
        settle(now());self.current=nil;self.start=nil;self.blocks={}
        save()
    end
    function S:move(old,new)
        if old==new or not validPath(new) then return true end
        if self.bad then return false end
        local recent,days={},{}
        for _,v in ipairs(self.recent) do
            if v.Path==old then recent[#recent+1]=v;v.Path=new end
        end
        for _,v in pairs(self.days) do
            local r=v.books and v.books[old]
            if r then
                days[#days+1]={v.books,r,v.books[new]}
                local dest=v.books[new] or {seconds=0,turns=0}
                v.books[old]=nil
                v.books[new]={seconds=dest.seconds+r.seconds,turns=dest.turns+r.turns}
            end
        end
        if (#recent==0 and #days==0) or save() then return true end
        for _,r in ipairs(recent) do r.Path=old end
        for _,d in ipairs(days) do d[1][old],d[1][new]=d[2],d[3] end
        return false
    end
    function S:date()
        local t=now()
        local earliest=key(t-90*86400)
        for k in pairs(self.days) do
            if k<earliest and k>="1970-01-01" then earliest=k end
        end
        return key(t),earliest
    end
    function S:week()
        local result,total,peak={},0,1
        local d=os.date("*t",now());d.hour=12;d.min=0;d.sec=0;d.isdst=nil
        local noon=os.time(d)
        for i=1,7 do
            local t=noon-(7-i)*86400
            local v=self.days[key(t)] or {}
            local sec=v.seconds or 0
            result[i]={key=key(t),label=i==7 and "今天" or os.date("%m/%d",t),seconds=sec,turns=v.turns or 0}
            total=total+sec;peak=math.max(peak,sec)
        end
        return result,total,peak
    end
    function S:books(shelf)
        local rows,seen,map={},{},{}
        for _,r in ipairs(shelf) do map[r.Path]=r end
        local function add(r)
            if not isComic(r.Path) and not seen[r.Path] and #rows<5 then seen[r.Path]=true;rows[#rows+1]=r end
        end
        for _,v in ipairs(self.recent) do
            if #rows==5 then break end
            if not isComic(v.Path) then
                local row=map[v.Path]
                if row then
                    if (row.Pct or -1)<0 then row.Pct=v.Pct end
                    add(row)
                elseif lfs.symlinkattributes(v.Path,"mode")=="file" then
                    add{Path=v.Path,Pct=v.Pct}
                end
            end
        end
        for _,r in ipairs(shelf) do
            if #rows==5 then break end
            if (r.Rank or 0)>0 then add(r) end
        end
        return rows
    end
    return S
end
