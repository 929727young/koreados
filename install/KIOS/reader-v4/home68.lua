return function(desk,controls,open,text,title,root,jackets)
    local UI=require("ui/uimanager")
    local BB=require("ffi/blitbuffer")
    local N=controls.notes
    local home={active=true}
    local card=dofile(root.."/excerpts68.lua")(N,text,title,jackets)
    local path,index,star,msg=nil,1,false,""
    local full,part
    local list={}
    local black,white,gray=BB.COLOR_BLACK,BB.COLOR_WHITE,BB.COLOR_GRAY
    local function refresh() UI:setDirty(desk,"ui") end
    local function pill(b,x,y,w,h,str,size,active,dim)
        if active then
            b:paintRoundedRect(x,y,w,h,black,18)
        else
            b:paintBorder(x,y,w,h,2,dim and gray or black,18)
        end
        text(b,str,x+w/2,y+h/2,size or 18,w-20,active and white or dim and gray or black)
    end
    function home:reset(keep)
        if not keep then self.notes=false;card:reset() end
        full=nil
        path,index,star,msg=nil,1,false,""
    end
    function home:detailOpen() return path~=nil end
    function home:back()
        if full then full=nil elseif path then self:reset(true) elseif not card:back() then self:reset() end
        refresh()
    end
    function home:tabs(b)
        b:paintRect(80,224,1112,2,gray)
        for i,t in ipairs({"首页","摘录整理"}) do
            local cx=i==1 and 346 or 926
            local selected=(i==2)==(self.notes==true)
            text(b,t,cx,161,selected and 20 or 18,460)
            if selected then b:paintRect(cx-57,220,114,6,black) end
        end
    end
    function home:nav(b)
        b:paintRect(0,1545,1272,2,gray)
        b:paintRect(635,1594,2,46,gray)
        for i,t in ipairs({"主页","图书馆"}) do
            local selected=(i==1)==(self.active==true)
            local cx=i==1 and 338 or 934
            if selected then b:paintRect(cx-53,1545,106,5,black) end
            text(b,t,cx,1617,selected and 19 or 17,450)
        end
    end
    local function pager(b,i,n)
        pill(b,52,1440,256,76,"‹  上一页",18,false,i<=1)
        b:paintBorder(546,1446,180,64,2,gray,18)
        text(b,i.." / "..n,636,1478,18,164)
        pill(b,964,1440,256,76,"下一页  ›",18,false,i>=n)
    end
    local function detail(b)
        local all=N.data[path] or {}
        list={}
        for _,v in ipairs(all) do if not star or v.star then list[#list+1]=v end end
        index=math.min(index,math.max(1,#list))
        pill(b,52,110,186,74,"‹  摘录",19)
        jackets:paint(b,path,310,147,74,106)
        text(b,title{Path=path},662,147,22,556)
        pill(b,992,110,228,74,star and "查看全部" or "只看收藏",17,star)
        local v=list[index]
        if not v then
            b:paintRoundedRect(52,232,1168,996,white,24)
            b:paintBorder(52,232,1168,996,2,gray,24)
            text(b,"暂无收藏",636,720,24)
            return
        end
        -- Quote rounded card
        b:paintRoundedRect(52,232,1168,644,white,24)
        b:paintBorder(52,232,1168,644,2,black,24)
        text(b,v.chapter~="" and v.chapter or "正文",636,300,21,1060)
        b:paintBorder(356,348,560,52,2,gray,16)
        text(b,os.date("%Y.%m.%d",v.time).."   ·   点摘录查看全文",636,374,15,528)
        for i,t in ipairs(N:wrap(v.text,23,6)) do text(b,t,636,416+i*64,21,1090) end

        -- Personal note rounded card
        b:paintRoundedRect(52,898,1168,348,white,24)
        b:paintBorder(52,898,1168,348,2,gray,24)
        b:paintBorder(546,920,180,48,2,black,14)
        text(b,"我的摘要",636,944,16,160)
        local noteText=v.note and v.note~="" and v.note or "点这里写摘要"
        local noteColor=(v.note and v.note~="") and black or gray
        for i,t in ipairs(N:wrap(noteText,26,3)) do text(b,t,636,974+i*60,19,1090,noteColor) end
        if msg~="" then text(b,msg,636,1212,15,1040) end

        -- 4 unified rounded action pills (preserving exact 318px column hit zones)
        local actions={
            {label="回到原文",active=true},
            {label=v.star and "取消收藏" or "收藏",active=v.star==true},
            {label=v.pin and "移出锁屏" or "设为锁屏",active=v.pin==true},
            {label="长按删除",active=false},
        }
        for i,a in ipairs(actions) do
            pill(b,52+(i-1)*298,1282,274,84,a.label,18,a.active)
        end
        pager(b,index,#list)
    end
    function home:paint(b)
        if full then
            pill(b,52,110,236,72,"‹  返回摘录",18)
            jackets:paint(b,path,358,146,70,100)
            text(b,title{Path=path},802,146,22,740)
            b:paintRoundedRect(52,220,1168,1194,white,24)
            b:paintBorder(52,220,1168,1194,2,gray,24)
            for j=1,17 do
                local t=full[(part-1)*17+j]
                if t then text(b,t,636,228+j*66,20,1090) end
            end
            pager(b,part,math.ceil(#full/17));return
        end
        if path then detail(b);return end
        card:paint(b)
    end
    local function change(v,action,value)
        if not N:change(path,v,action,value) then msg="未能保存更改"
        elseif not N.data[path] then home:reset(true)
        else msg="" end
        refresh()
    end
    local function edit(v)
        local ime=dofile(root.."/ime72.lua")
        ime.show({
            title="我的摘要",
            input=v.note or "",
            ok_text="保存",
            on_confirm=function(note) change(v,"note",note) end,
        })
    end
    function home:gesture(g,books)
        local x,y=g.pos.x,g.pos.y
        local tap=g.ges=="tap"
        if tap and y<75 then controls:show();return end
        local prior,oldFolder,oldPath,oldFull=part or 1,card.folder,path,full
        local before=full and prior or path and index or card.page
        local delta=0
        if path and tap and y>=1420 then delta=x<424 and -1 or x>=848 and 1 or 0
        elseif path and g.ges=="swipe" then delta=g.direction=="west" and 1 or g.direction=="east" and -1 or 0 end
        if full then
            if tap and y<230 then full=nil
            else part=math.min(math.ceil(#full/17),math.max(1,part+delta)) end
        elseif delta~=0 then
            index=math.min(math.max(1,#list),math.max(1,index+delta))
        elseif not path then
            local row=card:gesture(g)
            if row then path=row.Path;index=row.index;star=card.onlyStars;msg="" end
        elseif path then
            local v=list[index]
            if tap and y<225 then
                if x<300 then self:reset(true) elseif x>930 then star=not star;index=1 end
            elseif v and tap and y<892 then
                full=N:wrap(v.text,21,math.huge);part=1
            elseif v and tap and y<1268 then edit(v)
            elseif v and y>=1268 and y<1416 then
                if x>=954 and g.ges=="hold" then change(v,"delete")
                elseif tap and x<318 then
                    for _,r in ipairs(books) do
                        if r.Path==path then UI:close(desk);open{Path=path,Cover=r.Cover,jump=v.pos0};return end
                    end
                    msg="未找到原书，请先还原或刷新图书馆"
                elseif tap and x<636 then change(v,"star")
                elseif tap and x<954 then change(v,"pin") end
            end
        end
        local after=full and part or path and index or card.page
        if desk.region and (oldFolder~=card.folder or oldPath~=path or oldFull~=full) then
            desk:region(76,1544)
        elseif desk.region and before and after and before~=after then
            desk:region(path and 76 or 376,1544)
        else refresh() end
    end
    return home
end
