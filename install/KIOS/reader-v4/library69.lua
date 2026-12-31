return function(root,controls,text,title,percent,thumb,mobi)
    local BB=require("ffi/blitbuffer")
    local lfs=require("libs/libkoreader-lfs")
    local white,black,gray=BB.COLOR_WHITE,BB.COLOR_BLACK,BB.COLOR_GRAY
    local grid={cache={}}
    local catalog=dofile(root.."/catalog90.lua")
    local file=root.."/library69.mode"
    local f=io.open(file,"r")
    grid.on=not f or f:read("*l")~="list"
    if f then f:close() end
    function grid:reset()
        for _,img in pairs(self.cache) do if img then img:free() end end
        self.cache={}
    end
    function grid:toggle()
        self.on=not self.on
        local out=io.open(file,"w")
        if out then out:write(self.on and "grid" or "list");out:close() end
    end
    local function cover(r)
        if r.Cover then return thumb(r,false) end
        if not r.Path or (r.format~="MOBI" and not r.dir) then return end
        local path=r.Path
        if r.dir then
            local first
            for name in lfs.dir(path) do
                if not name:find("[\r\n]") and not name:match("^%.") and name:lower():match("%.mobi$") and (not first or catalog.less(name,first)) then
                    first=name
                end
            end
            if not first then return end
            path=path.."/"..first
        end
        if lfs.symlinkattributes(path,"mode")=="file" then return mobi(path) end
    end
    function grid:paint(b,r,i)
        local x,y=212+(i%3)*424,401+math.floor(i/3)*516
        local key=r.Path or r.dir
        local img
        if r.Cover then img=thumb(r,false)
        else
            if self.cache[key]==nil then
                local ok,value=pcall(cover,r)
                self.cache[key]=ok and value or false
            end
            img=self.cache[key]
        end
        local w,h=img and img:getWidth() or 249,img and img:getHeight() or 338
        local l,t=x-math.floor(w/2),y+345-h
        if r.dir then
            for j=2,1,-1 do
                b:paintRoundedRect(l+j*10,t-j*9,w,h,white,10)
                b:paintBorder(l+j*10,t-j*9,w,h,2,black,10)
            end
        end
        if img then b:blitFrom(img,l,t,0,0,w,h);b:paintBorder(l,t,w,h,2,gray,6)
        else
            b:paintRoundedRect(l,t,w,h,white,10);b:paintBorder(l,t,w,h,3,black,10)
            b:paintRect(l+17,t+6,2,h-12,gray)
            b:paintRoundedRect(x-31,t+62,74,5,black,2)
            for j,line in ipairs(controls.notes:wrap(r.dir or title(r),5,3)) do
                text(b,line,x+7,t+78+j*45,17,w-45)
            end
            b:paintBorder(x-52,t+266,118,40,2,gray,12)
            text(b,r.dir and "文件夹" or r.format or "EPUB",x+7,t+286,14,108)
        end
        text(b,r.dir or title(r),x,y+396,18,374)
        local sub=r.dir and (r.count and r.count.." 本  ›" or "文件夹  ›") or r.via or r.format or percent(r)
        b:paintBorder(x-92,y+431,184,40,2,gray,13)
        text(b,sub,x,y+451,14,168)
    end
    return grid
end
