-- Image-only MOBI volumes: native-grade PW6 e-ink comic renderer with hardware dithering,
-- single-pass high-res crop+scale, fast FFI contrast/gamma LUT, progress bar, and RTL flip.
return function(root,device,controls,desk,text)
    local UI=assert(package.loaded["kios/test-ui"])
    local BB=require("ffi/blitbuffer")
    local ffi=require("ffi")
    local render=require("ui/renderimage")
    local shot=dofile(root.."/shot65.lua")
    local sync=dofile(root.."/sync41.lua")
    local bookmarks=dofile(root.."/bookmarks65.lua")
    sync.ensure_dir(root.."/books")
    local W,H=1272,1696
    local black,white,gray=BB.COLOR_BLACK,BB.COLOR_WHITE,BB.COLOR_GRAY

    -- Build 256-entry e-ink manga contrast LUT once:
    -- Pure white paper (>=235 -> 255), crisp ink black (<=24 -> 0), gamma 1.15 midtones.
    local lut=ffi.new("uint8_t[256]")
    for v=0,255 do
        if v<=24 then lut[v]=0
        elseif v>=235 then lut[v]=255
        else
            local f=(v-24)/(235-24)
            local g=math.floor(math.pow(f,1.15)*255+.5)
            lut[v]=math.max(0,math.min(255,g))
        end
    end
    local function enhanceBB(bb)
        local w,h=bb:getWidth(),bb:getHeight()
        local pitch=tonumber(bb.pitch) or w
        local ptr=ffi.cast("uint8_t*",bb.data)
        if ptr==nil then return end
        for y=0,h-1 do
            local row=ptr+y*pitch
            for x=0,w-1 do row[x]=lut[row[x]] end
        end
    end

    local function num(s,i,n)
        local v=0
        for j=i+1,i+n do v=v*256+assert(s:byte(j)) end
        return v
    end
    local function index(f)
        local size=f:seek("end")
        assert(f:seek("set",0))
        local h=assert(f:read(78))
        assert(h:sub(61,68)=="BOOKMOBI","not MOBI")
        local n=num(h,76,2)
        assert(n>=3 and n<=32000)
        local tabledata=f:read(n*8)
        local offsets={}
        for i=0,n-1 do
            local p=num(tabledata,i*8,4)
            assert(p>=78+n*8 and p<size and (i==0 or p>=offsets[i-1]))
            offsets[i]=p
        end
        offsets[n]=size
        assert(f:seek("set",offsets[0]))
        local record=f:read(112)
        assert(record:sub(17,20)=="MOBI" and num(record,12,2)==0,"unsupported volume")
        local first=num(record,108,4)
        assert(first>=1 and first<n)
        return offsets,first,n,num(record,4,4)
    end
    local function dimensions(s)
        if s:sub(1,8)=="\137PNG\r\n\26\n" then return num(s,16,4),num(s,20,4) end
        if s:sub(1,2)~="\255\216" then return end
        local i=3
        while i+9<=#s and s:byte(i)==255 do
            local m=s:byte(i+1)
            if m==255 then i=i+1
            elseif m==192 or m==193 or m==194 then return num(s,i+6,2),num(s,i+4,2)
            else
                local len=num(s,i+1,2)
                if len<2 then return end
                i=i+len+2
            end
        end
    end
    local function readImage(f,offsets,i,maxW,maxH,fullRes)
        local len=offsets[i+1]-offsets[i]
        if len<500 or len>12*1024*1024 then return end
        assert(f:seek("set",offsets[i]))
        local head=assert(f:read(math.min(4096,len)))
        if head:sub(1,2)~="\255\216" and head:sub(1,4)~="\137PNG" then return end
        local body=head
        if len>#head then body=head..assert(f:read(len-#head)) end
        local w,h=dimensions(body)
        if not w or w<240 or h<240 or w*h>14000000 then return end
        if fullRes and w*h<=6500000 then
            return render:renderImageData(body,len,false,w,h)
        end
        local scale=math.min(maxW/w,maxH/h)
        return render:renderImageData(body,len,false,math.floor(w*scale),math.floor(h*scale))
    end
    local trim=dofile(root.."/trim69.lua")
    local cfg=root.."/comic69.mode"
    local pref=io.open(cfg,"r")
    local crop=not pref or pref:read("*l")~="original"
    if pref then pref:close() end
    local dirCfg=root.."/comic69.dir"
    local dpref=io.open(dirCfg,"r")
    local rtl=dpref and dpref:read("*l")=="rtl" or false
    if dpref then dpref:close() end
    local enhCfg=root.."/comic69.enh"
    local epref=io.open(enhCfg,"r")
    local enhance=not epref or epref:read("*l")~="off"
    if epref then epref:close() end

    local function thumbnail(path)
        local f=io.open(path,"rb")
        if not f then return end
        local ok,img=pcall(function()
            local offsets,first,last=index(f)
            for n=first,math.min(first+2,last-1) do
                if offsets[n+1]-offsets[n]<3500000 then
                    local pic=readImage(f,offsets,n,262,338,false)
                    if pic then return pic end
                end
            end
        end)
        f:close()
        if ok then return img end
    end
    local function animation(dir)
        if device.kiosMemory and device.kiosMemory.low then dir=nil end
        if device:canDoSwipeAnimation() then
            if dir then device.screen:setSwipeDirection((dir==1)~=rtl) end
            device.screen:setSwipeAnimations(dir~=nil)
        end
    end
    local function openVolume(path,target)
        local bid=sync.book_id(path)
        local exit
        local f=io.open(path,"rb")
        if not f then return false end
        local ok,offsets,first,last,textBytes=pcall(index,f)
        if ok and not (target and (target.images or target.page)) and textBytes>=65536 then f:close();return false,"text" end
        if not ok then f:close();print("[comic] unsupported index");return false end
        -- Progress is in image pages. Keep sidecars in legacy record numbers.
        local pages,ordinal={},{}
        for i=first,last-1 do
            local len=offsets[i+1]-offsets[i]
            if len>=500 and len<=12*1024*1024 then
                local valid=true
                if last-first<=2048 then
                    local head=f:seek("set",offsets[i]) and f:read(math.min(512,len)) or ""
                    local w,h=dimensions(head)
                    -- Large JPEG metadata can put SOF after this prefix.
                    valid=(w and w>=240 and h>=240 and w*h<=14000000)
                        or (not w and head:sub(1,2)=="\255\216")
                end
                if valid then pages[#pages+1]=i;ordinal[i]=#pages end
            end
        end
        local total=#pages
        if total==0 then f:close();return false end
        first,last=pages[1],pages[total]+1
        local file=root.."/books/"..bid..".comic"
        local markFile=root.."/books/"..bid..".cbm"
        local marks={}
        local function reconcileMarks(fallback)
            local pagesList={}
            for n in pairs(marks) do pagesList[#pagesList+1]=n end
            table.sort(pagesList)
            local ok,why=pcall(bookmarks.reconcileComic,root,bid,path,pagesList,
                tonumber(fallback) or bookmarks.mtime(markFile) or os.time())
            if not ok then print("[bookmarks] comic",why) end
        end
        do
            local mf=io.open(markFile,"r")
            if mf then
                for line in mf:lines() do
                    local n=tonumber(line)
                    if n and n>=1 and n==math.floor(n) then marks[n]=true end
                end
                mf:close()
            end
        end
        reconcileMarks()
        local function saveMarks(fallback)
            local list={}
            for n in pairs(marks) do list[#list+1]=n end
            table.sort(list)
            for i,n in ipairs(list) do list[i]=tostring(n) end
            local ok=#list>0 and (table.concat(list,"\n").."\n") or ""
            local done=sync.atomic_write(markFile,ok)
            if done then reconcileMarks(fallback or os.time()) end
            return done
        end
        local frame,current,menu,message,turns=nil,nil,false,nil,0
        -- Flag dithered=true so PW6 MTK Carta 1300 uses native 16-level hardware dithering!
        local view=require("ui/widget/container/inputcontainer"):new{
            covers_fullscreen=true,dithered=true,dimen=require("ui/geometry"):new{x=0,y=0,w=W,h=H}}
        local toast,toastFn
        local lastSaved,opening,protect=nil,true,false
        local nextPath
        local function save()
            if not current or protect or current==lastSaved then return end
            if sync.atomic_write(file,current.."\n") then lastSaved=current
            else message="漫画进度保存失败" end
        end
        local function decode(i,target)
            -- Single-pass high-res decode when cropping to prevent double-scaling softness
            local img=readImage(f,offsets,i,W,H,crop)
            if not img then return end
            local iw,ih=img:getWidth(),img:getHeight()
            if crop then
                local ok,scaled=pcall(function()
                    local x,y,w,h=trim(img)
                    if w==iw and h==ih and iw<=W and ih<=H then return end
                    local scale=math.min(W/w,H/h)
                    local region=img:viewport(x,y,w,h)
                    local result=render:scaleBlitBuffer(region,math.max(1,math.floor(w*scale)),math.max(1,math.floor(h*scale)),false)
                    if result==region then return region:copy() end
                    return result
                end)
                if ok and scaled then
                    img:free();img=scaled;iw,ih=img:getWidth(),img:getHeight()
                elseif iw>W or ih>H then
                    local scale=math.min(W/iw,H/ih)
                    local scaled2=render:scaleBlitBuffer(img,math.max(1,math.floor(iw*scale)),math.max(1,math.floor(ih*scale)),false)
                    if scaled2 and scaled2~=img then img:free();img=scaled2;iw,ih=img:getWidth(),img:getHeight() end
                end
            end
            if iw>W or ih>H then img:free();return end
            if enhance then pcall(enhanceBB,img) end
            if not target then frame=frame or BB.new(W,H,BB.TYPE_BB8);target=frame end
            target:fill(white)
            target:blitFrom(img,math.floor((W-iw)/2),math.floor((H-ih)/2),0,0,iw,ih)
            img:free();return true
        end
        local paused=false
        local function notify(msg)
            toast=msg
            if toastFn then UI:unschedule(toastFn) end
            toastFn=function()
                toast=nil;toastFn=nil
                if not paused then UI:setDirty(view,"ui",require("ui/geometry"):new{x=160,y=84,w=952,h=112}) end
            end
            UI:scheduleIn(1.6,toastFn)
            UI:setDirty(view,"ui",require("ui/geometry"):new{x=160,y=84,w=952,h=112})
        end
        controls.notify=notify
        local function isMarked()
            return current ~= nil and marks[ordinal[current]]==true
        end
        local function toggleMark()
            local idx=current and ordinal[current]
            if not idx then return end
            local added=not marks[idx]
            if added then marks[idx]=true else marks[idx]=nil end
            if not saveMarks() then
                if added then marks[idx]=nil else marks[idx]=true end
                notify("书签保存失败");return
            end
            notify(added and "已添加书签" or "已取消书签")
        end
        local function style() return (crop and 2 or 0)+(enhance and 1 or 0) end
        local ahead=dofile(root.."/ahead83.lua").new(UI,device,view,BB,function(n,key,offset)
            return not paused and not menu and current and n==pages[ordinal[current]+(offset or 1)] and key==style()
        end,function(n,buffer) return decode(n,buffer()) end,function(n) return pages[ordinal[n]+1] end)
        local function load(i,dir)
            while i>=first and i<last and not ordinal[i] do i=i+dir end
            for _=1,24 do
                if i<first or i>=last then break end
                local cached=ahead:take(i,style(),frame)
                local success,drawn
                if cached then frame=cached;success,drawn=true,true
                else success,drawn=pcall(decode,i) end
                if success and drawn then
                    current=i;menu=false;message=nil
                    nextPath=nil
                    if not opening then
                        protect=false
                        if (ordinal[i]-1)%5==0 then save() end
                    end
                    collectgarbage("step",256)
                    return true
                end
                i=pages[ordinal[i]+dir] or last
            end
            return false
        end
        local pf=io.open(file,"r")
        local start=first
        if pf then start=tonumber(pf:read("*l")) or first;pf:close() end
        if type(target)=="table" and tonumber(target.page) then
            local want=pages[tonumber(target.page)]
            if want then start=want end
        end
        -- Decode the saved record first. Probing a jacket must never save page one.
        local resume=start>first and start<last and start==math.floor(start)
        if not (resume and load(start,1)) then
            if not load(first,1) then f:close();return false end
            if resume then protect=true;menu=true;message="原页不可用，已保留进度" end
        end
        if pf then lastSaved=start end
        opening=false
        controls.bmTitle=path:match("([^/]+)%.[^%.]+$") or "漫画"
        controls.bmList=function()
            local recs=bookmarks.list(root,{kind="comic",bid=bid})
            return bookmarks.format(recs,34)
        end
        controls.bmGo=function(item)
            if not item then return end
            if item.kind=="comic" and item.bid==bid then
                local n=tonumber(item.key) or tonumber(item.page)
                if not n or not pages[n] or pages[n]==current then return end
                if load(pages[n],pages[n]>current and 1 or -1) then menu=false;animation(nil) end
                return
            end
            if not item.path then return end
            local kind=item.kind=="comic" and "MOBI" or "EPUB"
            local t
            if item.kind=="comic" then
                t={page=tonumber(item.key) or tonumber(item.page)}
            else
                t={kind="epub",xp=item.key,page=item.page}
            end
            if exit then exit() end
            if desk and desk.openFile then desk:openFile(item.path,kind,t) end
        end
        controls.bmDelete=function(item)
            if not item then return false end
            if item.kind=="comic" and item.bid==bid then
                local n=tonumber(item.key) or tonumber(item.page)
                if n and marks[n] then
                    marks[n]=nil
                    if saveMarks() then return true end
                    marks[n]=true;return false
                end
                return false
            end
            return bookmarks.removeStore(root,item)
        end
        local jacket=current==first and frame:copy() or nil
        local function cover()
            if not jacket then
                local tmp=BB.new(W,H,BB.TYPE_BB8)
                local ok,drawn=pcall(decode,first,tmp)
                if ok and drawn then jacket=tmp else tmp:free();jacket=frame:copy() end
                controls.cover=jacket
            end
            return jacket
        end
        print("[comic] ready",current,first,last)
        local stats=controls.stats
        local function pct() return math.floor(ordinal[current]*100/total) end
        exit=function(code)
            if stats then stats:finish(pct()) end
            paused=true;ahead:close();animation(nil);save();f:close()
            controls.comicAhead=nil;controls.leaveReader=nil;controls.saveComic=nil;controls.cover=nil;controls.title=nil;controls.comicCover=nil
            controls.bmTitle=nil;controls.bmList=nil;controls.bmGo=nil;controls.bmDelete=nil;controls.notify=nil
            if jacket then jacket:free();jacket=nil end
            UI:close(view)
            if frame then frame:free();frame=nil end
            if code~=nil then UI:quit(code) else
                if desk.comicReturned then desk:comicReturned() end
                UI:show(desk,"full")
            end
            return true
        end
        controls.comicAhead=ahead;controls.leaveReader=exit;controls.saveComic=save
        controls.cover=jacket;controls.comicCover=cover
        controls.title=path:match("([^/]+)%.[^%.]+$") or "漫画"
        function view:paintTo(b)
            if controls.wakePainted then controls.wakePainted() end
            if stats then stats:block("menu",menu==true) end
            if not menu and not paused then ahead:plan(pages[ordinal[current]+1],style()) end
            b:blitFrom(frame,0,0,0,0,W,H)
            if menu then
                b:paintRect(0,0,W,204,white)
                controls:bar(b,false)
                text(b,"‹  书架",143,139,23)
                text(b,message or path:match("([^/]+)$"),624,139,19,570)
                text(b,crop and "去白边 · 开" or "去白边 · 关",1090,139,18,320)
                b:paintRect(0,201,W,3,black)
                if nextPath then
                    b:paintRoundedRect(78,1250,1116,140,white,24)
                    b:paintBorder(78,1250,1116,140,4,black,24)
                    text(b,"下一卷  ›",253,1320,20,264)
                    text(b,nextPath:match("([^/]+)%.[^%.]+$"),778,1320,18,734)
                end
                -- Bottom progress, contrast enhancement & flip-direction panel
                b:paintRect(0,1430,W,266,white)
                b:paintRect(0,1430,W,3,black)
                local idx=ordinal[current]
                local pct=math.floor(idx*100/total)
                local frac=(idx-1)/math.max(1,total-1)
                local sx=176+math.floor(frac*920)
                text(b,"‹",92,1516,28);text(b,"›",1180,1516,28)
                b:paintRoundedRect(176,1510,920,12,gray,6)
                b:paintRoundedRect(176,1510,math.max(12,sx-176),12,black,6)
                b:paintCircle(sx,1516,20,black)
                text(b,("第 %d / %d 页  ·  %d%%"):format(idx,total,pct),246,1614,18,420)
                b:paintBorder(490,1578,316,72,2,black,18)
                text(b,enhance and "画质 · 对比增强" or "画质 · 原图直出",648,1614,16,300)
                b:paintBorder(830,1578,386,72,2,black,18)
                text(b,rtl and "翻页 · 日漫左翻" or "翻页 · 右翻下页",1023,1614,16,368)
            end
            if not menu and isMarked() then
                b:paintRoundedRect(1152,18,96,100,white,20)
                b:paintBorder(1152,18,96,100,3,black,20)
                b:paintRect(1180,38,40,40,black)
                for i=0,19 do
                    b:paintRect(1180+i,78,1,20-i,black)
                    b:paintRect(1219-i,78,1,20-i,black)
                end
            end
            if toast then
                b:paintRoundedRect(180,104,912,92,white,20)
                b:paintBorder(180,104,912,92,3,black,20)
                text(b,toast,636,150,19,860)
            end
        end
        local panState={}
        function view:onGesture(g)
            if not g or not g.pos then return true end
            if g.ges=="pan" then
                if not panState.s then panState.s=g.start_pos or g.pos end
                panState.e=g.pos
                return true
            end
            local x,y=g.pos.x,g.pos.y
            if stats then stats:touch(false,pct()) end
            if controls:powerGesture(g) then return true end
            if g.ges=="hold" and y>1400 and x<300 then return exit() end
            local sdir,sp,ep
            if controls.swipe then
                sdir,sp,ep=controls:swipe(g,panState)
            elseif g.ges=="swipe" or g.ges=="multiswipe" then
                local d=g.direction or ""
                sdir=d:find("west",1,true) and "west" or d:find("east",1,true) and "east" or (d=="south" or d=="north") and d or nil
                sp,ep=g.pos,g.end_pos
            end
            local sy=(sp and sp.y) or y
            if shot.twoFingerHold(g) then
                local p,err=shot.capture(device)
                notify(p and ("截图已保存  "..p:gsub("^/mnt/us/","")) or ("截图失败  "..tostring(err or "")))
                return true
            end
            if g.ges=="two_finger_hold_release" or g.ges=="two_finger_hold_pan" then return true end
            if sdir=="south" and sy<125 then controls:show();return true end
            local dir
            if menu and (g.ges=="tap" or sdir) and sy>=1450 and sy<1565 then
                local tx=(sdir and (ep or g.end_pos) and (ep or g.end_pos).x) or x
                local target
                if tx<148 then target=pages[ordinal[current]-1] or current
                elseif tx>1124 then target=pages[ordinal[current]+1] or current
                else target=pages[1+math.floor(math.max(0,math.min(1,(tx-176)/920))*(total-1)+.5)] end
                target=math.max(first,math.min(last-1,target))
                if target~=current then
                    if not load(target,target>current and 1 or -1) then
                        menu=true;message="该页不可用"
                    else
                        menu=true;save()
                    end
                end
                animation(nil);UI:setDirty(self,"full",nil,true);return true
            end
            if g.ges=="tap" then
                if not menu and x>=1032 and y<=230 then toggleMark();return true end
                if menu and nextPath and x>=78 and x<=1194 and y>=1250 and y<=1390 then
                    local path=nextPath
                    exit()
                    desk:openFile(path,"MOBI")
                    return true
                elseif menu and y<74 then controls:show();return true
                elseif menu and y<204 and x<320 then return exit()
                elseif menu and y<204 and x>=926 then
                    crop=not crop
                    local ok,drawn=pcall(decode,current)
                    if ok and drawn then
                        local out=io.open(cfg,"w")
                        if out then out:write(crop and "trim" or "original");out:close() end
                        message=nil
                    else crop=not crop;message="重绘失败" end
                elseif menu and y>=1565 and x>=480 and x<820 then
                    enhance=not enhance
                    local ok,drawn=pcall(decode,current)
                    if ok and drawn then
                        local out=io.open(enhCfg,"w")
                        if out then out:write(enhance and "on" or "off");out:close() end
                        message=nil
                    else enhance=not enhance;message="重绘失败" end
                elseif menu and y>=1565 and x>=820 then
                    rtl=not rtl
                    local out=io.open(dirCfg,"w")
                    if out then out:write(rtl and "rtl" or "ltr");out:close() end
                elseif menu or y<200 or x>395 and x<875 then menu=not menu;message=nil
                else
                    local rightTap=(x>=395)
                    dir=(rightTap~=rtl) and 1 or -1
                end
            elseif sdir=="west" or sdir=="east" then
                local nextSwipe=(sdir=="west")
                dir=(nextSwipe~=rtl) and 1 or -1
            else return true end
            if dir and not load(current+dir,dir) then
                menu=true;message=dir==1 and "已到末页或图片不可用" or "已到首页"
                if dir==1 and ordinal[current]==total then
                    message="本卷已读完"
                    local ok,p=pcall(function()
                        return dofile(root.."/catalog90.lua").nextVolume(path,require("libs/libkoreader-lfs"))
                    end)
                    if ok then nextPath=p end
                end
                dir=nil
            end
            animation(dir)
            if dir then
                turns=turns+1
                if stats then stats:touch(true,pct()) end
                UI:setDirty(self,(turns%6==0) and "full" or "partial",nil,true)
            else
                UI:setDirty(self,"ui",nil,true)
            end
            return true
        end
        function view:onSuspend() paused=true;ahead:clear();save();controls:onSuspend() end
        function view:onCharging() controls:onCharging() end
        function view:onNotCharging() controls:onNotCharging() end
        function view:onResume() paused=false;controls:onResume();if not controls.resumePaint then UI:setDirty(self,"full",nil,true) end end
        function view:onBack() return exit() end
        if device.kiosPort then
            device.kiosPort:pageKeys(view,function() return menu or paused end,function() return rtl end)
        end
        UI:close(desk);UI:show(view,"full",nil,nil,nil,true)
        if stats then stats:begin(path,pct()) end
        return true
    end
    return openVolume,thumbnail
end
