-- Directories are opened one level at a time. Supports preset/custom mkdir,
-- direct long-press on files/folders/blank space, sibling-first move, rename,
-- cross-root media move, batch ops, and recycle bin purge.
return function(root,device,desk,controls,open,text)
    local UI=require("ui/uimanager")
    local lfs=require("libs/libkoreader-lfs")
    local BB=require("ffi/blitbuffer")
    local json=require("dkjson")
    local sync=dofile(root.."/sync41.lua")
    local ime=dofile(root.."/ime72.lua")
    local fm=require("ui/widget/container/inputcontainer"):new{
        covers_fullscreen=true,dimen=require("ui/geometry"):new{x=0,y=0,w=1272,h=1696}}
    local path,items,offset,mode,msg,dirty="",{},0,"","",false
    local books="/mnt/us/book"
    local docs="/mnt/us/documents"
    local media=dofile(root.."/media69.lua")(root,sync,"/mnt/us")
    local black,white,gray=BB.COLOR_BLACK,BB.COLOR_WHITE,BB.COLOR_GRAY
    local PRESETS={"漫画","文学","历史","哲学","科幻","小说","社科","技术","待读"}
    local function redraw() UI:setDirty(fm,"ui") end
    local function pill(b,x,y,w,h,str,size,active,dim)
        if active then
            b:paintRoundedRect(x,y,w,h,black,18)
        else
            b:paintBorder(x,y,w,h,2,dim and gray or black,18)
        end
        text(b,str,x+w/2,y+h/2,size or 18,w-20,active and white or dim and gray or black)
    end
    local function cmd(...)
        local a={"/bin/sh /mnt/us/KIOS/BookArt/run.sh"}
        for _,v in ipairs({...}) do a[#a+1]="'"..v:gsub("'","'\\''").."'" end
        local pipe=io.popen(table.concat(a," "),"r")
        if not pipe then return nil end
        local raw=pipe:read("*a");pipe:close()
        return json.decode(raw)
    end
    local function row(name,kind,p,id)
        items[#items+1]={name=name,kind=kind,Path=p,id=id}
    end
    local function listSubdirs(p)
        local dirs={}
        pcall(function()
            for name in lfs.dir(p) do
                local nextdir=p.."/"..name
                if not name:match("^%.") and not name:find("[\r\n]") and not name:lower():match("%.sdr$") and name~="dictionaries" and nextdir~=books.."/Downloads" and lfs.symlinkattributes(nextdir,"mode")=="directory" then
                    dirs[#dirs+1]={label=name,path=nextdir}
                end
            end
        end)
        table.sort(dirs,function(a,b) return a.label<b.label end)
        return dirs
    end
    local binOrigin,binOffset,binError="",0,false
    local function scan()
        items={}
        binError=false
        if mode=="bin" then
            local ok,list=pcall(cmd,"bin")
            if not ok or type(list)~="table" then binError=true;list={} end
            for _,r in ipairs(list) do
                if type(r)=="table" and type(r.Path)=="string" and type(r.ID)=="string" and r.ID:match("^item%-%d+$") then
                    row(r.Path:sub(9),"EPUB",r.Path,r.ID)
                else binError=true end
            end
            local listed=pcall(media.list,media,function(p,id)
                row(p:sub(9),(p:match("%.([^./]+)$") or "文件"):upper(),p,"media:"..id)
            end)
            if not listed then binError=true end
            if binError then msg="读取不完整，请退出后重试" end
            table.sort(items,function(a,b) return a.name<b.name end)
        elseif path=="" then
            row("电子书   /book","目录",books)
            row("Kindle 文档   /documents","目录",docs)
            row("回收站","回收站","")
        else
            local ok=pcall(function()
                for n in lfs.dir(path) do
                    if not n:match("^%.") and not n:find("[\r\n]") and n~="dictionaries" then
                        local p=path.."/"..n
                        local ext=(n:match("%.([^.]+)$") or ""):lower()
                        local attr=lfs.symlinkattributes(p,"mode")
                        if attr=="directory" and ext~="sdr" and (mode~="move" or p~=books.."/Downloads") then
                            row(n,"目录",p)
                        elseif attr=="file" and mode~="move" and (ext=="epub" or ext=="mobi" or ext=="azw3" or ext=="azw" or ext=="pdf" or ext=="cbz" or ext=="txt") then
                            row(n,ext:upper(),p)
                        end
                    end
                end
            end)
            if not ok then msg="无法访问此文件夹" end
            table.sort(items,function(a,b)
                if (a.kind=="目录")~=(b.kind=="目录") then return a.kind=="目录" end
                return a.name<b.name
            end)
        end
        offset=math.min(offset,math.max(0,math.floor((#items-1)/9)*9))
    end
    local selected,count,drag={},0,nil
    local function clear() selected,count,drag={},0,nil end
    local function key(r) return r.id or r.Path end
    local function available(r)
        return r and (r.id or (r.kind~="目录" and r.kind~="回收站"))
    end
    local function toggle(r,yes)
        if not available(r) then return end
        local k=key(r)
        if yes and not selected[k] then selected[k]=true;count=count+1
        elseif not yes and selected[k] then selected[k]=nil;count=count-1 end
    end
    local function load(to,m)
        clear();path=to;mode=m or "";offset=0;msg="";scan();redraw()
    end
    local function openBin()
        binOrigin,binOffset=path,offset
        load("","bin")
    end
    local function finish()
        clear();UI:close(fm);if dirty then desk:load();dirty=false end
        UI:setDirty(desk,"full")
    end
    function fm:show(startPath)
        clear();mode="";offset=0;msg=""
        if type(startPath)=="string" and startPath~="" and
           (startPath==books or startPath==docs or startPath:sub(1,#books+1)==books.."/" or startPath:sub(1,#docs+1)==docs.."/") and
           lfs.symlinkattributes(startPath,"mode")=="directory" then
            path=startPath
        else
            path=""
        end
        scan()
        UI:show(self,"full")
    end
    function fm:onBack()
        if count>0 then clear();msg="";redraw()
        elseif mode=="bin" then
            clear();path=binOrigin;mode="";offset=binOffset;msg="";scan();redraw()
        elseif path=="" then finish()
        else
            local parent=path:match("(.+)/")
            load(parent=="/mnt/us" and "" or parent)
        end
        return true
    end
    local function updateHistoryPath(oldPath,newPath)
        local hp="/mnt/us/koreader/history.lua"
        local f=io.open(hp,"rb")
        if not f then return end
        local raw=f:read("*a");f:close()
        if not raw or raw=="" then return end
        local qOld=sync.lua_quote and sync.lua_quote(oldPath) or ('"'..oldPath:gsub("\\","\\\\"):gsub('"','\\"')..'"')
        local qNew=sync.lua_quote and sync.lua_quote(newPath) or ('"'..newPath:gsub("\\","\\\\"):gsub('"','\\"')..'"')
        local updated=raw:gsub('(%["file"%]%s*=%s*)'..qOld:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])","%%%1"),"%1"..qNew:gsub("%%","%%%%"))
        if updated~=raw then
            local tmp=hp..".tmp."..os.time()
            local out=io.open(tmp,"wb")
            if out then
                local ok=out:write(updated)
                if out:close() and ok then os.rename(tmp,hp) else os.remove(tmp) end
            end
        end
    end
    local phoneManager
    function fm:remote(c)
        if not phoneManager then
            phoneManager=dofile(root.."/phone91.lua")(root,sync,controls,media,cmd,updateHistoryPath)
        end
        return phoneManager(c)
    end
    local function migrateBookMeta(oldPath,newPath)
        if controls.stats then controls.stats:move(oldPath,newPath) end
        local ok=true
        if controls.notes and not controls.notes:move(oldPath,newPath) then ok=false end
        for _,ext in ipairs({".marks",".pos"}) do
            local from=root.."/books/"..sync.book_id(oldPath)..ext
            if lfs.attributes(from) and not os.rename(from,root.."/books/"..sync.book_id(newPath)..ext) then ok=false end
        end
        pcall(updateHistoryPath,oldPath,newPath)
        return ok
    end
    function fm:archiveComic(r,folder)
        local src=r.Path
        local dst=folder.."/"..src:match("[^/]+$")
        if r.format=="EPUB" then
            if controls.notes.bad or controls.notes.data[dst] then return false end
            for _,ext in ipairs({".marks",".pos"}) do
                if lfs.symlinkattributes(root.."/books/"..sync.book_id(dst)..ext) then return false end
            end
        end
        local ok,note=media:move(src,folder,true)
        if ok then
            if r.format=="EPUB" then
                if not migrateBookMeta(src,dst) then note="请核对阅读记录" end
            else
                if controls.stats then controls.stats:move(src,dst) end
                pcall(updateHistoryPath,src,dst)
            end
        end
        return ok,note
    end
    local function askInput(title,initial,okText,onConfirm,hint,onCancel)
        ime.show({
            title=title,
            input=initial or "",
            ok_text=okText or "确定",
            hint=hint,
            on_confirm=onConfirm,
            on_cancel=onCancel,
        })
    end
    local function askMkdir(parentDir,onResult,onCancel)
        local existing={}
        for _,d in ipairs(listSubdirs(parentDir)) do existing[d.label]=true end
        local choices={}
        for _,n in ipairs(PRESETS) do if not existing[n] then choices[#choices+1]=n end end
        local popup=require("ui/widget/container/inputcontainer"):new{
            modal=true,covers_fullscreen=false,dimen=require("ui/geometry"):new{x=104,y=300,w=1064,h=1050}}
        local note=""
        local function close() UI:close(popup);if onCancel then onCancel() else redraw() end end
        local function tryCreate(name)
            if not name or not name:match("%S") then return end
            local ok,res=media:mkdir(parentDir,name)
            if ok then
                dirty=true
                UI:close(popup)
                if onResult then onResult(true,res) end
            else
                note=res or "创建失败"
                UI:setDirty(popup,"ui",popup.dimen)
            end
        end
        function popup:paintTo(b)
            b:paintRoundedRect(112,308,1048,1034,white,26)
            b:paintBorder(112,308,1048,1034,4,black,26)
            local function rule(y) b:paintRect(176,y,920,2,gray) end
            text(b,"新建文件夹",636,396,26)
            text(b,note~="" and note or ("位置  "..parentDir:sub(8)),636,474,17,900)
            rule(526)
            text(b,"一键常用分类（点按直接创建）",636,574,17,900)
            for idx=1,math.min(9,#choices) do
                local col=(idx-1)%3
                local r=math.floor((idx-1)/3)
                local px=168+col*318
                local py=622+r*114
                b:paintBorder(px,py,292,88,2,black,18)
                text(b,"+ "..choices[idx],px+146,py+44,20,270)
            end
            if #choices==0 then text(b,"常用分类均已存在，请点下方自定义名称",636,770,18,880) end
            b:paintRoundedRect(168,996,936,96,black,20)
            text(b,"自定义名称（拼音 / 英文输入）",636,1044,21,880,white)
            rule(1148)
            pill(b,416,1194,440,76,"取消",20,false,true)
        end
        function popup:onBack() close();return true end
        function popup:onGesture(g)
            if not g or g.ges~="tap" or not g.pos then return true end
            local x,y=g.pos.x,g.pos.y
            if x<112 or x>1160 or y<308 or y>=1148 then close()
            elseif y>=614 and y<966 then
                local col=math.floor((x-168)/318)
                local r=math.floor((y-622)/114)
                if col>=0 and col<=2 and r>=0 and r<=2 then
                    local name=choices[r*3+col+1]
                    if name then tryCreate(name) end
                end
            elseif y>=986 and y<1106 then
                UI:close(popup)
                askInput("新建文件夹","","创建",function(name)
                    if not name or not name:match("%S") then
                        if onCancel then onCancel() else redraw() end
                        return
                    end
                    local ok,res=media:mkdir(parentDir,name)
                    if ok then dirty=true end
                    if onResult then onResult(ok,res) end
                end)
            end
            return true
        end
        UI:show(popup,"ui",popup.dimen)
    end
    local function isManagedEpub(p)
        return p:sub(1,#books+1)==books.."/" or p:find("^/mnt/us/documents/Phone/")
    end
    local function one(chosen,op,destination)
        if chosen.id and chosen.id:match("^media:") then
            dirty=true
            if op=="purge" then return media:purge(chosen.id:sub(7)) end
            return media:restore(chosen.id:sub(7))
        end
        if chosen.id and op=="purge" then
            local result=cmd("purge",chosen.id)
            if result=="ok" then dirty=true;return true end
            return false,"彻底删除失败"
        end
        local useMedia=(not chosen.id) and (chosen.kind~="EPUB" or (op=="move" and not isManagedEpub(chosen.Path)))
        if useMedia then
            if op=="move" then
                local target=destination.."/"..chosen.name
                if chosen.kind=="EPUB" then
                    if controls.notes.bad then return false,"摘录文件异常" end
                    if controls.notes.data[target] then return false,"目标已有划线" end
                    for _,ext in ipairs({".marks",".pos"}) do
                        if lfs.attributes(root.."/books/"..sync.book_id(target)..ext) then
                            return false,"目标已有阅读记录"
                        end
                    end
                end
                local ok,note=media:move(chosen.Path,destination)
                if ok then
                    dirty=true
                    if chosen.kind~="EPUB" and controls.stats then controls.stats:move(chosen.Path,target) end
                    if chosen.kind=="EPUB" and not migrateBookMeta(chosen.Path,target) then
                        return true,"请核对阅读记录"
                    end
                end
                return ok,note
            end
            if op=="trash" then
                local ok,note=media:trash(chosen.Path)
                if ok then dirty=true end
                return ok,note
            end
            return false,"不支持的操作"
        end
        local target
        if op=="move" then
            target=destination.."/"..chosen.name
            if controls.notes.bad then return false,"摘录文件异常" end
            if controls.notes.data[target] then return false,"目标已有划线" end
            if target==chosen.Path then return false,"已在当前目录" end
            for _,ext in ipairs({".marks",".pos"}) do
                if lfs.attributes(root.."/books/"..sync.book_id(target)..ext) then
                    return false,"目标已有阅读记录"
                end
            end
        end
        local result=cmd(op,op=="restore" and chosen.id or chosen.Path,op=="move" and destination or nil)
        if result=="ok" or result=="metadata" then
            dirty=true
            if target then
                if not migrateBookMeta(chosen.Path,target) then result="metadata" end
            end
            return true,result=="metadata" and "请核对阅读记录" or nil
        end
        if op=="trash" and result=="source" and chosen.kind=="EPUB" then
            local ok,note=media:trash(chosen.Path)
            if ok then dirty=true end
            return ok,note
        end
        return false,({exists="同名已跳过",folder="目录不可用",source="不支持的位置",busy="正在整理",partial="请核对两目录"})[result] or "操作未完成"
    end
    local function renameFile(chosen,onDone)
        local stem=chosen.name:gsub("%.[^./]+$","")
        askInput("重命名文件",stem,"保存",function(newStem)
            if not newStem or not newStem:match("%S") then return end
            local ok,res=media:rename(chosen.Path,newStem)
            if ok then
                dirty=true
                if chosen.kind=="EPUB" then
                    migrateBookMeta(chosen.Path,res)
                elseif controls.stats then controls.stats:move(chosen.Path,res) end
                if onDone then onDone(true,"已重命名") end
            else
                if onDone then onDone(false,res or "重命名失败") end
            end
        end)
    end
    local function folderActions(r,opts)
        opts=opts or {}
        local fromDesk=opts.fromDesk==true
        local popup=require("ui/widget/container/inputcontainer"):new{
            modal=true,covers_fullscreen=false,dimen=require("ui/geometry"):new{x=104,y=380,w=1064,h=890}}
        local stage,note="actions",""
        local function update() UI:setDirty(popup,"ui",popup.dimen) end
        local function dismiss()
            UI:close(popup)
            if opts.onClose then opts.onClose() else redraw() end
        end
        function popup:paintTo(b)
            b:paintRoundedRect(112,388,1048,874,white,26)
            b:paintBorder(112,388,1048,874,4,black,26)
            local function rule(y) b:paintRect(176,y,920,2,gray) end
            text(b,"文件夹操作",636,474,26)
            text(b,note~="" and note or r.name,636,554,18,884)
            rule(610)
            if stage=="confirm" then
                text(b,"仅当目录为空时可删除",636,742,21)
                b:paintBorder(240,866,792,128,4,black,20)
                text(b,"长按确认删除",636,930,23)
            elseif fromDesk then
                text(b,"重命名文件夹",636,700,22);rule(780)
                text(b,"删除空文件夹",636,862,22);rule(942)
                text(b,"在文件管理中打开",636,1024,22)
            else
                text(b,"重命名文件夹",636,745,22)
                rule(860)
                text(b,"删除空文件夹",636,975,22)
            end
            rule(1110);pill(b,416,1150,440,76,"取消",20,false,true)
        end
        function popup:onBack()
            if stage=="confirm" then stage="actions";note="";update() else dismiss() end
            return true
        end
        function popup:onGesture(g)
            if not g or not g.pos then return true end
            local x,y=g.pos.x,g.pos.y
            if stage=="confirm" and g.ges=="hold" and x>=240 and x<=1032 and y>=840 and y<1090 then
                local ok,err=media:removeEmptyDir(r.Path)
                if ok then
                    dirty=true
                    UI:close(popup)
                    if fromDesk then
                        if opts.onDone then opts.onDone(true,"已删除文件夹") end
                    else
                        scan();msg="已删除文件夹";redraw()
                    end
                else stage="actions";note=err or "删除失败";update() end
                return true
            end
            if g.ges~="tap" then return true end
            if x<112 or x>1160 or y<388 or y>=1110 then dismiss()
            elseif stage=="actions" and y>610 then
                if fromDesk then
                    if y<780 then
                        UI:close(popup)
                        askInput("重命名文件夹",r.name,"保存",function(newName)
                            if not newName or not newName:match("%S") then return end
                            local ok,err=media:renameDir(r.Path,newName)
                            if ok then dirty=true end
                            if opts.onDone then opts.onDone(ok,ok and "已重命名文件夹" or (err or "重命名失败")) end
                        end,nil,opts.onClose)
                    elseif y<942 then
                        stage="confirm";note="";update()
                    else
                        UI:close(popup);fm:show(r.Path)
                    end
                elseif y<860 then
                    dismiss()
                    askInput("重命名文件夹",r.name,"保存",function(newName)
                        if not newName or not newName:match("%S") then return end
                        local ok,err=media:renameDir(r.Path,newName)
                        if ok then dirty=true;scan();msg="已重命名文件夹" else msg=err or "重命名失败" end
                        redraw()
                    end)
                else
                    stage="confirm";note="";update()
                end
            end
            return true
        end
        UI:show(popup,"ui",popup.dimen)
    end
    local function blankActions(dirPath,opts)
        opts=opts or {}
        if not dirPath or dirPath=="" or dirPath==books.."/Downloads" then return end
        local fromDesk=opts.fromDesk==true
        local popup=require("ui/widget/container/inputcontainer"):new{
            modal=true,covers_fullscreen=false,dimen=require("ui/geometry"):new{x=104,y=380,w=1064,h=890}}
        local function dismiss()
            UI:close(popup)
            if opts.onClose then opts.onClose() else redraw() end
        end
        function popup:paintTo(b)
            b:paintRoundedRect(112,388,1048,874,white,26)
            b:paintBorder(112,388,1048,874,4,black,26)
            local function rule(y) b:paintRect(176,y,920,2,gray) end
            text(b,"当前目录操作",636,474,26)
            text(b,dirPath:sub(8),636,554,18,884)
            rule(610)
            text(b,"+ 新建文件夹",636,700,22);rule(780)
            text(b,"刷新当前目录",636,862,22);rule(942)
            text(b,fromDesk and "在文件管理中打开" or "返回上一级",636,1024,22)
            rule(1110);pill(b,416,1150,440,76,"取消",20,false,true)
        end
        function popup:onBack() dismiss();return true end
        function popup:onGesture(g)
            if not g or g.ges~="tap" or not g.pos then return true end
            local x,y=g.pos.x,g.pos.y
            if x<112 or x>1160 or y<388 or y>=1110 then dismiss()
            elseif y>610 and y<780 then
                UI:close(popup)
                askMkdir(dirPath,function(ok,res)
                    if fromDesk then
                        if opts.onDone then opts.onDone(ok,ok and "已新建文件夹" or (res or "创建失败")) end
                    else
                        if ok then scan();msg="已新建文件夹" else msg=res or "创建失败" end
                        redraw()
                    end
                end,opts.onClose)
            elseif y>=780 and y<942 then
                UI:close(popup)
                if fromDesk then
                    if opts.onRefresh then opts.onRefresh() end
                else
                    scan();msg="已刷新";redraw()
                end
            elseif y>=942 then
                UI:close(popup)
                if fromDesk then
                    fm:show(dirPath)
                else
                    fm:onBack()
                end
            end
            return true
        end
        UI:show(popup,"ui",popup.dimen)
    end
    local function preferredMoveDir(batch,hasEpub,base)
        local p=batch[1] and batch[1].Path or ""
        local parent=p:match("^(.*)/[^/]+$")
        if not parent or parent==books.."/Downloads" then return base end
        if hasEpub and not (parent==books or parent:sub(1,#books+1)==books.."/") then return base end
        if not (parent==books or parent==docs or parent:sub(1,#books+1)==books.."/" or parent:sub(1,#docs+1)==docs.."/") then
            return base
        end
        if lfs.symlinkattributes(parent,"mode")~="directory" then return base end
        -- If parent is a leaf folder with no subdirs, step up one level so sibling folders are immediately visible.
        if parent~=books and parent~=docs and #listSubdirs(parent)==0 then
            local grand=parent:match("^(.*)/[^/]+$")
            if grand and (grand==books or grand==docs or grand:sub(1,#books+1)==books.."/" or grand:sub(1,#docs+1)==docs.."/") then
                return grand
            end
        end
        return parent
    end
    local function openActions(batch,opts)
        opts=opts or {}
        if #batch==0 then return end
        local inBin=opts.bin==true
        local quick=opts.quick==true
        local popup=require("ui/widget/container/inputcontainer"):new{
            modal=true,covers_fullscreen=false,dimen=require("ui/geometry"):new{x=104,y=310,w=1064,h=1060}}
        local hasEpub=false
        local base=docs
        for _,r in ipairs(batch) do
            if r.kind=="EPUB" then hasEpub=true;base=books
            elseif r.Path:find("^/mnt/us/book/") then base=books end
        end
        local startDir=inBin and base or preferredMoveDir(batch,hasEpub,base)
        local stage,dest,dirs,first,progress=opts.empty and "purge" or "actions",startDir,{},1,""
        local function update() UI:setDirty(popup,"ui",popup.dimen) end
        local function dismiss()
            UI:close(popup)
            if opts.onClose then opts.onClose() else redraw() end
        end
        local function folders(p)
            dest,dirs,first,stage=p,{},1,"move"
            if p=="" then
                dirs={{label="电子书   /book",path=books},{label="Kindle 文档   /documents",path=docs}}
                progress="";update();return
            end
            dirs=listSubdirs(p)
            progress=(lfs.symlinkattributes(p,"mode")=="directory") and "" or "目录不可用"
            update()
        end
        local function run(op)
            stage="busy"
            local done,failed,warning=0,0,""
            local function step()
                local r=batch[done+failed+1]
                if not r then
                    local summary=(op=="purge" and "已彻底删除 " or op=="restore" and "已还原 " or "完成 ")..done.." 本"..(failed>0 and "，跳过 "..failed.." 本" or "")..(warning~="" and " · "..warning or "")
                    if not quick then clear();scan();if not binError then msg=summary end end
                    UI:close(popup)
                    if opts.onDone then opts.onDone(done>0,summary) else redraw() end
                    return
                end
                progress="正在处理  "..(done+failed+1).." / "..#batch
                update()
                local ok,success,note=pcall(one,r,op,dest)
                if ok and success then done=done+1 else failed=failed+1 end
                if not ok then warning="请核对文件";dirty=true elseif note then warning=note end
                controls.activity()
                UI:scheduleIn(.04,step)
            end
            step()
        end
        function popup:paintTo(b)
            b:paintRoundedRect(112,318,1048,1044,white,26)
            b:paintBorder(112,318,1048,1044,4,black,26)
            local function rule(y) b:paintRect(176,y,920,2,gray) end
            text(b,opts.empty and "清空回收站" or stage=="move" and "移动到文件夹" or (#batch==1 and "书籍操作" or "已选 "..#batch.." 本"),636,412,26)
            local sub=stage=="move" and (progress~="" and progress or (dest=="" and "选择根目录" or dest:sub(8)))
                or (opts.empty and ("共 "..#batch.." 本 · 包含所有分页") or #batch==1 and batch[1].name or inBin and "回收站" or "当前文件夹")
            text(b,sub,636,496,18,884)
            rule(554)
            if stage=="busy" then text(b,progress,636,865,24);return end
            if stage=="move" then
                pill(b,162,584,210,64,"‹ 上一级",16)
                if dest~="" then pill(b,394,584,228,64,"+ 新建",16) end
                pill(b,666,584,200,64,"上一页",16,false,first<=1)
                pill(b,894,584,206,64,"下一页",16,false,first+3>#dirs)
                for n=0,2 do
                    local d=dirs[first+n]
                    if d then
                        b:paintBorder(176,706+n*120,920,92,2,gray,16)
                        text(b,d.label.."   ›",636,752+n*120,19,860)
                    end
                end
                if #dirs==0 then text(b,"没有子目录，可点上方「+ 新建」",636,866,18,880,gray) end
                rule(1062)
                if dest~="" then
                    b:paintRoundedRect(176,1080,920,88,black,18)
                    text(b,"移动到这里",636,1124,21,880,white)
                else
                    b:paintBorder(176,1080,920,88,2,gray,18)
                    text(b,"请先选择根目录",636,1124,21,880,gray)
                end
            elseif stage=="confirm" then
                text(b,"将所选书籍移至回收站？",636,760,22)
                b:paintBorder(222,908,828,164,4,black,20)
                text(b,"长按确认移至回收站",636,990,23)
            elseif stage=="purge" then
                text(b,"将永久删除 "..#batch.." 本书及随书旁注",636,712,21,912)
                text(b,"删除后无法恢复",636,806,18)
                b:paintBorder(222,908,828,164,4,black,20)
                text(b,opts.empty and "长按确认清空" or "长按确认彻底删除",636,990,23)
            elseif inBin then
                text(b,"还原到原位置",636,755,22)
                rule(884)
                text(b,"彻底删除",636,1005,22)
            elseif #batch==1 then
                if quick then
                    text(b,"打开阅读",636,635,22);rule(706)
                    text(b,"移动到文件夹",636,778,22);rule(850)
                    text(b,"重命名",636,922,22);rule(994)
                    text(b,"移至回收站",636,1066,22)
                else
                    text(b,"移动到文件夹",636,680,22);rule(780)
                    text(b,"重命名",636,860,22);rule(955)
                    text(b,"移至回收站",636,1045,22)
                end
            else
                text(b,"移动到文件夹",636,745,22)
                rule(874)
                text(b,"移至回收站",636,1005,22)
            end
            rule(1196);pill(b,416,1236,440,76,"取消",20,false,true)
        end
        function popup:onBack()
            if stage=="busy" then return true end
            if opts.empty or stage=="actions" then dismiss() else stage="actions";update() end
            return true
        end
        function popup:onGesture(g)
            if stage=="busy" or not g or not g.pos then return true end
            local x,y=g.pos.x,g.pos.y
            if (stage=="confirm" or stage=="purge") and g.ges=="hold" and x>=220 and x<=1052 and y>=890 and y<1120 then
                run(stage=="purge" and "purge" or "trash");return true
            end
            if g.ges~="tap" then return true end
            if x<112 or x>1160 or y<318 or y>=1196 then dismiss()
            elseif stage=="move" then
                if y>=556 and y<668 then
                    if x<382 then
                        if dest=="" then self:onBack()
                        elseif dest==books or dest==docs then
                            if not hasEpub then folders("") else self:onBack() end
                        else folders(dest:match("(.+)/")) end
                    elseif x<646 and dest~="" then
                        askMkdir(dest,function(ok,res)
                            if ok then folders(res)
                            else progress=res or "创建失败";update() end
                        end,update)
                    elseif x<884 then first=math.max(1,first-3);update()
                    elseif first+3<=#dirs then first=first+3;update() end
                elseif y>=684 and y<1056 then
                    local item=dirs[first+math.floor((y-684)/120)]
                    if item then folders(item.path) end
                elseif y>=1062 and dest~="" and progress=="" then run("move") end
            elseif stage=="actions" and y>554 then
                if inBin then
                    if y<884 then run("restore") else stage="purge";update() end
                elseif #batch==1 and quick then
                    if y<706 then
                        UI:close(popup)
                        if opts.onOpen then opts.onOpen(batch[1]) end
                    elseif y<850 then folders(startDir)
                    elseif y<994 then
                        UI:close(popup)
                        renameFile(batch[1],function(ok,summary)
                            if opts.onDone then opts.onDone(ok,summary) end
                        end)
                    else stage="confirm";update() end
                elseif #batch==1 then
                    if y<780 then folders(startDir)
                    elseif y<955 then
                        UI:close(popup)
                        renameFile(batch[1],function(ok,summary)
                            clear();scan();msg=summary or ""
                            redraw()
                        end)
                    else stage="confirm";update() end
                else
                    if y<874 then folders(startDir) else stage="confirm";update() end
                end
            end
            return true
        end
        UI:show(popup,"ui",popup.dimen)
    end
    local function emptyBin()
        if mode~="bin" or count>0 or binError or #items==0 then return end
        local snapshot={}
        for _,r in ipairs(items) do
            if not r.id then return end
            snapshot[#snapshot+1]=r
        end
        openActions(snapshot,{bin=true,empty=true})
    end
    local function actions()
        if count==0 then return end
        local batch={}
        for _,r in ipairs(items) do if selected[key(r)] then batch[#batch+1]=r end end
        openActions(batch,{bin=mode=="bin"})
    end
    function fm:quickActions(r,onDone,onOpen)
        if not r or not r.Path then return end
        local name=r.Path:match("([^/]+)$") or "书籍"
        local kind=r.format or (name:match("%.([^.]+)$") or "EPUB"):upper()
        openActions({{name=name,kind=kind,Path=r.Path}},{
            quick=true,
            onOpen=onOpen,
            onDone=function(changed,summary)
                if changed then dirty=false end
                if onDone then onDone(changed,summary) end
            end,
            onClose=function() UI:setDirty(desk,"ui") end,
        })
    end
    function fm:folderMenu(dirPath,onDone)
        if not dirPath or dirPath=="" then return end
        local name=dirPath:match("([^/]+)$") or dirPath
        folderActions({name=name,Path=dirPath,kind="目录"},{
            fromDesk=true,
            onDone=onDone,
            onClose=function() UI:setDirty(desk,"ui") end,
        })
    end
    function fm:blankMenu(dirPath,onDone,onRefresh)
        blankActions(dirPath,{
            fromDesk=true,
            onDone=onDone,
            onRefresh=onRefresh,
            onClose=function() UI:setDirty(desk,"ui") end,
        })
    end
    function fm:paintTo(b)
        b:fill(white);controls:bar(b,false)
        pill(b,52,110,204,88,count>0 and "取消选择" or "‹  返回",19)
        local showBin=count==0 and (mode~="bin" or (#items>0 and not binError))
        text(b,count>0 and "已选 "..count.." 本" or mode=="bin" and "回收站" or "文件管理",showBin and 522 or 636,154,25,showBin and 480 or 620)
        if showBin then
            pill(b,784,110,182,88,mode=="bin" and "清空" or "回收站",18)
        end
        pill(b,988,110,232,88,count>0 and "操作" or "图书馆",20,count>0)
        local canMkdir=(path~="" and mode~="bin" and path~=books.."/Downloads")
        local care=mode=="bin" and controls.care
        local hasSelectAll=(path~="" or mode=="bin")
        local subW=(canMkdir or care) and 662 or (hasSelectAll and 962 or 1168)
        b:paintBorder(52,232,subW,70,2,gray,18)
        local subText=msg~="" and msg or (mode=="bin" and ("共 "..#items.." 本 · "..(care and (care.trash and "满 7 天自动清理" or "仅手动清理") or "点书名还原，勾选可批量操作")) or path=="" and "本机存储 · 长按空白可新建" or path:sub(8))
        text(b,subText,52+subW/2,267,16,subW-36)
        if care then
            pill(b,734,232,276,70,"维护设置",16)
        elseif canMkdir then
            pill(b,734,232,276,70,"+ 新建文件夹",16)
        end
        if hasSelectAll then
            pill(b,1034,232,186,70,"全选",17)
        end
        -- Rounded list container card
        b:paintRoundedRect(52,332,1168,1070,white,24)
        b:paintBorder(52,332,1168,1070,2,black,24)
        for i=1,9 do
            local r=items[offset+i];if not r then break end
            local y=397+(i-1)*117
            if i>1 then b:paintRect(76,y-58,1120,1,gray) end
            if available(r) then
                if selected[key(r)] then
                    b:paintRoundedRect(76,y-28,56,56,black,12)
                    for j=0,10 do b:paintRect(86+j,y-2+j,5,5,white) end
                    for j=0,20 do b:paintRect(96+j,y+8-j,5,5,white) end
                else
                    b:paintBorder(76,y-28,56,56,3,black,12)
                end
            elseif r.kind=="回收站" then
                b:paintRect(94,y-30,20,6,black)
                b:paintRect(72,y-23,64,5,black)
                b:paintBorder(78,y-19,52,44,3,black,8)
                b:paintRect(92,y-9,3,24,black)
                b:paintRect(102,y-9,3,24,black)
                b:paintRect(112,y-9,3,24,black)
            elseif r.kind=="目录" then
                b:paintRoundedRect(74,y-26,30,14,black,5)
                b:paintRoundedRect(74,y-18,62,40,black,8)
                b:paintRect(82,y-12,46,2,white)
            end
            if mode=="bin" then
                text(b,r.name:match("[^/]+$") or r.name,162,y-21,19,848,black,"left")
                text(b,r.name:match("^(.*)/") or "",162,y+26,14,848,gray,"left")
            else
                text(b,r.name,162,y,20,848,black,"left")
            end
            b:paintBorder(1038,y-24,154,48,2,gray,14)
            text(b,r.kind=="目录" and "目录  ›" or r.kind,1115,y,16,140)
        end
        if #items==0 then
            text(b,mode=="bin" and (binError and "无法读取回收站" or "回收站为空") or "此处没有可显示的书籍",636,780,22)
            if canMkdir then text(b,"长按空白区域可新建文件夹",636,845,17,800,gray) end
        end
        local curPage=1+offset/9
        local totalPages=math.max(1,math.ceil(#items/9))
        pill(b,52,1440,256,76,"‹  上一页",18,false,curPage<=1)
        b:paintBorder(546,1446,180,64,2,gray,18)
        text(b,curPage.." / "..totalPages,636,1478,18,164)
        pill(b,964,1440,256,76,"下一页  ›",18,false,curPage>=totalPages)
    end
    local function at(y)
        if y>=340 and y<1393 then return offset+1+math.floor((y-340)/117) end
    end
    local fmPan={}
    local function fmSwipe(g)
        if controls.swipe then return controls:swipe(g,fmPan) end
        if g.ges=="pan_release" and fmPan.s then
            local s,e=fmPan.s,g.pos or fmPan.e
            fmPan.s,fmPan.e=nil,nil
            if s and e then
                local dx,dy=e.x-s.x,e.y-s.y
                if math.abs(dx)>=36 and math.abs(dx)>=math.abs(dy)*0.70 then return dx<0 and "west" or "east",s,e end
                if math.abs(dy)>=36 and math.abs(dy)>math.abs(dx) then return dy<0 and "north" or "south",s,e end
            end
            return nil
        elseif g.ges=="swipe" or g.ges=="multiswipe" then
            fmPan.s,fmPan.e=nil,nil
            local s,e=g.pos,g.end_pos
            if s and e then
                local dx,dy=e.x-s.x,e.y-s.y
                if math.abs(dx)>=36 and math.abs(dx)>=math.abs(dy)*0.70 then return dx<0 and "west" or "east",s,e end
                if math.abs(dy)>=36 and math.abs(dy)>math.abs(dx) then return dy<0 and "north" or "south",s,e end
                return nil
            end
            local d=g.direction or ""
            if d:find("west",1,true) then return "west",s,e end
            if d:find("east",1,true) then return "east",s,e end
            if d=="south" or d=="north" then return d,s,e end
        else
            fmPan.s,fmPan.e=nil,nil
        end
    end
    function fm:onGesture(g)
        if not g or not g.pos then return true end
        local x,y=g.pos.x,g.pos.y
        local tap,hold=g.ges=="tap",g.ges=="hold"
        if g.ges=="pan" or g.ges=="hold_pan" then
            local start=g.start_pos or (g.relative and {x=x-g.relative.x,y=y-g.relative.y})
            if not drag and start and start.x<150 and math.abs(y-start.y)>=30 and at(start.y) then
                local i=at(start.y)
                if available(items[i]) then drag={last=i,on=not selected[key(items[i])]} end
            end
            local i=at(y)
            if drag and i and x<245 and (not drag.begun or drag.last~=i) then
                fmPan.s,fmPan.e=nil,nil
                for j=math.min(i,drag.last),math.max(i,drag.last) do toggle(items[j],drag.on) end
                drag.last=i;drag.begun=true;msg="";redraw()
            elseif not drag and g.ges=="pan" then
                if not fmPan.s then fmPan.s=g.start_pos or g.pos end
                fmPan.e=g.pos
            end
            return true
        end
        if g.ges=="pan_release" and drag then drag=nil;fmPan.s,fmPan.e=nil,nil;return true end
        if g.ges~="hold" then drag=nil end
        local sdir,sp=fmSwipe(g)
        if (tap and y<82) or (sdir=="south" and (sp or g.pos).y<110) then controls:show()
        elseif tap and y<218 then
            if x<300 then self:onBack()
            elseif count==0 and x>=770 and x<974 then
                if mode=="bin" then emptyBin() else openBin() end
            elseif x>=980 then if count>0 then actions() else finish() end end
        elseif tap and y<340 then
            local canMkdir=(path~="" and mode~="bin" and path~=books.."/Downloads")
            if mode=="bin" and controls.care and x>=730 and x<1022 then
                controls.care:show()
            elseif canMkdir and x>=730 and x<1022 then
                askMkdir(path,function(ok,res)
                    if ok then scan();msg="已新建文件夹" else msg=res or "创建失败" end
                    redraw()
                end)
            elseif (path~="" or mode=="bin") and x>=1022 then
                local all=true
                for _,r in ipairs(items) do if available(r) and not selected[key(r)] then all=false end end
                for _,r in ipairs(items) do toggle(r,not all) end
                msg="";redraw()
            end
        elseif (tap and y>1394 and y<1530) or sdir=="west" or sdir=="east" then
            if (tap and x>850 or sdir=="west") and offset+9<#items then offset=offset+9
            elseif (tap and x<425 or sdir=="east") and offset>0 then offset=offset-9 end
            redraw()
        elseif at(y) and (tap or hold) then
            local r=items[at(y)]
            if not r then
                if hold and path~="" and mode~="bin" and path~=books.."/Downloads" then
                    blankActions(path)
                end
                return true
            end
            if hold then
                if available(r) then
                    if not selected[key(r)] then toggle(r,true) end
                    msg="";redraw();actions()
                elseif r.kind=="目录" and path~="" then
                    folderActions(r)
                end
            elseif mode=="bin" and count==0 and x>=165 then
                openActions({r},{bin=true})
            elseif available(r) and (x<165 or count>0) then
                toggle(r,not selected[key(r)]);msg="";redraw()
            elseif count>0 then msg="请先完成选择";redraw()
            elseif r.kind=="目录" then load(r.Path)
            elseif r.kind=="回收站" then openBin()
            else finish();desk:openFile(r.Path,r.kind) end
        end
        return true
    end
    return fm
end
