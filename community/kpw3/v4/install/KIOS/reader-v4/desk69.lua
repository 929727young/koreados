return function(device,open,controls,root)
    local UI=assert(package.loaded["kios/test-ui"])
    local BB=require("ffi/blitbuffer")
    local Text=require("ui/widget/textwidget")
    local Font=require("ui/font")
    local json=require("dkjson")
    local W,H=1272,1696
    local white,black,gray=BB.COLOR_WHITE,BB.COLOR_BLACK,BB.COLOR_GRAY
    local desk=require("ui/widget/container/inputcontainer"):new{
        covers_fullscreen=true,dimen=require("ui/geometry"):new{x=0,y=0,w=W,h=H}}
    controls.stats=dofile(root.."/stats84.lua")(root)
    local dashboard,find,calendar
    local jackets=dofile(root.."/covers91.lua")()
    local catalog=dofile(root.."/catalog90.lua")
    local books,rows,cache={}, {}, {}
    local loaded,tab,page,folder,notice=false,1,1,"",""
    local function text(b,t,x,y,size,max,color,align)
        local l=Text:new{text=t,face=Font:getFace("cfont",size),max_width=max or 1140,fgcolor=color or black}
        local d=l:getSize()
        local left=align=="left" and x or align=="right" and x-d.w or x-d.w/2
        l:paintTo(b,math.floor(left),math.floor(y-d.h/2))
        l:free()
    end
    local function pillBtn(b,x,y,w,h,str,size,active,dim)
        if active then
            b:paintRoundedRect(x,y,w,h,black,18)
        else
            b:paintBorder(x,y,w,h,2,dim and gray or black,18)
        end
        text(b,str,x+w/2,y+h/2,size or 17,w-18,active and white or dim and gray or black)
    end
    local function title(r) return r.Path:match("([^/]+)%.[^%.]+$") or "EPUB" end
    local function percent(r) return (r.Pct or -1)<0 and "未读" or r.Pct.."%" end
    local grid
    local function per() return grid.on and 6 or 9 end
    local function pages() return math.max(1,math.ceil(#rows/per())) end
    local care=dofile(root.."/maintenance91.lua")(root,dofile(root.."/sync41.lua"),UI,device,controls,desk,text)
    controls.care=care
    local files=dofile(root.."/files69.lua")(root,device,desk,controls,open,text)

    local comic,mobiThumb=dofile(root.."/comic69.lua")(root,device,controls,desk,text)
    controls.openBook=function(path,kind,target) return desk:openFile(path,kind,target) end
    local docs="/mnt/us/documents"
    local manga=docs.."/漫画"
    -- Only persist validated paths, never a transient navigation state.
    local lfs=require("libs/libkoreader-lfs")
    local pref=root.."/library81.txt"
    local function libraryLocation(t,p)

        if type(p)~="string" or p:find("[%c\\]") or p:find("//",1,true) then return end
        local absolute
        if t==2 and (p:sub(1,5)=="book/" or p:sub(1,10)=="documents/") and p:sub(-1)=="/" then
            absolute="/mnt/us/"..p:sub(1,-2)
        elseif t==4 and (p==docs or p:sub(1,#docs+1)==docs.."/") then absolute=p
        else return end
        local path="/mnt/us"
        for seg in absolute:sub(9):gmatch("[^/]+") do
            if seg:match("^%.") or seg:lower():match("%.sdr$") or seg=="dictionaries" then return end
            path=path.."/"..seg
            if lfs.symlinkattributes(path,"mode")~="directory" then return end
        end
        if absolute==path then return p end
    end
    local function preferred()
        local f=io.open(pref,"r")
        if f then
            local t=tonumber(f:read("*l"));local p=f:read("*l");f:close()
            if libraryLocation(t,p) then return t,p end
        end
        return 2,"book/"
    end
    local startTab,startFolder=preferred()
    local function setStart()
        if not libraryLocation(tab,folder) then return end
        local f=io.open(pref..".tmp","w")
        if f then
            local written=f:write(tab,"\n",folder,"\n")
            if f:close() and written and os.rename(pref..".tmp",pref) then
                startTab,startFolder=tab,folder;notice="";UI:setDirty(desk,"ui");return
            end
        end
        notice="未能保存起始页";UI:setDirty(desk,"ui")
    end
    local function comics()

        local lfs=require("libs/libkoreader-lfs")
        local out={}
        if folder=="" then folder=lfs.symlinkattributes(manga,"mode")=="directory" and manga or docs end
        local ok=pcall(function()
            for n in lfs.dir(folder) do
                if not n:match("^%.") and not n:find("[\r\n]") and n~="dictionaries" then
                    local path=folder.."/"..n
                    local ext=(n:match("%.([^.]+)$") or ""):lower()
                    local mode=lfs.symlinkattributes(path,"mode")
                    if mode=="directory" and ext~="sdr" then
                        out[#out+1]={dir=n,Path=path}
                    elseif mode=="file" and (ext=="mobi" or ext=="azw3" or ext=="azw" or ext=="pdf" or ext=="cbz" or ext=="epub") then
                        out[#out+1]={Path=path,format=ext:upper()}
                    end
                end
            end
        end)
        if not ok then notice="文件夹不可用" end
        catalog.sort(out)
        print("[comic] folder entries",#out)
        return out
    end
    function desk:openFile(path,kind,target)
        if kind=="EPUB" or kind=="AZW3" or kind=="AZW" or (kind=="MOBI" and target and target.text) then
            local row
            for _,b in ipairs(books) do if b.Path==path then row=b;break end end
            if not row then row={Path=path} end
            if target then row.target=target end
            UI:close(self);open(row);return
        end
        if kind=="MOBI" then
            notice="正在读取图片…";UI:setDirty(self,"ui");UI:forceRePaint()
            local ok,opened,why=pcall(comic,path,target)
            if ok and opened then notice="";return end
            if ok and not target then return self:openFile(path,"EPUB") end
            notice="非图片卷或文件异常，未打开"
            print("[comic] rejected");UI:setDirty(self,"ui");return
        end
        if path:find("[\r\n]") then return end
        local f=io.open("/var/tmp/pw6lab-reader.lock/book","w")
        if f then f:write(path,"\n");f:close();UI:quit(42) end
    end
    local function rebuild()
        if tab==1 then
            rows=controls.stats:books(books);page=1
            dashboard:set(rows)
            return
        end
        if tab==2 and not libraryLocation(2,folder) then folder="book/" end
        if tab==4 and folder~="" and not libraryLocation(4,folder) then folder="" end
        if tab==4 then rows=comics();page=math.min(page,pages());return end
        rows={}
        local dirs,byname={},{}
        for _,r in ipairs(books) do
            if tab==2 then
                local p=r.Path:sub(9)
                if p:sub(1,#folder)==folder then
                    local dir=p:sub(#folder+1):match("^([^/]+)/")
                    if not dir then rows[#rows+1]=r
                    else
                        if not byname[dir] then
                            local item={dir=dir,count=0,Cover=r.Cover}
                            byname[dir]=item; dirs[#dirs+1]=item
                        end
                        if not byname[dir].Cover then byname[dir].Cover=r.Cover end
                        byname[dir].count=byname[dir].count+1
                    end
                end
            end
        end
        if tab==2 then
            -- Also include real empty subdirectories so newly created folders appear immediately.
            local lfs=require("libs/libkoreader-lfs")
            local scanBase=folder=="" and "/mnt/us/book" or ("/mnt/us/"..folder:gsub("/$",""))
            if lfs.symlinkattributes(scanBase,"mode")=="directory" then
                pcall(function()
                    for n in lfs.dir(scanBase) do
                        local p=scanBase.."/"..n
                        local ext=(n:match("%.([^.]+)$") or ""):lower()
                        if not n:match("^%.") and not n:find("[\r\n]") and ({mobi=true,azw=true,azw3=true,pdf=true,cbz=true})[ext]
                            and lfs.symlinkattributes(p,"mode")=="file" then
                            rows[#rows+1]={Path=p,format=ext:upper()}
                        end
                        if not n:match("^%.") and not n:find("[\r\n]") and not n:lower():match("%.sdr$")
                           and n~="dictionaries"
                           and lfs.symlinkattributes(p,"mode")=="directory" then
                            if not byname[n] then
                                local item={dir=n,count=0,Cover=nil}
                                byname[n]=item;dirs[#dirs+1]=item
                            end
                        end
                    end
                end)
            end
            catalog.sort(dirs)
            catalog.sort(rows)
            for _,r in ipairs(rows) do dirs[#dirs+1]=r end
            rows=dirs
        end
        page=math.min(page,pages())
    end
    function desk:load(raw)
        local fallback=false
        local ok,list=pcall(function()
            if not raw then
                local f=assert(io.popen("/bin/sh /mnt/us/KIOS/BookArt/run.sh shelf","r"))
                raw=f:read("*a"); f:close()
            end
            assert(raw:match("^%s*%["))
            local data=assert(json.decode(raw))
            for i,r in ipairs(data) do
                assert(type(r.Path)=="string" and not r.Path:find("[\r\n%z]") and not r.Path:find("/../",1,true))
                assert((r.Path:match("^/mnt/us/book/") or r.Path:match("^/mnt/us/documents/")) and r.Path:lower():match("%.epub$"))
                r.order=i
            end
            table.sort(data,function(a,b)
                local x,y=a.Rank or 0,b.Rank or 0
                if x==y then return a.order<b.order end
                return x>0 and (y==0 or x<y)
            end)
            return data
        end)
        if not ok then
            print("[compat] shelf failed",list)
            fallback=true
            ok,list=pcall(dofile(root.."/compat.lua").scan,lfs)
        end
        if ok then
            books=list; loaded=true; notice=fallback and "本地书架 · 简易模式" or ""
            jackets:set(books)
            if find then find:set(books) end
        else print("[desk] shelf",list); notice="读取失败，请刷新" end
        rebuild()
    end
    local home
    function desk:returned(path,pct,warning)
        find=nil;calendar=nil
        home.active=true;home:reset();tab,page,folder=1,1,""
        if not loaded then self:load() end
        for i,r in ipairs(books) do
            if r.Path==path then
                r.Pct=pct;r.Rank=1
                table.remove(books,i); table.insert(books,1,r)
                break
            end
        end
        if tab==1 then page=1 end
        notice=warning or ""
        rebuild()
    end
    function desk:failed()
        if not loaded then self:load() end
        notice="无法打开此书"
    end
    function desk:comicReturned()
        calendar=nil
        if home.active then rebuild() end
    end
    local function thumb(r,hero)
        local path=r.Cover or ""
        if not (path:match("^/mnt/us/KIOS/BookArt/%x+%.jpg$") or path:match("^/mnt/us/KIOS/BookArt/%x+%.png$")) then return end
        local key=(hero and "big" or "small")..path
        if cache[key]==nil then
            local ok,img=pcall(function()
                local render=require("ui/renderimage")
                local raw=assert(render:renderImageFile(path,false))
                local w,h=raw:getWidth(),raw:getHeight()
                local scale=hero and math.min(386/w,516/h) or math.min(234/w,312/h)
                return render:scaleBlitBuffer(raw,w*scale,h*scale)
            end)
            cache[key]=ok and img or false
        end
        return cache[key]
    end
    grid=dofile(root.."/library69.lua")(root,controls,text,title,percent,thumb,mobiThumb)
    dashboard=dofile(root.."/dashboard84.lua")(controls.stats,controls.notes,text,title,function(r,big)
        local key="slide"..(big and "big" or "small")..r.Path
        if r.format=="MOBI" then
            if cache[key]==nil then
                local ok,img=pcall(function()
                    local raw=mobiThumb(r.Path)
                    if not raw then return end
                    local w,h=raw:getWidth(),raw:getHeight()
                    local scale=big and math.min(386/w,516/h) or math.min(222/w,314/h)
                    return require("ui/renderimage"):scaleBlitBuffer(raw,w*scale,h*scale)
                end)
                cache[key]=ok and img or false
            end
            return cache[key]
        end
        return thumb(r,big)
    end)
    local function clear()
        jackets:clear()
        grid:reset()
        for _,v in pairs(cache) do if v then v:free() end end
        cache={}
    end
    controls.releaseShelf=clear
    -- MTK consumes the flag at the next refresh. Keep existing dirty rectangles.
    local function slide(left)
        if device.screen_saver_mode or controls.transferBusy or controls.endTransfer
            or (device.kiosMemory and device.kiosMemory.low) then return end
        local screen=device.screen
        if screen and screen.setSwipeDirection and screen.setSwipeAnimations
            and device.canDoSwipeAnimation and device:canDoSwipeAnimation() then
            screen:setSwipeDirection(left)
            screen:setSwipeAnimations(true)
        end
    end
    function desk:region(top,bottom)
        UI:setDirty(self,"ui",require("ui/geometry"):new{x=0,y=top,w=W,h=bottom-top})
    end
    local function redraw() UI:setDirty(desk,"ui") end
    function desk:stop() care:stop() end
    home=dofile(root.."/home68.lua")(desk,controls,open,text,title,root,jackets)
    local function navigate(active)
        local changed=home.active~=active
        find=nil;calendar=nil
        home.active=active;home:reset();clear()
        if not active then startTab,startFolder=preferred() end
        tab,page,folder,notice=active and 1 or startTab,1,active and "" or startFolder,""
        rebuild()
        if changed then desk:region(72,H) else redraw() end
    end
    function desk:afterBrowser() os.remove(root.."/browser-return70") end
    function desk:paintTo(b)
        if controls.wakePainted then controls.wakePainted() end
        b:fill(white)
        care:request()
        controls:bar(b,false)
        if find then find:paint(b);home:nav(b);return end
        if calendar then calendar:paint(b);home:nav(b);return end
        if home.active then
            if home:detailOpen() then home:paint(b);home:nav(b);return end
            home:tabs(b)
        else
            pillBtn(b,52,82,180,62,"搜索",17,true)
            pillBtn(b,258,82,156,62,grid.on and "列表" or "封面",17)
            pillBtn(b,436,82,160,62,"刷新",17)
            pillBtn(b,662,82,558,62,"文件管理",18)

            b:paintBorder(52,172,1168,94,3,black,22)
            for i,t in ipairs({"文件夹 · 文字","漫画 · 图片"}) do
                local x=62+(i-1)*576
                local on=tab==i*2
                if on then b:paintRoundedRect(x,182,572,74,black,16) end
                text(b,t,x+286,219,21,540,on and white or black)
            end
        end
        if home.active then
            if home.notes then home:paint(b) else dashboard:paint(b,notice) end
            home:nav(b);return
        end
        local chosen=tab==startTab and folder==startFolder
        local pin=chosen and "已是起始页" or "设为起始页"
        if tab==2 then
            local top=folder=="book/" or folder=="documents/"
            local dest=folder=="book/" and "切到文档" or "切到书库"
            pillBtn(b,52,302,232,72,top and dest or "‹  上一级",17)
            b:paintBorder(304,302,600,72,2,gray,18)
            text(b,notice~="" and notice or ("/"..folder:gsub("/$","")),604,338,17,564)
            pillBtn(b,924,302,296,72,pin,17,chosen)
        elseif tab==4 then
            local caption=folder==docs and "文档" or "‹  "..(folder:match("([^/]+)$") or "返回")
            pillBtn(b,52,304,470,70,caption,16)
            pillBtn(b,550,304,670,70,pin,16,chosen)
            if notice~="" then text(b,notice,636,390,14,1100) end
        else
            b:paintBorder(52,298,1168,72,2,gray,18)
            text(b,notice~="" and notice or ("共 "..#rows.." 项  ·  长按书籍可管理"),636,334,17,1100)
        end
        if not grid.on and not (tab==4 and notice~="") then
            b:paintRoundedRect(52,384,1168,1040,white,24)
            b:paintBorder(52,384,1168,1040,2,black,24)
        end
        if #rows==0 then
            if tab==4 then
                text(b,"尚未找到下载的漫画",636,767,24)
                text(b,"将 MOBI 漫画放入 documents，或切换到文字文件夹",636,876,17,1140,gray)
            else text(b,"暂无书籍",636,802,25) end
        end
        for i=0,per()-1 do
            local r=rows[(page-1)*per()+i+1]
            if not r then break end
            if grid.on then grid:paint(b,r,i)
            else
                local y=438+i*116
                if i>0 then b:paintRect(76,y-58,1120,1,gray) end
                if r.dir then
                    b:paintRoundedRect(74,y-24,30,13,black,5)
                    b:paintRoundedRect(74,y-16,60,38,black,8)
                    b:paintRect(82,y-10,44,2,white)
                else
                    b:paintBorder(82,y-27,42,54,3,black,8)
                    b:paintRect(91,y-25,2,50,gray)
                end
                text(b,r.dir or title(r),162,y,21,848,black,"left")
                b:paintBorder(1038,y-24,156,48,2,gray,14)
                text(b,r.dir and (r.count and r.count.." 本  ›" or "文件夹  ›") or r.format or percent(r),1116,y,16,144)
            end
        end
        local totalPages=pages()
        pillBtn(b,52,1440,256,76,"‹  上一页",18,false,page<=1)
        b:paintBorder(546,1446,180,64,2,gray,18)
        text(b,page.." / "..totalPages,636,1478,18,164)
        pillBtn(b,964,1440,256,76,"下一页  ›",18,false,page>=totalPages)
        home:nav(b)
    end
    local function switch(n)
        if n<1 or n>pages() or n==page then return end
        local forward=n>page
        page=n; clear(); slide(forward); desk:region(376,1536)
    end
    local function openEntry(r)
        if not r then return end
        if r.dir then folder=tab==4 and r.Path or folder..r.dir.."/";notice="";page=1;clear();rebuild();desk:region(290,1544)
        elseif r.format then desk:openFile(r.Path,r.format,r.format=="MOBI" and (tab==4 and {images=true} or tab==2 and {text=true}) or nil)
        else
            notice=""
            UI:close(desk)
            open(r)
        end
    end
    local function itemAt(x,y)
        local col=math.min(3,1+math.floor(x/424))
        if y<380 or y>=1425 then return nil end
        local index=grid.on and (col+3*math.floor((y-380)/523)) or (1+math.floor((y-380)/116))
        return rows[(page-1)*per()+index]
    end
    local function currentDir()
        if tab==2 then
            return folder=="" and "/mnt/us/book" or ("/mnt/us/"..folder:gsub("/$",""))
        elseif tab==4 then
            return (folder=="") and docs or folder
        end
        return "/mnt/us/book"
    end
    function desk:onBack()
        if find or calendar then find=nil;calendar=nil;redraw()
        elseif home.active then home:back()
        elseif tab==4 and folder~=docs then
            folder=folder:match("(.+)/") or docs;notice="";page=1;clear();rebuild();desk:region(290,1544)
        elseif tab==2 and folder~="" then
            if folder=="book/" or folder=="documents/" then return true end
            folder=folder:gsub("[^/]+/$","");notice="";page=1;clear();rebuild();desk:region(290,1544)
        else controls:show() end
        return true
    end
    local deskPan={}
    local function normSwipe(g)
        if controls.swipe then return controls:swipe(g,deskPan) end
        if g.ges=="pan" then
            if not deskPan.s then deskPan.s=g.start_pos or g.pos end
            deskPan.e=g.pos
            return nil
        end
        local s,e
        if g.ges=="pan_release" then
            if not deskPan.s then return nil end
            s,e=deskPan.s,g.pos or deskPan.e
            deskPan.s,deskPan.e=nil,nil
        elseif g.ges=="swipe" or g.ges=="multiswipe" then
            deskPan.s,deskPan.e=nil,nil
            s,e=g.pos,g.end_pos
        else
            deskPan.s,deskPan.e=nil,nil
            return nil
        end
        if s and e then
            local dx,dy=e.x-s.x,e.y-s.y
            local ax,ay=math.abs(dx),math.abs(dy)
            if ax>=36 and ax>=ay*0.70 then return dx<0 and "west" or "east",s,e end
            if ay>=36 and ay>ax then return dy<0 and "north" or "south",s,e end
            return nil
        end
        local d=g.direction or ""
        if d:find("west",1,true) then return "west",s,e end
        if d:find("east",1,true) then return "east",s,e end
        if d=="south" or d=="north" then return d,s,e end
    end
    function desk:onGesture(g)
        if not g or not g.pos then return false end
        local sdir,sp,ep=normSwipe(g)
        if g.ges=="pan" then return true end
        if sdir then
            g={ges="swipe",pos=sp or g.pos,end_pos=ep or g.end_pos,direction=sdir}
        elseif g.ges=="pan_release" or g.ges=="multiswipe" then
            return true
        end
        local x,y=g.pos.x,g.pos.y
        local col=math.min(3,1+math.floor(x/424))
        if controls:powerGesture(g) then return true
        elseif g.ges=="swipe" and y<126 and g.direction=="south" then controls:show()
        elseif g.ges=="tap" and y>=1545 then navigate(x<636)
        elseif (find or calendar) and g.ges=="tap" and y<74 then controls:show()
        elseif find then
            local action,r=find:gesture(g)
            if action=="close" then find=nil;desk:region(72,1544)
            elseif action=="open" then openEntry(r)
            elseif action=="manage" then
                files:quickActions(r,function(changed,summary)
                    if changed then clear();self:load() end
                    if summary and summary~="" then notice=summary end
                    redraw()
                end,function() openEntry(r) end)
            end
        elseif calendar then
            local action,r=calendar:gesture(g)
            if action=="close" then calendar=nil;desk:region(72,1544)
            elseif action=="open" then openEntry(r) end
        elseif home.active and home:detailOpen() then home:gesture(g,books)
        elseif home.active and g.ges=="tap" and y<260 then
            if y<74 then controls:show()
            else
                local changed=(x>=636)~=(home.notes==true)
                if x<636 or home.notes then home:reset() end
                home.notes=x>=636
                if changed then desk:region(80,1544) else redraw() end
            end
        elseif home.active and home.notes then home:gesture(g,books)
        elseif home.active then
            local previous=dashboard.index
            local action,r=dashboard:gesture(g)
            if action=="library" then navigate(false)
            elseif action=="calendar" then
                calendar=dofile(root.."/calendar90.lua")(controls.stats,books,text,title,redraw,r)
                desk:region(72,1544)
            elseif action=="switch" then
                if g.ges=="swipe" then slide(g.direction=="west")
                else slide(dashboard.index>previous) end
                notice=""
                UI:setDirty(desk,"ui",require("ui/geometry"):new{x=0,y=260,w=1272,h=770})
            elseif action=="book" then
                if g.ges=="hold" then
                    files:quickActions(r,function(changed,summary)
                        if changed then clear();self:load() end
                        notice=summary or "";redraw()
                    end,function() openEntry(r) end)
                else openEntry(r) end
            end
        elseif g.ges=="hold" then
            local r=itemAt(x,y)
            if r and not r.dir and r.Path then
                files:quickActions(r,function(changed,summary)
                    if changed then clear();self:load() end
                    if summary and summary~="" then notice=summary end
                    redraw()
                end,function() openEntry(r) end)
            elseif r and r.dir and not home.active then
                local dirFull=tab==4 and r.Path or ("/mnt/us/"..folder..r.dir)
                files:folderMenu(dirFull,function(changed,summary)
                    if changed then clear();self:load() end
                    if summary and summary~="" then notice=summary end
                    redraw()
                end)
            elseif not r and not home.active and y>=380 and y<1425 and (tab==2 or (tab==4)) then
                files:blankMenu(currentDir(),function(changed,summary)
                    if changed then clear();self:load() end
                    if summary and summary~="" then notice=summary end
                    redraw()
                end,function() clear();self:load();redraw() end)
            end
        elseif g.ges=="swipe" then
            if g.direction=="west" then switch(page+1) elseif g.direction=="east" then switch(page-1) end
        elseif g.ges=="tap" then
            if not home.active and y<160 then
                if y<74 then controls:show()

                elseif x>=650 then files:show(currentDir())
                elseif x>=425 then clear();self:load();redraw()
                elseif x>=246 then
                    local first=(page-1)*per()
                    grid:toggle();page=1+math.floor(first/per());clear();redraw()
                elseif x>=34 then
                    find=catalog.new(text,title,redraw,function(options)
                        local ime=package.loaded["pw6/ime72"] or dofile(root.."/ime72.lua")
                        ime.show(options)
                    end)
                    find:set(books);desk:region(72,1544)
                end
            elseif not home.active and y<290 then
                local previous=tab
                tab,page,folder,notice=(x<636 and 2 or 4),1,"",""
                if tab==2 then folder=startTab==2 and libraryLocation(2,startFolder) or "book/" end
                clear();rebuild()
                if previous~=tab then desk:region(160,1544) else redraw() end
            elseif not home.active and y<380 then
                if tab==2 and x>=914 then setStart()
                elseif tab==2 and x<=290 then
                    if folder=="book/" or folder=="documents/" then
                        folder=folder=="book/" and "documents/" or "book/";page=1;notice="";clear();rebuild();redraw()
                    else self:onBack() end
                elseif tab==4 and x<525 and folder~=docs then self:onBack()
                elseif tab==4 and x>=550 then setStart() end
            elseif y>=1425 then
                if col~=2 then switch(page+col-2) end
            else
                openEntry(itemAt(x,y))
            end
        end
        return true
    end
    function desk:onNetworkConnected() controls:onNetworkConnected() end
    function desk:onNetworkDisconnected() controls:onNetworkDisconnected() end
    function desk:onCharging() controls:onCharging() end
    function desk:onNotCharging() controls:onNotCharging() end
    function desk:onSuspend() care:stop();controls:onSuspend() end
    function desk:onResume() controls:onResume();if not controls.resumePaint then UI:setDirty(self,"full") end end
    return desk
end
