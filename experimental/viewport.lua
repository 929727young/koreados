-- The PW6 layout stays in logical pixels. KOReader owns the physical screen.
local W,H = 1272,1696
local models = {
    KindleVoyage={1072,1448,"KV"},
    KindlePaperWhite3={1072,1448,"KPW3"},
    KindlePaperWhite4={1072,1448,"PW4"},
    KindlePaperWhite5={1236,1648,"PW5"},
    KindlePaperWhite5SE={1236,1648,"PW5 SE"},
    KindleBasic4={1072,1448,"Basic 4"},
    KindleBasic5={1072,1448,"Basic 5"},
}
local floor,ceil = math.floor,math.ceil
local function copy(t)
    local c={}
    for k,v in pairs(t) do c[k]=v end
    return setmetatable(c,getmetatable(t))
end
local function open(device,native,BB,Geom)
    local w,h=device.screen:getWidth(),device.screen:getHeight()
    local profile=models[device.model]
    print("[viewport]",device.model,w,h)
    assert(profile and profile[1]==w and profile[2]==h,"Unsupported model or orientation")
    local render=require("ui/renderimage")
    local port={nativeComic=true,w=w,h=h,label=profile[3],canvas=BB.new(W,H,BB.TYPE_BB8)}
    device.kiosPort=port
    function port:pageKeys(view,blocked,rtl)
        if device.model~="KindleVoyage" then return end
        local original=view.onKeyPress
        function view:onKeyPress(key)
            local name=key and key.key
            local forward=name=="LPgFwd" or name=="RPgFwd"
            if not forward and name~="LPgBack" and name~="RPgBack" then
                if original then return original(self,key) end
                return false
            end
            if device.screen_saver_mode or native:getTopmostVisibleWidget()~=self or blocked() then return true end
            local west=forward~=(rtl and rtl() or false)
            return self:onGesture{ges="swipe",direction=west and "west" or "east",pos={x=w/2,y=h/2}}
        end
    end
    port.canvas:fill(BB.COLOR_WHITE)
    function port:present(src,bb,rect)
        local frame=assert(render:scaleBlitBuffer(src,w,h,false))
        assert(frame~=src,"Expected scaled frame")
        local x,y=0,0
        if rect then x,y=rect.x,rect.y end
        local ok,msg=pcall(bb.blitFrom,bb,frame,x,y,x,y,rect and rect.w or w,rect and rect.h or h)
        frame:free()
        if not ok then error(msg) end
    end
    function port:gesture(g)
        if not g then return g end
        local result=copy(g)
        for _,key in ipairs({"pos","start_pos","end_pos","relative"}) do
            local p=g[key]
            if p and p.x and p.y then
                local q=copy(p)
                local offset=key=="relative" and 0 or 0.5
                q.x=floor((p.x+offset)*W/w+0.5-offset)
                q.y=floor((p.y+offset)*H/h+0.5-offset)
                result[key]=q
            end
        end
        if g.distance then
            local vertical=g.direction=="north" or g.direction=="south"
            result.distance=g.distance*(vertical and H/h or W/w)
        end
        -- Two-finger span is a length in physical pixels, just like distance.
        if type(g.span)=="number" then result.span=g.span*(W/w+H/h)/2 end
        return result
    end
    local function region(widget,r)
        if not r or (widget~="all" and not (widget and widget._testViewport)) then return r end
        local x,y=math.max(0,floor(r.x*w/W)),math.max(0,floor(r.y*h/H))
        local right=math.min(w,ceil((r.x+r.w)*w/W))
        local bottom=math.min(h,ceil((r.y+r.h)*h/H))
        if right<=x or bottom<=y then return nil end
        return Geom:new{x=x,y=y,w=right-x,h=bottom-y}
    end
    -- Keep native dialogs and UIManager internals in device coordinates.
    local ui=setmetatable({}, {__index=function(t,k)
        local f=native[k]
        if type(f)~="function" then return f end
        local call=function(_,...) return f(native,...) end
        rawset(t,k,call)
        return call
    end})
    function ui:show(widget,mode,r,...)
        local paint,gesture=rawget(widget,"paintTo"),rawget(widget,"onGesture")
        if paint and gesture and not widget._testViewport then
            widget._testViewport=true
            widget.paintTo=function(self,bb,...)
                local page=paint(self,port.canvas,...)
                if self.nativeComic and page then
                    bb:blitFrom(page,0,0,0,0,w,h)
                    return
                end
                port:present(port.canvas,bb,region(self,self.dimen))
            end
            widget.onGesture=function(self,g,...)
                return gesture(self,port:gesture(g),...)
            end
        end
        return native:show(widget,mode,region(widget,r),...)
    end
    function ui:setDirty(widget,mode,r,...)
        return native:setDirty(widget,mode,region(widget,r),...)
    end
    function ui:close(widget,mode,r,...)
        return native:close(widget,mode,region(widget,r),...)
    end
    port.ui=ui
    return port
end
return {open=open}
