return function(root,desk,text,files)
    local UI=require("ui/uimanager")
    local BB=require("ffi/blitbuffer")
    local lfs=require("libs/libkoreader-lfs")
    local link="https://kxx.moe/m/"
    local mark=root.."/back-to-comics69"
    local D={inbox="@incoming"}
    local docs="/mnt/us/documents"
    function D:consume()
        local f=io.open(mark,"r")
        if not f then return false end
        local t=tonumber(f:read("*l"));f:close();os.remove(mark)
        return t and math.abs(os.time()-t)<86400 and t
    end
    local manga=docs.."/漫画"
    local function safe(n)
        return n and #n>0 and #n<=180 and not n:match("^%.") and not n:match("[%. ]$")
            and not n:find('[%c/\\:*?"<>|]') and not n:lower():match("%.sdr$")
    end
    local sites={kmoe=true,kox=true,koxmoe=true,["mox.moe"]=true,["kox.moe"]=true,["kxx.moe"]=true,["kmoe.moe"]=true}
    local function series(n)
        local tag,title=n:match("^%[([^%]]+)%]%[([^%]]+)%]")
        if not tag then tag,title=n:match("^([%w.]+)[-_](.-)[-_][Vv][Oo][Ll][_. %-]*%d") end
        if not tag or not sites[tag:lower()] then return end
        title=title:match("^%s*(.-)%s*$")
        if safe(title) then return title end
    end
    function D:scan()
        local out={}
        local function folder(base,via,archived)
            if lfs.symlinkattributes(base,"mode")~="directory" then return end
            for n in lfs.dir(base) do
                local p=base.."/"..n
                local kind=(n:match("%.([^.]+)$") or ""):upper()
                if not n:find("[\r\n]") and not n:match("^%.") and
                    (kind=="MOBI" or kind=="EPUB" or kind=="AZW3" or kind=="CBZ" or kind=="PDF" or kind=="AZW")
                    and lfs.symlinkattributes(p,"mode")=="file" then
                    out[#out+1]={Path=p,format=kind,via=via.." · "..kind,time=lfs.attributes(p,"modification") or 0,archived=archived,series=series(n)}
                end
            end
        end
        for _,loc in ipairs({{docs,"文档"},{docs.."/Phone","手机"},{docs.."/Downloads","下载"},{docs.."/漫画","漫画"},{"/mnt/us/Downloads","下载"},{"/mnt/us/book/Downloads","手机"}}) do
            pcall(folder,loc[1],loc[2])
        end
        local function children(parent,via,isSeries)
            if lfs.symlinkattributes(parent,"mode")~="directory" then return end
            for n in lfs.dir(parent) do
                if safe(n) and (isSeries or n:lower():match("^items%d+$")) then
                    pcall(folder,parent.."/"..n,via,isSeries)
                end
            end
        end
        pcall(children,docs.."/Downloads","下载",false)
        pcall(children,manga,"漫画",true)
        table.sort(out,function(a,b) if a.time==b.time then return a.Path<b.Path end;return a.time>b.time end)
        return out
    end
    -- Move complete, identifiable volumes only. Reuse the existing series
    -- directory even when the publisher changes the filename prefix.
    function D:organize(since)
        local list=self:scan()
        local aliases={}
        for _,r in ipairs(list) do
            if r.archived and r.series then
                local key=r.series:lower()
                local path=r.Path:match("(.+)/")
                if aliases[key]~=nil and aliases[key]~=path then aliases[key]=false else aliases[key]=path end
            end
        end
        local function directory(p)
            local mode=lfs.symlinkattributes(p,"mode")
            return mode=="directory" or (not mode and lfs.mkdir(p))
        end
        local function archive(r)
            local key=r.series:lower()
            if aliases[key]==false or (lfs.attributes(r.Path,"size") or 0)<=0 then return false end
            local dest=aliases[key] or manga.."/"..r.series
            if not directory(manga) or not directory(dest) then return false end
            local ok,msg=files:archiveComic(r,dest)
            if ok then aliases[key]=dest end
            return ok,msg
        end
        local moved,kept,warn=0,0,0
        for _,r in ipairs(list) do
            if not r.archived and r.series and (not since or r.time>=since-2) then
                local success,ok,msg=pcall(archive,r)
                if success and ok then moved=moved+1;if msg then warn=warn+1 end
                else kept=kept+1 end
            end
        end
        if warn>0 then return "已归档 "..moved.." 卷，请核对 "..warn.." 条进度" end
        if kept>0 then return "已归档 "..moved.." 卷，重名或异常 "..kept.." 卷未移动" end
        if moved==0 then return "暂无可整理的 KoXmoe 卷" end
        return "已归档 "..moved.." 卷至 文档 / 漫画 / 系列名"
    end
    local qr
    function D:show(receive,inbox)
        local popup=require("ui/widget/container/inputcontainer"):new{modal=true,covers_fullscreen=false,
            dimen=require("ui/geometry"):new{x=76,y=206,w=1120,h=1280}}
        if not qr then
            local ok,valid,data=pcall(function() return require("ffi/qrencode").qrcode(link) end)
            qr=ok and valid and data or nil
        end
        function popup:paintTo(b)
            b:paintRect(76,206,1120,1280,BB.COLOR_WHITE)
            b:paintBorder(83,213,1106,1266,4,BB.COLOR_BLACK,22)
            text(b,"KoXmoe 漫画",636,303,28)
            text(b,"手机扫码访问网站，下载后点「手机传入」",636,399,17,1020)
            if qr then
                local unit=math.floor(356/#qr)
                local center=math.floor(unit*#qr/2)
                for x,col in ipairs(qr) do for y,val in ipairs(col) do
                    if val>0 then b:paintRect(636-center+(x-1)*unit,630-center+(y-1)*unit,unit,unit,BB.COLOR_BLACK) end
                end end
            end
            text(b,link,636,864,18)
            for i,label in ipairs({"Kindle 浏览器","手机传入"}) do
                local l=155+(i-1)*504
                b:paintBorder(l,945,456,119,3,BB.COLOR_BLACK,18)
                text(b,label,l+228,1004,20,416)
            end
            text(b,"下载完成后按系列收纳至 documents / 漫画，重名保留原件",636,1131,17,1010)
            b:paintRect(166,1196,940,2,BB.COLOR_GRAY)
            text(b,"查看下载  ›",636,1261,21)
            text(b,"取消",636,1390,19)
        end
        function popup:onBack() UI:close(self);UI:setDirty(desk,"ui");return true end
        function popup:onGesture(g)
            if not g or g.ges~="tap" or not g.pos then return true end
            local x,y=g.pos.x,g.pos.y
            if x<83 or x>1189 or y<213 or y>=1330 then return self:onBack() end
            if y>=945 and y<=1064 then
                if x>=155 and x<=611 then
                    local f=io.open(mark,"w");if f then f:write(os.time());f:close() end
                    UI:close(self);UI:quit(45)
                elseif x>=659 and x<=1115 then self:onBack();receive() end
            elseif y>=1196 then self:onBack();inbox() end
            return true
        end
        UI:show(popup,"ui",popup.dimen)
    end
    return D
end
