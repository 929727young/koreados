-- Reuse the shelf's exact file -> artwork mapping. A title alone is ambiguous.
return function()
    local BB=require("ffi/blitbuffer")
    local paths,cache,order={},{},{}
    local C={}
    function C:clear()
        for _,pic in pairs(cache) do if pic then pic:free() end end
        cache={};order={}
    end
    function C:set(books)
        self:clear()
        paths={}
        for _,row in ipairs(books) do
            local path=row.Cover
            if type(path)=="string" and (path:match("^/mnt/us/KIOS/BookArt/%x+%.jpg$")
                or path:match("^/mnt/us/KIOS/BookArt/%x+%.png$")) then
                paths[row.Path]=path
            end
        end
    end
    local function load(path,w,h)
        local key=w.."x"..h..":"..path
        if cache[key]~=nil then return cache[key] end
        if #order>=9 then
            local stale=table.remove(order,1)
            if cache[stale] then cache[stale]:free() end
            cache[stale]=nil
        end
        local raw
        local ok,pic=pcall(function()
            local render=require("ui/renderimage")
            raw=assert(render:renderImageFile(path,false))
            local iw,ih=raw:getWidth(),raw:getHeight()
            if iw<=0 or ih<=0 then return end
            local scale=math.min(w/iw,h/ih)
            return render:scaleBlitBuffer(raw,math.max(1,math.floor(iw*scale)),math.max(1,math.floor(ih*scale)),false)
        end)
        if raw and raw~=pic then raw:free() end
        cache[key]=ok and pic or false;order[#order+1]=key
        return cache[key]
    end
    function C:paint(b,book,cx,cy,w,h)
        local path=paths[book]
        local pic=path and load(path,w,h)
        if pic then w,h=pic:getWidth(),pic:getHeight()
        else w=math.floor(h*.68) end
        local x,y=math.floor(cx-w/2),math.floor(cy-h/2)
        b:paintRect(x+4,y+4,w,h,BB.COLOR_GRAY)
        b:paintRect(x,y,w,h,BB.COLOR_WHITE)
        if pic then b:blitFrom(pic,x,y,0,0,w,h)
        else
            b:paintRect(x+math.floor(w*.16),y,2,h,BB.COLOR_GRAY)
            b:paintRect(x+math.floor(w*.32),y+math.floor(h*.32),math.floor(w*.5),4,BB.COLOR_BLACK)
            b:paintRect(x+math.floor(w*.32),y+math.floor(h*.44),math.floor(w*.36),3,BB.COLOR_GRAY)
        end
        b:paintBorder(x,y,w,h,2,BB.COLOR_BLACK,0)
        return pic~=nil and pic~=false
    end
    return C
end
