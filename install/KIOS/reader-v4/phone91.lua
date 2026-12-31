-- Only called from the active transfer screen. Paths are relative to /mnt/us.
-- Validate independently of the HTTP service before using reader-owned state.
return function(root,sync,controls,media,cmd,updateHistory)
    local fs=require("libs/libkoreader-lfs")
    local attr=fs.symlinkattributes
    local function mode(p) return attr(p,"mode") end
    local allowed={epub=true,mobi=true,azw=true,azw3=true,cbz=true,pdf=true}
    local fixed={book=true,documents=true,["book/downloads"]=true,["documents/phone"]=true,["documents/downloads"]=true}
    local function name(n)
        return type(n)=="string" and #n>0 and #n<=210 and not n:match("^[%.%s]") and
            not n:match("[%.%s]$") and not n:find('[%c/\\:*?"<>|]') and
            not n:lower():match("%.sdr$") and n:lower()~="dictionaries"
    end
    local function resolve(p,dir,missing)
        if type(p)~="string" or #p>3000 or p:find("//",1,true) or p:sub(-1)=="/" then return end
        local first=p:match("^([^/]+)")
        if first~="book" and first~="documents" then return end
        if not dir then
            local ext=p:lower():match("%.([^./]+)$")
            if not allowed[ext] and not (first=="book" and ext=="txt") then return end
        end
        local v="/mnt/us"
        for part in p:gmatch("[^/]+") do
            if not name(part) then return end
            v=v.."/"..part
            if dir or #v<#p+8 then
                local kind=mode(v)
                if kind~="directory" and not (missing and not kind) then return end
            end
        end
        if v=="/mnt/us/"..p then return v end
    end
    local function contents()
        local items={}
        local function add(p,id)
            if type(p)=="string" and p:sub(1,8)=="/mnt/us/" and resolve(p:sub(9),false,true)==p then
                items[#items+1]={Path=p:sub(9),ID=id}
            end
        end
        media:list(function(p,id) add(p,"media:"..id) end)
        local ok,legacy=pcall(cmd,"bin")
        if ok and type(legacy)=="table" then
            for _,v in ipairs(legacy) do
                if type(v)=="table" and type(v.ID)=="string" and v.ID:match("^item%-%d+$") then add(v.Path,v.ID) end
            end
        end
        table.sort(items,function(a,b)return a.Path<b.Path end)
        return items,not ok or type(legacy)~="table"
    end
    local function restore(c)
        local path=resolve(c.Path,false)
        if not path or mode(path) or mode(sync.sdr_dir(path)) then return false,"原位置不可用或已有同名文件" end
        for _,item in ipairs(contents()) do
            if item.ID==c.ID and item.Path==c.Path then
                if c.ID:match("^media:%x+$") then return media:restore(c.ID:sub(7)) end
                -- The shelf executable receives only a checked internal bin ID.
                if c.ID:match("^item%-%d+$") then
                    local result=cmd("restore",c.ID)
                    if result=="ok" or result=="metadata" then return true end
                end
            end
        end
        return false,"还原失败，请核对回收站和原文件夹"
    end
    local function sidecar(old,new)
        local path=sync.sdr_meta_path(new)
        if mode(path)~="file" then return true end
        if (attr(path,"size") or math.huge)>2097152 then return false end
        local f=io.open(path,"rb")
        if not f then return false end
        local raw=f:read("*a");f:close()
        if not raw then return false end
        local quoted=sync.lua_quote(old):gsub("(%W)","%%%1")
        local updated=raw:gsub('(%["doc_path"%]%s*=%s*)'..quoted,function(prefix)
            return prefix..sync.lua_quote(new)
        end)
        return updated==raw or sync.atomic_write(path,updated)
    end
    local function reserved(p)
        if mode(root.."/recycle69/"..sync.book_id(p)) then return true end
        local bin="/mnt/us/book/.pw-trash"
        if mode(bin)~="directory" or not p:lower():match("%.epub$") then return false end
        for n in fs.dir(bin) do
            if n:match("^item%-%d+$") and mode(bin.."/"..n)=="directory" then
                local path=bin.."/"..n.."/original.txt"
                if mode(path)=="file" then
                    local f=io.open(path,"rb")
                    if f then
                        local original=f:read(4097);f:close()
                        if original and original:lower()==p:lower() then return true end
                    end
                end
            end
        end
        return false
    end
    local function relocate(src,dst)
        if not dst or dst==src then return false,"请选择其他位置或名称" end
        local notes,stats=controls.notes,controls.stats
        if not notes or not stats or notes.bad or stats.bad then return false,"请先检查阅读记录" end
        if mode(dst) or mode(sync.sdr_dir(dst)) then return false,"目标已有同名书或旁注" end
        if notes.data[dst] then return false,"目标已有划线，请换个名称" end
        local old,new=sync.book_id(src),sync.book_id(dst)
        if old==new or reserved(dst) then return false,"请先核对同名回收记录" end
        local files={}
        local base=root.."/books/"
        if mode(root.."/books") and mode(root.."/books")~="directory" then return false,"记录目录异常" end
        for _,ext in ipairs({".marks",".pos",".comic"}) do
            local from,to=base..old..ext,base..new..ext
            if mode(to) then return false,"目标已有阅读进度" end
            if mode(from) then
                if mode(from)~="file" then return false,"原阅读记录异常" end
                files[#files+1]={from,to}
            end
        end
        local ok,err=media:relocate(src,dst)
        if not ok then return false,err end
        local moved,changed=0,false
        local function undo()
            local good=true
            if changed and not notes:move(dst,src) then good=false end
            for i=moved,1,-1 do
                if mode(files[i][1]) or not os.rename(files[i][2],files[i][1]) then good=false end
            end
            if not media:relocate(dst,src) then good=false end
            return false,good and "阅读记录保存失败，已撤销操作" or "部分回退失败，请核对两处文件及阅读记录"
        end
        for i,pair in ipairs(files) do
            if mode(pair[2]) or not os.rename(pair[1],pair[2]) then return undo() end
            moved=i
        end
        if notes.data[src] then
            if not notes:move(src,dst) then return undo() end
            changed=true
        end
        if not stats:move(src,dst) then return undo() end
        local hist=pcall(updateHistory,src,dst)
        local valid,updated=pcall(sidecar,src,dst)
        if not hist or not valid or not updated then return true,"已完成，请核对 KOReader 历史或旁注" end
        return true
    end
    local function empty(p)
        for f in fs.dir(p) do if f~="." and f~=".." then return false end end
        return true
    end
    return function(c)
        if controls.syncBusy and controls:syncBusy() then return false,"正在同步，请稍后重试" end
        local op,n=c.Op,c.Name
        if op=="bin" then
            local list,incomplete=contents()
            return true,incomplete and "部分回收记录读取失败，请在 Kindle 核对" or "",list
        end
        if op=="restore" then return restore(c) end
        if op=="reserve" then
            local path=resolve(c.Path,false)
            if not path or mode(path) or mode(sync.sdr_dir(path)) then return false,"同名书籍或旁注已存在，请先改名" end
            if reserved(path) then return false,"请先还原回收站里的同名书，或换个文件名" end
            local notes=controls.notes
            if not notes or notes.bad or notes.data[path] then return false,"原位置有摘录或记录异常，请换个文件名" end
            local base=root.."/books/"..sync.book_id(path)
            for _,ext in ipairs({".pos",".marks",".comic"}) do
                if mode(base..ext) then return false,"同名书籍已有阅读进度，请换个文件名" end
            end
            return true
        end
        local folder=op=="mkdir" or op=="renameDir" or op=="rmdir"
        local p=resolve(c.Path,folder)
        if not p or mode(p)~=(folder and "directory" or "file") then return false,"位置不可用" end
        if op~="mkdir" and (attr(p,"modification")~=c.Time or not folder and attr(p,"size")~=c.Size) then
            return false,"文件已有变化，请刷新"
        end
        if op=="rename" or op=="renameDir" or op=="mkdir" then
            if not name(n) or #n>180 then return false,"请缩短名称并移除特殊字符" end
        end
        if folder then
            if op=="mkdir" then
                local ok,err=media:mkdir(p,n)
                if ok then return true end
                return false,err
            end
            if fixed[c.Path:lower()] then return false,"保留文件夹" end
            if not empty(p) then return false,"请先移出文件夹里的内容" end
            local bin,incomplete=contents()
            if incomplete then return false,"无法核对回收站，请稍后再试" end
            local prefix=c.Path:lower().."/"
            for _,item in ipairs(bin) do
                if item.Path:lower():sub(1,#prefix)==prefix then return false,"请先还原这个文件夹里的回收记录" end
            end
            if op=="rmdir" then return media:removeEmptyDir(p) end
            local ok,err=media:renameDir(p,n)
            if ok then return true end
            return false,err
        end
        if op=="trash" then return media:trash(p) end
        if op=="rename" then
            local ext=p:match("%.[^./]+$")
            if n:sub(-#ext):lower()==ext:lower() then n=n:sub(1,-#ext-1) end
            if not name(n) then return false,"名称无效" end
            return relocate(p,resolve(c.Path:match("^(.+)/").."/"..n..ext,false))
        end
        if op=="move" and resolve(c.To,true) then
            return relocate(p,resolve(c.To.."/"..p:match("[^/]+$"),false))
        end
        return false,"不支持的操作"
    end
end
