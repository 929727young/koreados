-- Per-book link handling. No document navigation while inspecting a reference.
return function(s,env)
    local d=s.doc
    local back,links,cache,order={},{},{},{}
    local W,H=1272,1696
    local panel
    local L={}
    local function call(name,...)
        if not d[name] then return end
        local ok,v,b,c,e,f=pcall(d[name],d,...)
        if ok then return v,b,c,e,f end
    end
    local function hit(x,y)
        if links.page~=s.page or links.layout~=s.layout65 then
            links={page=s.page,layout=s.layout65,list=call("getPageLinks",false)}
        end
        local best,dist=nil,19^2
        local function check(a,x0,y0,x1,y1)
            if not (x0 and y0 and x1 and y1) then return end
            local dx=math.max(x0-x,0,x-x1)
            local dy=math.max(y0-y,0,y-y1)
            local delta=dx*dx+dy*dy
            if delta<dist then best,dist=a,delta end
        end
        for _,a in ipairs(links.list or {}) do
            if (a.section and a.section~="") or (a.uri and a.uri~="") then
                if a.segments and #a.segments>0 then
                    for _,r in ipairs(a.segments) do check(a,r.x0,r.y0,r.x1,r.y1) end
                elseif a.start_y and a.end_y and math.abs(a.end_y-a.start_y)<110 then
                    check(a,a.start_x,a.start_y,a.end_x,a.end_y)
                end
            end
        end
        if not best or dist>0 then
            local to,src=call("getLinkFromPosition",x,y)
            if to and to~="" then return to,src end
        end
        if best then return best.section~="" and best.section or best.uri,best.a_xpointer end
    end
    function L:remember(xp)
        if not xp or xp=="" or back[#back]==xp then return end
        if #back>=12 then table.remove(back,1) end
        back[#back+1]=xp
    end
    function L:hasBack() return #back>0 end
    local function go(xp,push)
        if not xp or not call("isXPointerInDocument",xp) then return false end
        local previous=s.page
        local orig=call("getXPointer")
        if not orig then return false end
        local ok=pcall(d.gotoXPointer,d,xp)
        local page=ok and call("getCurrentPage")
        if not page or page<1 or page>s.count then
            call("gotoXPointer",orig)
            return false
        end
        if push and page~=previous then
            L:remember(orig)
        end
        s.page=page
        return true
    end
    local function wrap(str)
        local rows,line,n={}, "",0
        local width=math.floor(1120/env.em)
        for ch in str:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            local w=#ch==1 and (ch:match("[MW@%%]") and 1 or .64) or 1
            if ch=="\n" or n+w>width then
                if #line>0 then rows[#rows+1]=line end
                line,n="",0
            end
            if ch~="\n" and (n>0 or ch~=" ") then line,n=line..ch,n+w end
        end
        if #line>0 then rows[#rows+1]=line end
        if #rows==0 then rows[1]="未能提取预览文字。" end
        return rows
    end
    local function show(y,title,text,action,target)
        local lines=wrap(text)
        local h=208+math.min(#lines,8)*65
        panel={title=title,lines=lines,top=y>H/2 and 0 or H-h,h=h,
               index=1,count=math.ceil(#lines/8),action=action,target=target}
        env.refresh(panel.top,h)
    end
    local function close()
        local old=panel
        if not old then return end
        panel=nil
        if old.image then old.image:free() end
        env.refresh(old.top,old.h)
    end
    local function image(path)
        if not path or #path>1024 or path:find("..",1,true) or path:find("[:\\%c]") or path:sub(1,1)=="/" then return end
        local ext=path:lower():match("%.([a-z]+)$")
        if not ({jpg=true,jpeg=true,png=true,gif=true,webp=true})[ext] then return end
        local data=call("getDocumentFileContent",path)
        if type(data)~="string" or #data==0 or #data>12*1024*1024 then return end
        local ok,bb=pcall(env.image,data)
        if not ok or not bb then return end
        panel={image=bb,top=0,h=H}
        env.refresh(0,H)
        return true
    end
    local function preview(target,source)
        local key=(source or "").."\n"..target
        if cache[key] then return cache[key] end
        local foot,reason,stop,a,b
        if source and source~="" then
            local trusted=call("getPageFromXPointer",source)==s.page
            foot,reason,stop,a,b=call("isLinkToFootnote",source,target,trusted and 0xDF5E or 0xDF5C,10000)
        end
        local html
        if foot and a and b then html=call("getHTMLFromXPointers",a,b,0x1001) end
        if not html or html=="" then html=call("getHTMLFromXPointer",target,0x1001,true) end
        local item={foot=foot}
        if type(html)=="string" then
            local cut=#html>64000
            html=html:sub(1,64000):gsub("<style[^>]*>.-</style>",""):gsub("<script[^>]*>.-</script>","")
            local head=html:sub(1,512)
            item.heading=head:match("<h[1-6][%s>]")~=nil
            item.img=head:match([=[<img%s[^>]-src%s*=%s*["']([^"']+)["']]=])
            local ok,plain=pcall(env.plain,html)
            if ok and plain then
                item.text=plain:gsub("[ \t\r]+"," "):gsub("\n+","\n")
                if cut then item.text=item.text.."…（请查看原文）" end
            end
        end
        if not item.text or not item.text:find("%S") then item.text=call("getTextFromXPointer",target) or "" end
        if not item.foot and source and #item.text<4096 then
            local tag=call("getTextFromXPointer",source)
            if type(tag)=="string" and (tag:match("^%[?%d%d?%d?%]?$") or tag:match("^注%d*$") or tag=="*" or tag=="※") then item.foot=true end
        end
        if #item.text>32000 then item.text=item.text:sub(1,32000):gsub("[\194-\244][\128-\191]?$","").."…（请查看原文）" end
        if #order>=8 then cache[table.remove(order,1)]=nil end
        order[#order+1]=key;cache[key]=item
        return item
    end
    local function open(x,y)
        local target,source=hit(x,y)
        if not target or target=="" then return false end
        if target:match("^https?://") then
            local host=target:match("^https?://([%w%.%-]+)[:/%?#]?")
            if host and #target<=2048 and not target:find("[%s%c\\]") and not target:match("^https?://[^/]*@") then
                show(y,"外部链接","将保存进度并退出 koreados，使用 Kindle 浏览器打开\n"..target,"browser",target)
            else show(y,"外部链接","链接格式不受支持。") end
            return true
        end
        if not call("isXPointerInDocument",target) then
            if not image(target) then show(y,"链接不可用","找不到书内位置，或链接类型不受支持。") end
            return true
        end
        local item=preview(target,source)
        if item.img and image(item.img) then return true end
        if not item.foot then
            local page=call("getPageFromXPointer",target)
            local chapter=item.heading
            for _,entry in ipairs(s.toc or {}) do
                if entry.xpointer==target or (entry.page==page and entry.title and entry.title~="" and item.text:sub(1,#entry.title)==entry.title) then chapter=true;break end
            end
            if chapter and go(target,true) then env.refresh();return true end
        end
        show(y,item.foot and "注释" or "书内预览",item.text,"jump",target)
        return true
    end
    function L:active() return panel~=nil end
    function L:release()
        if panel and panel.image then panel.image:free() end
        panel=nil
    end
    function L:back()
        if panel then close();return true end
        if #back==0 then return false end
        if go(table.remove(back)) then env.refresh() else show(0,"返回原文","原文位置已变化。") end
        return true
    end
    function L:gesture(g)
        local x,y=g.pos.x,g.pos.y
        local p=panel
        if not p then
            if g.ges~="tap" then return false end
            if #back>0 and y>=1600 and x<480 then
                if x<350 then return self:back() end
                back={};env.refresh(1600,96);return true
            end
            if y>=1625 then return false end
            local ok,used=pcall(open,x,y)
            if not ok then show(y,"链接不可用","无法读取这条链接。");return true end
            return used
        end
        if p.image then if g.ges=="tap" then close() end;return true end
        local dy=y-p.top
        local direction=0
        if g.ges=="swipe" or g.ges=="multiswipe" then
            local d=g.direction or ""
            if d:find("west",1,true) or d=="north" then direction=1
            elseif d:find("east",1,true) or d=="south" then direction=-1 end
        elseif g.ges=="tap" then
            if dy<0 or dy>p.h or (dy<104 and x>1040) then close()
            elseif dy>=p.h-106 then
                if x<300 then direction=-1
                elseif x<610 then direction=1
                else
                    close()
                    if p.action=="jump" then
                        if go(p.target,true) then env.refresh() else show(y,"链接不可用","找不到原文位置。") end
                    elseif p.action=="browser" and not env.browser(p.target) then show(y,"链接不可用","浏览器未能启动。") end
                end
            end
        end
        if direction~=0 and p.index+direction>=1 and p.index+direction<=p.count then
            p.index=p.index+direction;env.refresh(p.top,p.h)
        end
        return true
    end
    function L:paint(b,label,mid,white,black,gray)
        if #back>0 then
            b:paintRect(32,1621,435,74,white)
            mid(b,"×",407,1659,23,94)
            b:paintBorder(36,1626,304,65,2,black,16)
            mid(b,"‹  返回原文",188,1659,17,284)
        end
        local p=panel
        if not p then return end
        if p.image then
            local w,h=p.image:getWidth(),p.image:getHeight()
            b:paintRect(0,0,W,H,white)
            b:blitFrom(p.image,math.floor((W-w)/2),math.floor((H-h)/2),0,0,w,h)
            return
        end
        local top=p.top
        b:paintRect(0,top,W,p.h,white)
        b:paintRect(0,top==0 and p.h-4 or top,W,4,black)
        label(b,p.title,66,top+54,22)
        mid(b,"关闭  ×",1128,top+54,19)
        b:paintRect(66,top+100,1140,2,gray)
        for i=1,8 do
            local line=p.lines[(p.index-1)*8+i]
            if line then label(b,line,66,top+134+(i-1)*65,22,nil,1140) end
        end
        local bottom=top+p.h-53
        b:paintRect(66,bottom-51,1140,2,gray)
        if p.count>1 then
            mid(b,p.index>1 and "‹ 上一页" or "",163,bottom,18)
            mid(b,p.index.."/"..p.count,306,bottom,16)
            mid(b,p.index<p.count and "下一页 ›" or "",460,bottom,18)
        end
        label(b,p.action=="browser" and "打开浏览器  ›" or p.action=="jump" and "查看原文  ›" or "关闭",1202,bottom,19,"right")
    end
    return L
end
