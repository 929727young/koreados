-- Same-volume moves, renames, folder management, and recycle bin for media & folders.
return function(root,sync,base)
    local lfs=require("libs/libkoreader-lfs")
    local bin=root.."/recycle69"
    local M={}
    local formats={mobi=true,azw=true,azw3=true,cbz=true,pdf=true,txt=true,epub=true}
    local function mode(p) return lfs.symlinkattributes(p,"mode") end
    local function cleanName(name)
        if type(name)~="string" then return nil end
        name=name:match("^%s*(.-)%s*$")
        if name=="" or name=="." or name==".." or #name>180 then return nil end
        if name:sub(1,1)=="." or name:lower():match("%.sdr$") then return nil end
        if name:find("[/\\:\r\n\t%z*?\"<>|]") then return nil end
        return name
    end
    local function inBase(p)
        if type(p)~="string" or p:sub(1,#base+1)~=base.."/" or p:find("[\r\n%z]") then return false end
        local rel=p:sub(#base+2)
        if not (rel=="book" or rel=="documents" or rel:match("^book/") or rel:match("^documents/")) then return false end
        if rel:match("/%.") or rel:find("//",1,true) or rel:lower():find("%.sdr/") or rel:lower():match("%.sdr$") then return false end
        return true
    end
    local function allowed(path)
        if not inBase(path) then return false end
        local relative=path:sub(#base+2)
        if not (relative:match("^book/") or relative:match("^documents/")) then return false end
        local parent=base
        for name in relative:gmatch("([^/]+)/") do
            parent=parent.."/"..name
            local kind=mode(parent)
            if kind and kind~="directory" then return false end
        end
        return formats[(path:match("%.([^./]+)$") or ""):lower()]
    end
    local function protectedDir(p)
        return p==base.."/book" or p==base.."/documents" or p==base.."/book/Downloads"
            or p==base.."/documents/Phone" or p==base.."/documents/dictionaries"
    end
    local function rmTree(p)
        local m=mode(p)
        if not m then return true end
        if m~="directory" then return os.remove(p)~=nil end
        for n in lfs.dir(p) do
            if n~="." and n~=".." then
                if not rmTree(p.."/"..n) then return false end
            end
        end
        return lfs.rmdir(p)~=nil
    end
    local function pair(src,dst,a,b)
        if mode(src)~="file" then return false,"源文件不可用" end
        if mode(dst) or mode(b) then return false,"同名文件已跳过" end
        local side=mode(a)
        if side and src:sub(1,#bin+1)~=bin.."/" then
            local prefix=src:match("^(.*)%.[^./]+$").."."
            for ext in pairs(formats) do
                local other=prefix..ext
                if other:lower()~=src:lower() and mode(other) then return false,"同名旁注可能共用" end
            end
        end
        if side and side~="directory" then return false,"旁注目录异常" end
        if not os.rename(src,dst) then return false,"移动失败" end
        if side and not os.rename(a,b) then
            if not mode(src) and os.rename(dst,src) then return false,"已回退移动" end
            return false,"请核对文件和旁注"
        end
        return true
    end
    local function side(p) return (p:gsub("%.[^./]+$",".sdr")) end
    -- The foreground manager moves koreados state in the same transaction.
    function M:relocate(src,dst)
        if not allowed(src) or not allowed(dst) or src==dst or
            src:match("%.[^./]+$")~=dst:match("%.[^./]+$") then return false,"位置不可用" end
        return pair(src,dst,side(src),side(dst))
    end
    function M:mkdir(parent,rawName)
        if not inBase(parent) or mode(parent)~="directory" then return false,"当前目录不可用" end
        if parent==base.."/book/Downloads" then return false,"暂不支持在此新建" end
        local name=cleanName(rawName)
        if not name then return false,"名称不合法，请避免特殊符号" end
        if parent==base.."/book" and name:lower()=="downloads" then return false,"保留目录名不可用" end
        local dst=parent.."/"..name
        if mode(dst) then return false,"同名文件夹已存在" end
        if not lfs.mkdir(dst) then return false,"创建文件夹失败" end
        return true,dst
    end
    function M:renameDir(dirPath,rawName)
        if not inBase(dirPath) or protectedDir(dirPath) or mode(dirPath)~="directory" then
            return false,"系统目录不支持重命名"
        end
        local parent=dirPath:match("(.+)/[^/]+$")
        if not parent or not inBase(parent) then return false,"目录位置异常" end
        local name=cleanName(rawName)
        if not name then return false,"名称不合法，请避免特殊符号" end
        if parent==base.."/book" and name:lower()=="downloads" then return false,"保留目录名不可用" end
        local dst=parent.."/"..name
        if dst==dirPath then return false,"名称未变化" end
        if mode(dst) then return false,"同名文件或文件夹已存在" end
        if not os.rename(dirPath,dst) then return false,"重命名失败" end
        return true,dst
    end
    function M:removeEmptyDir(dirPath)
        if not inBase(dirPath) or protectedDir(dirPath) or mode(dirPath)~="directory" then
            return false,"系统目录不支持删除"
        end
        local empty=true
        local ok=pcall(function()
            for n in lfs.dir(dirPath) do
                if n~="." and n~=".." then empty=false;break end
            end
        end)
        if not ok then return false,"无法读取目录" end
        if not empty then return false,"目录非空，请先移走内部文件" end
        if not lfs.rmdir(dirPath) then return false,"删除目录失败" end
        return true
    end
    function M:rename(p,rawStem)
        if not allowed(p) or mode(p)~="file" then return false,"文件不可用" end
        local dir,orig=p:match("^(.*)/([^/]+)$")
        local ext=orig and orig:match("(%.[^./]+)$")
        if not dir or not ext then return false,"文件名异常" end
        local stem=cleanName(rawStem)
        if not stem then return false,"名称不合法，请避免特殊符号" end
        -- Strip duplicate extension if the user typed it.
        if stem:lower():sub(-#ext)==ext:lower() and #stem>#ext then
            stem=stem:sub(1,#stem-#ext)
        end
        if not cleanName(stem) then return false,"名称不合法" end
        local to=dir.."/"..stem..ext
        if to==p then return false,"名称未变化" end
        if not allowed(to) then return false,"目标路径不可用" end
        local oldComic=root.."/books/"..sync.book_id(p)..".comic"
        local newComic=root.."/books/"..sync.book_id(to)..".comic"
        if mode(newComic) then return false,"目标已有阅读记录" end
        local ok,reason=pair(p,to,side(p),side(to))
        if not ok then return false,reason end
        if mode(oldComic)=="file" then os.rename(oldComic,newComic) end
        return true,to
    end
    function M:move(p,folder,importComic)
        local to=folder.."/"..p:match("[^/]+$")
        local external=importComic and p:match("^/mnt/us/Downloads/[^./][^/]*$") and not p:find("[%c\\]")
            and mode("/mnt/us/Downloads")=="directory" and folder:match("^/mnt/us/documents/漫画/[^/]+$")
        if not (allowed(p) or external) or not allowed(to) or mode(folder)~="directory" then return false,"位置不可用" end
        if p==to then return false,"已在当前目录" end
        local old=root.."/books/"..sync.book_id(p)..".comic"
        local new=root.."/books/"..sync.book_id(to)..".comic"
        if mode(new) then return false,"目标已有阅读记录" end
        local ok,reason=pair(p,to,side(p),side(to))
        if not ok then return false,reason end
        if mode(old)=="file" and not os.rename(old,new) then return true,"请核对漫画进度" end
        return true
    end
    function M:trash(p)
        if not allowed(p) or mode(p)~="file" then return false,"文件不可用" end
        if not mode(bin) then lfs.mkdir(bin) end
        if mode(bin)~="directory" then return false,"回收站不可用" end
        local id=sync.book_id(p)
        local dir=bin.."/"..id
        if mode(dir) or not lfs.mkdir(dir) then return false,"请先还原同名回收记录" end
        local f=io.open(dir.."/origin","wb")
        local written=f and f:write(p)
        local closed=f and f:close()
        local ok,reason=false,"回收记录写入失败"
        if written and closed then ok,reason=pair(p,dir.."/media",side(p),dir.."/side") end
        if not ok and not mode(dir.."/media") then os.remove(dir.."/origin");lfs.rmdir(dir) end
        return ok,reason
    end
    local function original(id)
        if not id:match("^%x+$") or mode(bin)~="directory" then return end
        local dir=bin.."/"..id
        if mode(dir)~="directory" or mode(dir.."/media")~="file" or mode(dir.."/origin")~="file" then return end
        local f=io.open(dir.."/origin","rb")
        if not f then return end
        local p=f:read(4097);f:close()
        if allowed(p) and #p<=4096 and sync.book_id(p)==id then return p end
    end
    function M:list(add)
        if mode(bin)~="directory" then return end
        for id in lfs.dir(bin) do
            local p=original(id)
            if p then add(p,id) end
        end
    end
    function M:restore(id)
        local p=original(id)
        if not p then return false,"回收记录异常" end
        local dir=bin.."/"..id
        local ok,reason=pair(dir.."/media",p,dir.."/side",side(p))
        if ok then os.remove(dir.."/origin");lfs.rmdir(dir) end
        return ok,reason
    end
    function M:purge(id)
        local p=original(id)
        if not p then return false,"回收记录异常" end
        local dir=bin.."/"..id
        -- Only remove this entry's files. Leave unrecognized data untouched.
        if not rmTree(dir.."/side") or not os.remove(dir.."/media") then return false,"彻底删除失败" end
        os.remove(dir.."/origin");lfs.rmdir(dir)
        local comic=root.."/books/"..id..".comic"
        if not mode(p) and mode(comic)=="file" then os.remove(comic) end
        return true
    end
    return M
end
