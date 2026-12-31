-- Keep all interchange data as JSON. Never evaluate files supplied by WebDAV.
return function(root,id,s,doc,sync)
    local json=require("dkjson")
    local dir=root.."/legado63"
    local prefix=dir.."/"..id
    local function read(path)
        local f=io.open(path,"rb")
        if not f then return nil end
        local v=f:read(4194305);f:close()
        if v and #v<=4194304 then return v end
    end
    local function write(path,v)
        local tmp=path..".lua-new"
        local f=io.open(tmp,"wb");if not f then return false end
        local ok=f:write(v)
        if not f:close() or not ok then os.remove(tmp);return false end
        return os.rename(tmp,path)
    end
    local function obj(data)
        if not data then return {} end
        local ok,a=pcall(json.decode,data)
        if ok and type(a)=="table" then return a end
        return {}
    end
    local function folder()
        local m=read(root.."/legado63.mode")
        return m=="legado" and "legado/bookProgress/" or m=="root" and "bookProgress/" or nil
    end
    local function clean(t)
        return type(t)=="string" and t:match("^%s*(.-)%s*$") or ""
    end
    local function norm(t)return (clean(t):gsub("%s+","")) end
    local entry,page
    local function save(focus)
        if not folder() then return false end
        if not entry then
            assert(sync.ensure_dir(dir))
            local props=doc:getDocumentProps() or {}
            local alias=obj(read(root.."/legado-map.json"))
            local map=alias[id] or alias[s.book] or {}
            local name=clean(map.name or props.title)
            local author=clean(map.author or props.authors)
            local toc={}
            for i,t in ipairs(s.toc) do toc[i]=clean(t.title) end
            local old=obj(read(prefix..".entry"))
            entry={Name=name,Author=author,Toc=toc,At=0}
            if old.Name==name and old.Author==author then entry.At=tonumber(old.At) or 0 end
            page=s.page;focus=true
        end
        local i=s:chapter()
        if page~=s.page or (entry.Index and entry.Index~=i-1) then
            entry.At=math.max(os.time()*1000,entry.At+1)
            page=s.page
        elseif not focus and entry.Index~=nil then return true end
        entry.Index=i-1;entry.Chapter=entry.Toc[i] or ""
        local data=json.encode(entry)
        if read(prefix..".entry")~=data then
            assert(write(prefix..".entry",data))
            assert(write(prefix..".dirty",tostring(entry.At)))
        end
        if focus then
            assert(write(dir.."/active",id))
            write(root.."/legado63.status",read(prefix..".status") or "ready")
        end
        return true
    end
    local function offer()
        local raw=read(prefix..".offer")
        local p=obj(raw)
        if not entry or not folder() or p.Folder~=folder() or type(p.Local)~="table" or type(p.Remote)~="table" then return end
        if p.Local.Name~=entry.Name or p.Local.Author~=entry.Author or p.Local.Index~=entry.Index or p.Local.At~=entry.At then return end
        return p,raw
    end
    local function choose(what)
        if not save(false) then return false end
        local p,raw=offer()
        if not p then return false end
        if what=="device" then
            if p.Remote.name~="" and (p.Jump==0 or p.Jump~=p.Remote.durChapterIndex+1) then return false end
            return write(prefix..".prefer",raw)
        end
        if what=="auto" and not p.Auto then return false end
        local n=p.Jump
        local target=s.toc[n]
        if type(n)~="number" or not target or not target.page or target.page<1 or target.page>s.count then return false end
        if p.Remote.name~=entry.Name or p.Remote.author~=entry.Author or norm(target.title)~=norm(p.Remote.durChapterTitle) then return false end
        for i,t in ipairs(s.toc) do if i~=n and norm(t.title)==norm(target.title) then return false end end
        if s:chapter()~=n then
            local before=doc:getXPointer()
            if not before or not write(prefix..".previous",before.."\n") then return false end
            doc:gotoPage(target.page)
            s.page=doc:getCurrentPage()
            if s:chapter()~=n then doc:gotoXPointer(before);s.page=doc:getCurrentPage();return false end
            s.mode="read";s.peek=nil
            save(false)
            s:save(false)
        end
        -- The accepted Android revision becomes the new shared baseline even
        -- if Kindle moves on before the next WebDAV session.
        p.Local=entry;p.Auto=false
        if not write(prefix..".base",json.encode(p)) then return false end
        if read(prefix..".offer")==raw then os.remove(prefix..".offer") end
        write(prefix..".status","matched");write(root.."/legado63.status","matched")
        return true
    end
    function s:legado(what)
        if self.quotePreview then return false end
        local ok,v=pcall(function()
            if what=="open" then
                if save(true) then return choose("auto") end
            elseif what=="save" then return save(false)
            elseif what=="focus" then return save(true)
            elseif what=="title" then
                local p=offer()
                if p then return clean(p.Remote.durChapterTitle) end
            else return choose(what) end
        end)
        if not ok then print("[legado] local metadata unavailable");return false end
        return v
    end
    s:legado("open")
end
