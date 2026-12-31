-- Clean e-ink Chinese Pinyin + English + Symbols IME with zero PUA icon garbling,
-- real clickable 8-char candidate bar, password masking, and tap-outside-to-close.
local UI=require("ui/uimanager")
local BB=require("ffi/blitbuffer")
local Font=require("ui/font")
local Text=require("ui/widget/textwidget")
local Input=require("ui/widget/container/inputcontainer")
local Geom=require("ui/geometry")

local W,H=1272,1696
local black,white,gray=BB.COLOR_BLACK,BB.COLOR_WHITE,BB.COLOR_GRAY
local pinyinDict,pinyinKeys

local function loadPinyin()
    if pinyinDict then return pinyinDict,pinyinKeys end
    local ok,d=pcall(dofile,"frontend/ui/data/keyboardlayouts/zh_pinyin_data.lua")
    if ok and type(d)=="table" then
        pinyinDict=d
        pinyinKeys={}
        -- Index short syllables only. Look up longer words directly, without sorting the whole Rime lexicon.
        for k in pairs(d) do
            if #k<=6 then pinyinKeys[#pinyinKeys+1]=k end
        end
        table.sort(pinyinKeys)
    else
        pinyinDict={};pinyinKeys={}
    end
    return pinyinDict,pinyinKeys
end

local phrases={
    nihao="你好",manhua="漫画",dushu="读书",tushu="图书",tushuguan="图书馆",yuedu="阅读",
    jianguoyun="坚果云",wenjian="文件",wenjianjia="文件夹",shuqian="书签",shujia="书架",
    xiaoshuo="小说",xiazai="下载",tongbu="同步",zhailu="摘录",biji="笔记",chuanshu="传书",
    shuku="书库",zhongwen="中文",yingwen="英文",mima="密码",wangluo="网络",sousuo="搜索",
    kehuan="科幻",lishi="历史",wenxue="文学",zazhi="杂志",xuexi="学习",gongzuo="工作",
    shenghuo="生活",shijie="世界",weixin="微信",fanqie="番茄",zhihu="知乎",dongman="动漫",
}
local function lookup(code)
    if not code or code=="" then return {},{} end
    local dict,keys=loadPinyin()
    local out,seen,take={},{},{}
    local function add(ch,n)
        if type(ch)=="string" and not seen[ch] then
            seen[ch]=true;out[#out+1]=ch;take[#out]=n
        end
    end
    local function candidates(v,n,limit)
        if type(v)=="string" then add(v,n)
        elseif type(v)=="table" then
            for i=1,math.min(limit,#v) do add(v[i],n) end
        end
    end
    local matched=false
    for n=math.min(40,#code),1,-1 do
        local k=code:sub(1,n)
        if phrases[k] then add(phrases[k],n) end
        if dict[k] then
            candidates(dict[k],n,matched and 8 or 64)
            if matched or #out>=8 then break end
            matched=true
        end
    end
    if #out==0 then
        for _,k in ipairs(keys) do
            if k:sub(1,#code)==code then
                candidates(dict[k],#code,3)
                if #out>=24 then break end
            end
        end
    end
    return out,take
end

local function dropLastUtf8(s)
    local len=#s
    if len==0 then return "" end
    local i=len
    while i>1 do
        local b=s:byte(i)
        if b<128 or b>=192 then break end
        i=i-1
    end
    return s:sub(1,i-1)
end

local function drawText(b,str,x,y,size,max,color,align)
    local t=Text:new{text=str,face=Font:getFace("cfont",size),max_width=max or 1100,fgcolor=color or black}
    local d=t:getSize()
    local lx=align=="left" and x or align=="right" and (x-d.w) or math.floor(x-d.w/2)
    t:paintTo(b,lx,math.floor(y-d.h/2))
    t:free()
end

local function show(opts)
    opts=opts or {}
    local title=opts.title or "输入内容"
    local okLabel=opts.ok_text or "确定"
    local password=opts.password==true
    local masked=password
    local value=tostring(opts.input or "")
    local mode=opts.mode or (password and "en" or "zh") -- "zh" | "en" | "sym"
    local shift=false
    local comp=""
    local candis,take={},{}
    local previous=mode
    local cpage=0
    local notice=opts.hint or ""

    local function updateCandis()
        if mode=="zh" and comp~="" then
            candis,take=lookup(comp)
            cpage=0
        else
            candis={};cpage=0
        end
    end

    local function commit(idx)
        idx=idx or cpage*8+1
        value=value..(candis[idx] or comp)
        comp=comp:sub((take[idx] or #comp)+1)
        updateCandis()
    end
    local function flush()
        while comp~="" do commit() end
    end
    local shortcuts={"@","#","$","%","&","*","!","?",".","/"}
    local ROW1_ALPHA={"q","w","e","r","t","y","u","i","o","p"}
    local ROW2_ALPHA={"a","s","d","f","g","h","j","k","l"}
    local ROW3_ALPHA={"z","x","c","v","b","n","m"}

    local ROW1_SYM={"1","2","3","4","5","6","7","8","9","0"}
    local ROW2_SYM={"-","_","(",")","[","]","《","》","·"}
    local ROW3_SYM={"，","。","？","！","：","、","—"}

    if password or mode=="en" then
        ROW2_SYM={"-","_","(",")","[","]","+", "=",":"}
        ROW3_SYM={",","~","^","|","\\","<",">"}
    end

    local dlg=Input:new{
        modal=true,
        covers_fullscreen=false,
        dimen=Geom:new{x=0,y=0,w=W,h=H},
    }

    local function close(cancel)
        UI:close(dlg)
        UI:setDirty("all","ui")
        if cancel and opts.on_cancel then opts.on_cancel() end
    end

    local function submit()
        flush()
        if opts.validate then
            local ok,err=opts.validate(value)
            if not ok then
                notice=err or "输入不符合要求"
                UI:setDirty(dlg,"ui")
                return
            end
        end
        UI:close(dlg)
        UI:setDirty("all","ui")
        if opts.on_confirm then opts.on_confirm(value) end
    end

    local function paintKey(b,x,y,w,h,label,filled,size)
        if filled then
            b:paintRoundedRect(x,y,w,h,black,14)
        else
            b:paintRoundedRect(x,y,w,h,white,14)
            b:paintBorder(x,y,w,h,2,black,14)
        end
        drawText(b,label,x+w/2,y+h/2,size or 25,w-12,filled and white or black)
    end

    -- Top card: x=48..1224, y=220..630
    -- Candidate bar (always reserved in zh, or hints in en/sym): y=654..768
    -- Keyboard panel: y=768..1548
    function dlg:paintTo(b)
        -- Top rounded dialog card
        b:paintRoundedRect(48,220,1176,412,white,26)
        b:paintBorder(48,220,1176,412,4,black,26)
        drawText(b,title,92,288,25,620,black,"left")
        paintKey(b,784,252,188,72,"取消",false,20)
        paintKey(b,992,252,196,72,okLabel,true,20)
        b:paintRect(84,344,1104,2,gray)

        -- Input field box
        b:paintRoundedRect(84,372,1104,114,white,16)
        b:paintBorder(84,372,1104,114,3,black,16)
        local shown
        if masked and #value>0 then
            shown=string.rep("•",math.min(32,#value))
        else
            shown=value
        end
        local display=shown..(comp~="" and ("["..comp.."]") or "").."|"
        if masked and comp~="" then display=shown..string.rep("•",#comp).."|" end
        local width,start=0,#display
        while start>1 do
            local pos=start-1
            while pos>1 and display:byte(pos)>=128 and display:byte(pos)<192 do pos=pos-1 end
            width=width+(display:byte(pos)<128 and 1 or 2)
            if width>30 then display="…"..display:sub(start);break end
            start=pos
        end
        local fieldMax=(#value>0 or comp~="") and 920 or 1060
        drawText(b,display,112,429,24,fieldMax,black,"left")
        if #value>0 or comp~="" then
            paintKey(b,1048,392,118,74,"清空",false,18)
        end

        -- Status / password toggle row
        if password then
            paintKey(b,84,516,220,66,masked and "显示密码" or "隐藏密码",not masked,17)
            drawText(b,notice~="" and notice or "点弹窗外任意空白处可关闭",332,549,17,840,black,"left")
        else
            local modeLabel=mode=="zh" and "拼音模式" or mode=="en" and (shift and "英文大写" or "英文小写") or "数字与符号"
            drawText(b,notice~="" and notice or (modeLabel.."  ·  点上方空白处可关闭"),636,552,17,1080)
        end

        -- Full-width keyboard dock (covers cleanly down to screen bottom)
        b:paintRect(0,654,W,H-654,white)
        b:paintRect(0,654,W,3,black)

        -- Candidate bar (y=658..770)
        b:paintRect(0,770,W,2,gray)
        if mode=="zh" then
            if #candis>0 then
                if cpage>0 then paintKey(b,16,668,86,90,"‹",false,26) end
                for i=1,8 do
                    local ch=candis[cpage*8+i]
                    if ch then
                        paintKey(b,112+(i-1)*131,668,121,90,ch,i==1,#ch>9 and 13 or #ch>6 and 17 or 25)
                    end
                end
                if (cpage+1)*8<#candis then paintKey(b,1170,668,86,90,"›",false,26) end
            else
                drawText(b,"支持连拼，如 manhua  ·  空格选本页首项",636,714,18,1180)
            end
        elseif mode=="en" then
            drawText(b,password and "英文密码  ·  下方可直接输入常用符号" or "英文输入  ·  点左下「中/英」切回拼音",636,714,18,1180)
        else
            drawText(b,"数字与常用符号  ·  点左下「中/英」切回文字",636,714,18,1180)
        end

        -- Row 1 (y=790..932)
        local r1=mode=="sym" and ROW1_SYM or ROW1_ALPHA
        for i=1,10 do
            local ch=r1[i]
            if mode=="en" and shift then ch=ch:upper() end
            paintKey(b,16+(i-1)*124,790,114,142,ch,false,28)
        end

        -- Row 2 (y=950..1092)
        local r2=mode=="sym" and ROW2_SYM or ROW2_ALPHA
        for i=1,9 do
            local ch=r2[i]
            if mode=="en" and shift then ch=ch:upper() end
            paintKey(b,78+(i-1)*124,950,114,142,ch,false,28)
        end

        -- Row 3 (y=1110..1252)
        if mode=="en" then
            paintKey(b,16,1110,174,142,"大写",shift,22)
        elseif mode=="zh" then
            paintKey(b,16,1110,174,142,"清拼音",false,20)
        else
            paintKey(b,16,1110,174,142,"英文",false,22)
        end
        local r3=mode=="sym" and ROW3_SYM or ROW3_ALPHA
        for i=1,7 do
            local ch=r3[i]
            if mode=="en" and shift then ch=ch:upper() end
            paintKey(b,202+(i-1)*124,1110,114,142,ch,false,28)
        end
        paintKey(b,1082,1110,174,142,"退格",false,22)

        -- Row 4 (y=1272..1416)
        paintKey(b,16,1272,216,144,password and "英文" or mode=="zh" and "中 / 英" or "英 / 中",mode=="zh",22)
        paintKey(b,244,1272,188,144,mode=="sym" and "返回" or "123",mode=="sym",22)
        paintKey(b,444,1272,516,144,(mode=="zh" and #candis>0) and ("上屏："..candis[cpage*8+1]) or "空格",false,22)
        for i,ch in ipairs(shortcuts) do
            paintKey(b,16+(i-1)*124,1440,114,132,ch,false,25)
        end
        paintKey(b,972,1272,284,144,okLabel,true,24)
    end

    function dlg:onBack() close(true);return true end

    function dlg:onGesture(g)
        if not g or not g.pos then return true end
        local x,y=g.pos.x,g.pos.y
        local tap,hold=g.ges=="tap",g.ges=="hold"

        -- Swipe candidate bar left/right to page candidates
        if g.ges=="swipe" and mode=="zh" and y>=654 and y<=776 and #candis>8 then
            if g.direction=="west" and (cpage+1)*8<#candis then cpage=cpage+1;UI:setDirty(self,"ui")
            elseif g.direction=="east" and cpage>0 then cpage=cpage-1;UI:setDirty(self,"ui") end
            return true
        end

        if not tap and not hold then return true end
        notice=""

        -- Tap outside top card (above y=220 or left/right margins above keyboard) -> close dialog!
        if y<220 or (y<654 and (x<48 or x>1224)) then
            close(true);return true
        end

        -- Top card buttons
        if y<344 then
            if x>=980 then submit()
            elseif x>=770 then close(true) end
            return true
        end
        if y>=372 and y<=486 and x>=1038 and (#value>0 or comp~="") then
            value="";comp="";candis={};cpage=0
            UI:setDirty(self,"ui");return true
        end
        if password and y>=506 and y<=600 and x>=74 and x<=314 then
            masked=not masked
            UI:setDirty(self,"ui");return true
        end
        if y<654 then return true end

        -- Candidate bar tap
        if y<772 then
            if mode=="zh" and #candis>0 then
                if x<106 and cpage>0 then
                    cpage=cpage-1
                elseif x>1164 and (cpage+1)*8<#candis then
                    cpage=cpage+1
                elseif x>=112 and x<=1160 then
                    local idx=1+math.floor((x-112)/131)
                    local ch=candis[cpage*8+idx]
                    if ch then
                        commit(cpage*8+idx)
                    end
                end
                UI:setDirty(self,"ui")
            end
            return true
        end

        -- Row 1
        if y>=782 and y<940 then
            local i=1+math.floor((x-16)/124)
            local r1=mode=="sym" and ROW1_SYM or ROW1_ALPHA
            local ch=r1[i]
            if ch then
                if mode=="zh" then comp=comp..ch;updateCandis()
                elseif mode=="en" then value=value..(shift and ch:upper() or ch)
                else value=value..ch end
                UI:setDirty(self,"ui")
            end
            return true
        end

        -- Row 2
        if y>=940 and y<1100 then
            local i=1+math.floor((x-78)/124)
            local r2=mode=="sym" and ROW2_SYM or ROW2_ALPHA
            local ch=r2[i]
            if ch then
                if mode=="zh" then comp=comp..ch;updateCandis()
                elseif mode=="en" then value=value..(shift and ch:upper() or ch)
                else value=value..ch end
                UI:setDirty(self,"ui")
            end
            return true
        end

        -- Row 3
        if y>=1100 and y<1262 then
            if x<196 then
                if mode=="en" then shift=not shift
                elseif mode=="zh" then comp="";candis={};cpage=0
                else mode="en" end
            elseif x>=1076 then
                if comp~="" then
                    comp=comp:sub(1,-2);updateCandis()
                else
                    value=dropLastUtf8(value)
                end
            else
                local i=1+math.floor((x-202)/124)
                local r3=mode=="sym" and ROW3_SYM or ROW3_ALPHA
                local ch=r3[i]
                if ch then
                    if mode=="zh" then comp=comp..ch;updateCandis()
                    elseif mode=="en" then value=value..(shift and ch:upper() or ch)
                    else value=value..ch end
                end
            end
            UI:setDirty(self,"ui")
            return true
        end

        -- Row 4
        if y>=1440 and y<1572 and x>=16 and x<1256 then
            flush();value=value..shortcuts[1+math.floor((x-16)/124)]
            UI:setDirty(self,"ui");return true
        end
        if y>=1262 and y<1430 then
            if x<238 then
                flush()
                mode=(mode=="zh" or password) and "en" or "zh"
            elseif x<438 then
                flush()
                if mode=="sym" then mode=previous else previous=mode;mode="sym" end
            elseif x<966 then
                if mode=="zh" and comp~="" then
                    commit()
                else
                    value=value.." "
                end
            else
                submit();return true
            end
            UI:setDirty(self,"ui")
            return true
        end

        return true
    end

    UI:show(dlg,"ui")
    return dlg
end

return {show=show,lookup=lookup}
