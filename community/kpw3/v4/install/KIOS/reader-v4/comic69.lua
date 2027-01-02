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
    -- Keep controls in logical coordinates. Comic pixels use the panel grid.
    local port=device.kiosPort
    local native=port and port.nativeComic
    local pw,ph=native and port.w or W,native and port.h or H
    local function fit(w,h,mw,mh)
        local k=math.min(mw/w,mh/h)
        return math.max(1,math.floor(w*k+.5)),math.max(1,math.floor(h*k+.5))
    end
    local function logicalCopy(page)
        if not native then return page:copy() end
        return render:scaleBlitBuffer(page:viewport(0,0,pw,ph),W,H,false)
    end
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
    -- Only touch the converted grayscale page, never RGB/alpha source bytes.
    -- Detail mode operates after the final fit. Preserve original neighbors
    -- with three scanlines; the prefetcher runs on the same UI thread.
    local mild=ffi.new("uint8_t[256]")
    for v=0,255 do mild[v]=math.floor(255*(v/255)^1.07+.5) end
    local function detail(ptr,stride,w,h)
        if w<5 or h<5 then return end
        -- Only darken pale paper scans with some ink, never flat backgrounds.
        local count,ink,black,whiteCount=0,0,0,0
        for y=1,h-2,17 do
            local row=ptr+y*stride
            for x=1,w-2,19 do
                local v=row[x]
                count=count+1
                if v<48 then black=black+1 end
                if v<160 then ink=ink+1 end
                if v>224 then whiteCount=whiteCount+1 end
            end
        end
        local pale=black*100<count and ink*50>=count and whiteCount*2>count
        local prev,cur=ffi.new("uint8_t[?]",w),ffi.new("uint8_t[?]",w)
        local older=ffi.new("uint8_t[?]",w)
        ffi.copy(prev,ptr,w)
        local abs,min,max,floor=math.abs,math.min,math.max,math.floor
        for y=1,h-2 do
            local row=ptr+y*stride
            local below=row+stride
            ffi.copy(cur,row,w)
            for x=1,w-2 do
                local c=cur[x]
                local l,r,u,d=cur[x-1],cur[x+1],prev[x],below[x]
                local dx,dy=abs(l-r),abs(u-d)
                -- Ignore symmetric dots and flat tones during sharpening.
                -- Limit overshoot near hard transitions and thin lettering.
                local val=c
                if dx+dy>=24 and c>8 and c<247 then
                    local lap=4*c-l-r-u-d
                    local amount=min(14,floor(abs(lap)*.125+.5))
                    if lap<0 then val=max(0,c-amount) else val=min(255,c+amount) end
                elseif c>12 and c<210 and dx+dy<24 then
                    -- A lone stroke has light paper two pixels away. Periodic
                    -- stripes return to ink there; isolated dots lack continuity.
                    if l>c+40 and r>c+40 and max(u,d)<c+20 and x>=2 and x<w-2
                        and min(cur[x-2],cur[x+2])>c+32 then val=c-10
                    elseif u>c+40 and d>c+40 and max(l,r)<c+20 and y>=2 and y<h-2
                        and min(older[x],below[stride+x])>c+32 then val=c-10 end
                end
                if pale then val=mild[val] end
                row[x]=val
            end
            older,prev,cur=prev,cur,older
        end
    end
    local function enhanceBB(bb,x0,y0,w,h,quality)
        if bb:getType()~=BB.TYPE_BB8 then return end
        local stride=tonumber(bb.stride)
        if not stride or stride<bb:getWidth() or x0<0 or y0<0
            or x0+w>bb:getWidth() or y0+h>bb:getHeight() then return end
        local ptr=ffi.cast("uint8_t*",bb.data)
        if ptr==nil then return end
        if quality=="detail" then return detail(ptr+y0*stride+x0,stride,w,h) end
        for y=y0,y0+h-1 do
            local row=ptr+y*stride+x0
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
        -- Keep the bounded intermediate for large scans on low-memory devices.
        local dw,dh=fit(w,h,maxW,maxH)
        return render:renderImageData(body,len,false,dw,dh)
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
    local labels={off="原图直出",on="对比增强",detail="线稿精细"}
    local cycle={off="on",on="detail",detail="off"}
    local quality=epref and epref:read("*l") or "on"
    if not labels[quality] then quality="on" end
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
        local detailTimed=false
        local function decode(i,target)
            -- Single-pass high-res decode when cropping to prevent double-scaling softness
            local img=readImage(f,offsets,i,pw,ph,crop)
            if not img then return end
            local iw,ih=img:getWidth(),img:getHeight()
            local sx,sy=0,0
            if crop then
                local ok,scaled=pcall(function()
                    local x,y,w,h=trim(img)
                    local dw,dh=fit(w,h,pw,ph)
                    if w==dw and h==dh then
                        -- Blit the exact rectangle while the owner is alive. A
                        -- viewport copy would include the parent row padding.
                        sx,sy,iw,ih=x,y,w,h
                        return img
                    end
                    local region=img
                    if w~=iw or h~=ih then region=img:viewport(x,y,w,h) end
                    return render:scaleBlitBuffer(region,dw,dh,false)
                end)
                if ok and scaled and scaled~=img then
                    img:free();img=scaled;iw,ih=img:getWidth(),img:getHeight()
                elseif iw>pw or ih>ph then
                    local dw,dh=fit(iw,ih,pw,ph)
                    local good,fallback=pcall(render.scaleBlitBuffer,render,img,dw,dh,false)
                    if good and fallback and fallback~=img then
                        img:free();img=fallback;iw,ih=img:getWidth(),img:getHeight()
                    end
                end
            end
            if iw>pw or ih>ph then img:free();return end
            if not target then frame=frame or BB.new(W,H,BB.TYPE_BB8);target=frame end
            target:fill(white)
            local dx,dy=math.floor((pw-iw)/2),math.floor((ph-ih)/2)
            target:blitFrom(img,dx,dy,sx,sy,iw,ih)
            if quality~="off" then
                local start=os.clock()
                local ok,err=pcall(enhanceBB,target,dx,dy,iw,ih,quality)
                if not ok then
                    target:blitFrom(img,dx,dy,sx,sy,iw,ih)
                    print("[comic] filter skipped",err)
                elseif quality=="detail" and not detailTimed then
                    detailTimed=true
                    print("[comic] detail cpu ms",math.floor((os.clock()-start)*1000+.5),iw,ih,"jit",jit and jit.status() or false)
                end
            end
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
        local function style() return (crop and "trim:" or "full:")..quality end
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
        local jacket=current==first and logicalCopy(frame) or nil
        local function cover()
            if not jacket then
                local tmp=BB.new(W,H,BB.TYPE_BB8)
                local ok,drawn=pcall(decode,first,tmp)
                if ok and drawn and not native then jacket=tmp
                else
                    jacket=logicalCopy(ok and drawn and tmp or frame)
                    tmp:free()
                end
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
        view.nativeComic=native
        function view:paintTo(b)
            if controls.wakePainted then controls.wakePainted() end
            if stats then stats:block("menu",menu==true) end
            if not menu and not paused then ahead:plan(pages[ordinal[current]+1],style()) end
            if native and b==port.canvas then
                if not menu and not toast and not isMarked() then return frame end
                -- Only compose a logical background while showing controls.
                local bg=logicalCopy(frame)
                b:blitFrom(bg,0,0,0,0,W,H)
                bg:free()
            else
                b:blitFrom(frame,0,0,0,0,W,H)
            end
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
                text(b,"画质 · "..labels[quality],648,1614,16,300)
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
            local dir,refreshPage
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
                    ahead:clear()
                    crop=not crop
                    local ok,drawn=pcall(decode,current)
                    if ok and drawn then
                        local out=io.open(cfg,"w")
                        if out then out:write(crop and "trim" or "original");out:close() end
                        message=nil
                    else crop=not crop;message="重绘失败" end
                    refreshPage=ok and drawn
                elseif menu and y>=1565 and x>=480 and x<820 then
                    local previous=quality
                    quality=cycle[quality]
                    ahead:clear()
                    local ok,drawn=pcall(decode,current)
                    if ok and drawn then
                        local out=io.open(enhCfg,"w")
                        local saved=out and out:write(quality)
                        if out and not out:close() then saved=nil end
                        message=nil
                        if not saved then message="本次生效，设置保存失败" end
                        refreshPage=true
                    else quality=previous;message="重绘失败" end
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
                UI:setDirty(self,refreshPage and "full" or "ui",nil,true)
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
