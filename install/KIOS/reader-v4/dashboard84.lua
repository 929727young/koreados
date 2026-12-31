return function(stats,notes,text,title,thumb)
    local BB=require("ffi/blitbuffer")
    local black,gray,white=BB.COLOR_BLACK,BB.COLOR_GRAY,BB.COLOR_WHITE
    local D={index=1,rows={},slots={}}
    local function loop(i,n) return (i-1)%n+1 end
    function D:set(rows)
        self.rows=rows;self.index=1;self.slots={}
    end
    local function duration(seconds)
        if seconds<60 then return seconds.." 秒" end
        local m=math.floor(seconds/60)
        if m<60 then return m.." 分" end
        return math.floor(m/60).." 时 "..(m%60).." 分"
    end
    local function chart(b)
        local days,total,peak=stats:week()
        b:paintRect(52,1030,1168,2,gray)
        text(b,"阅读统计",158,1091,22,216)
        text(b,stats.bad and "统计文件异常" or stats.writeError and "统计暂未保存" or "日历  ›",1122,1091,16,240)
        local values={duration(days[7].seconds),tostring(days[7].turns),duration(total)}
        for i,name in ipairs({"今日阅读","今日翻页","七天阅读"}) do
            local x=636+(i-2)*390
            text(b,values[i],x,1181,26,374)
            text(b,name,x,1253,16,370)
            if i<3 then b:paintRect(x+195,1154,2,116,gray) end
        end
        b:paintRect(60,1443,1152,2,gray)
        for i,v in ipairs(days) do
            local x=636+(i-4)*164
            local h=math.max(6,math.floor(132*v.seconds/peak))
            if v.seconds>0 then
                if i==7 or h<10 then b:paintRect(x-36,1443-h,72,h,black)
                else b:paintBorder(x-36,1443-h,72,h,4,black,0) end
            else b:paintRect(x-23,1439,46,4,gray) end
            text(b,v.label,x,1488,15,148)
        end
    end
    function D:paint(b,notice)
        local n=#self.rows
        self.slots={}
        local function cover(i,cx,primary)
            local row=self.rows[i]
            local w,h=primary and 386 or 222,primary and 516 or 314
            local cy=548
            local left,top=cx-w/2,cy-h/2
            self.slots[#self.slots+1]={row=row,l=left-18,r=left+w+18,t=top-15,b=top+h+15}
            local img=thumb(row,primary)
            if img then
                w,h=img:getWidth(),img:getHeight()
                left,top=math.floor(cx-w/2),cy-math.floor(h/2)
            end
            b:paintRect(left+8,top+8,w,h,gray)
            b:paintRect(left,top,w,h,white)
            if img then b:blitFrom(img,left,top,0,0,w,h)
            else
                b:paintRect(left+17,top,2,h,gray)
                b:paintRect(cx-32,top+45,64,4,black)
                local lines=notes:wrap(title(row),primary and 7 or 5,4)
                for j,str in ipairs(lines) do
                    text(b,str,cx+6,cy+(j-(#lines+1)/2)*(primary and 58 or 42),primary and 21 or 15,w-40)
                end
                text(b,row.format or "EPUB",cx+6,top+h-40,13,w-42)
            end
            b:paintBorder(left,top,w,h,primary and 3 or 2,black,0)
        end
        if n==0 then
            text(b,notice~="" and notice or "还没有最近阅读",636,516,26,1100)
            text(b,"打开一本书后，封面会出现在这里",636,606,18,1120)
            b:paintBorder(444,696,384,94,3,black,23)
            text(b,"去图书馆  ›",636,743,21,358)
        else
            local i=self.index
            if n>=3 then
                cover(loop(i-1,n),213,false);cover(loop(i+1,n),1059,false)
            elseif n==2 then cover(loop(i+1,n),966,false) end
            cover(i,n==2 and 455 or 636,true)
            local r=self.rows[i]
            text(b,title(r),636,866,24,1148)
            local pct=math.max(0,math.min(100,r.Pct or 0))
            text(b,notice~="" and notice or ((pct>0 and "已读 "..pct.."%" or "继续阅读").."    ·    最近阅读 "..i.." / "..n),636,929,16,1110)
            if n>1 then
                for k=1,n do
                    local x=636+(k-(n+1)/2)*93
                    if k==i then b:paintRoundedRect(math.floor(x-23),980,46,14,black,7)
                    else b:paintCircle(math.floor(x),987,7,gray) end
                end
            end
        end
        chart(b)
    end
    function D:gesture(g)
        local x,y=g.pos.x,g.pos.y
        local n=#self.rows
        if y>=1030 and y<1545 and g.ges=="tap" and not stats.bad then
            if y>=1294 then
                return "calendar",math.max(1,math.min(7,math.floor((x-636)/164+4.5)))
            end
            return "calendar",7
        end
        if y<260 or y>=1030 then return end
        if n==0 then
            if g.ges=="tap" and y>=678 and y<=812 and x>=410 and x<=860 then return "library" end
            return
        end
        if g.ges=="swipe" then
            if n>1 and (g.direction=="west" or g.direction=="east") then
                self.index=loop(self.index+(g.direction=="west" and 1 or -1),n)
                return "switch"
            end
        elseif g.ges=="tap" or g.ges=="hold" then
            if y>=950 then
                local i=math.floor((x-636)/93+(n+1)/2+.5)
                if g.ges=="tap" and i>=1 and i<=n and i~=self.index then self.index=i;return "switch" end
            elseif y>=828 then return "book",self.rows[self.index]
            else
                for _,v in ipairs(self.slots) do
                    if x>=v.l and x<=v.r and y>=v.t and y<=v.b then return "book",v.row end
                end
            end
        end
    end
    return D
end
