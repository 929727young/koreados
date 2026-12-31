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
    local function line(b,y) b:paintRect(52,y,1168,2,gray) end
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
        b:paintRoundedRect(52,114,1168,124,white,26)
        b:paintBorder(52,114,1168,124,3,black,26)
        local activeIdx=self.notes and 2 or 1
        local ax=activeIdx==1 and 64 or 644
        b:paintRoundedRect(ax,126,564,100,black,20)
        for i,t in ipairs({"首页","摘录整理"}) do
            local x=i==1 and 346 or 926
            local selected=(i==activeIdx)
            text(b,t,x,176,selected and 25 or 23,500,selected and white or black)
        end
    end
    function home:nav(b)
        b:paintRect(0,1545,1272,2,gray)
        for i,t in ipairs({"主页","图书馆"}) do
            local selected=(i==1)==(self.active==true)
            local x=i==1 and 60 or 656
            if selected then
                b:paintRoundedRect(x,1566,556,98,black,24)
            else
                b:paintBorder(x,1566,556,98,2,gray,24)
            end
            text(b,t,x+278,1615,24,480,selected and white or black)
        end
    end
    local function pager(b,i,n)
        b:paintBorder(52,1440,256,76,2,black,20)
        text(b,"‹  上一页",180,1478,19)
        b:paintBorder(546,1446,180,64,2,gray,18)
        text(b,i.." / "..n,636,1478,18)
        b:paintBorder(964,1440,256,76,2,black,20)
        text(b,"下一页  ›",1092,1478,19)
    end
    local function detail(b)
        local all=N.data[path] or {}
        list={}
        for _,v in ipairs(all) do if not star or v.star then list[#list+1]=v end end
        index=math.min(index,math.max(1,#list))
        text(b,"‹  摘录",139,151,21)
        jackets:paint(b,path,314,146,78,112)
        text(b,title{Path=path},650,151,22,562)
        text(b,star and "查看全部" or "只看收藏",1116,151,18)
        line(b,224)
        local v=list[index]
        if not v then text(b,"暂无收藏",636,720,24);return end
        text(b,v.chapter,636,315,21,1120)
        text(b,os.date("%Y.%m.%d",v.time).."    ·    点摘录查看全文",636,396,16)
        for i,t in ipairs(N:wrap(v.text,23,6)) do text(b,t,636,423+i*65,21,1150) end
        line(b,892)
        text(b,"我的摘要",636,953,19)
        for i,t in ipairs(N:wrap(v.note and v.note~="" and v.note or "点这里写摘要",26,3)) do text(b,t,636,969+i*62,19,1150) end
        text(b,msg,636,1215,16)
        line(b,1268)
        for i,t in ipairs({"回到原文",v.star and "取消收藏" or "收藏",v.pin and "移出锁屏" or "设为锁屏","长按删除"}) do text(b,t,i*318-159,1344,19) end
        line(b,1416);pager(b,index,#list)
    end
    function home:paint(b)
        if full then
            text(b,"‹  返回摘录",179,148,20)
            jackets:paint(b,path,409,138,74,106)
            text(b,title{Path=path},824,148,22,708)
            line(b,212)
            for j=1,17 do
                local t=full[(part-1)*17+j]
                if t then text(b,t,636,207+j*68,20,1160) end
            end
            line(b,1416);pager(b,part,math.ceil(#full/17));return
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
        local delta=0
        if path and tap and y>=1420 then delta=x<424 and -1 or x>=848 and 1 or 0
        elseif path and g.ges=="swipe" then delta=g.direction=="west" and 1 or g.direction=="east" and -1 or 0 end
        if full then
            if tap and y<230 then full=nil
            else part=math.min(math.ceil(#full/17),math.max(1,part+delta)) end
        elseif delta~=0 then
            index=math.max(1,index+delta)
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
        refresh()
    end
    return home
end
