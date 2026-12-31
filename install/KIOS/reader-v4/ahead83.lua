-- One delayed, RAM-only lookahead per settled page. A scheduled callback
-- runs on the UI loop, never as a wake alarm or a second document instance.
local M={}
local function enoughMemory()
    local f=io.open("/proc/meminfo","r")
    if not f then return true end
    local text=f:read(1024) or "";f:close()
    local kb=tonumber(text:match("MemAvailable:%s*(%d+)"))
    return not kb or kb>=65536
end
function M.new(ui,device,view,bb,active,render)
    local cache={hits=0,draws=0}
    local spare,nextPage,variant,ready,waiting
    local maxCPU=0
    local function cancel()
        if waiting then ui:unschedule(waiting);waiting=nil end
    end
    function cache:clear()
        cancel()
        if spare then spare:free();spare=nil end
        nextPage,variant,ready,self.checked=nil,nil,false,false
    end
    function cache:plan(page,key)
        if not page then self:clear();return end
        local memory=device.kiosMemory
        if memory then
            memory:sample()
            if memory.low then self:clear();return end
        end
        if nextPage==page and variant==key and (ready or waiting or self.checked) then return end
        cancel()
        nextPage,variant,ready,self.checked=page,key,false,false
        local function run()
            if waiting~=run then return end
            waiting=nil
            if device.screen_saver_mode or ui:getTopmostVisibleWidget()~=view or not active(page,key) then return end
            self.checked=true
            if memory then memory:sample(true) end
            if (memory and memory.low) or (not memory and not enoughMemory()) then self:clear();return end
            local function buffer()
                spare=spare or bb.new(1272,1696,bb.TYPE_BB8)
                return spare
            end
            local started=os.clock()
            local ok,drawn=pcall(render,page,buffer)
            maxCPU=math.max(maxCPU,math.floor((os.clock()-started)*1000))
            if ok and drawn and spare then
                ready=true;self.draws=self.draws+1
            else
                if spare then spare:free();spare=nil end
                if not ok then print("[ahead] skipped",drawn) end
            end
        end
        waiting=run
        ui:scheduleIn(.75,run)
    end
    function cache:take(page,key,front)
        cancel()
        if ready and page==nextPage and variant==key then
            local result=spare
            spare=front;ready=false;nextPage=nil
            self.hits=self.hits+1
            return result
        end
        self:clear()
    end
    function cache:close()
        self:clear()
        if self.draws>0 then print("[ahead] used/prepared",self.hits,self.draws,"peak cpu ms",maxCPU) end
    end
    return cache
end

-- Avoid rendering text-only pages speculatively. Ambiguous image-only and
-- final pages may have no distinct end pointer, so keep them eligible.
local function illustrated(d,page,count)
    if page>=count or not d.getPageXPointer or not d.getHTMLFromXPointers then return true end
    local a,b=d:getPageXPointer(page),d:getPageXPointer(page+1)
    if not a or not b or a=="" or b=="" or a==b then return true end
    local html=d:getHTMLFromXPointers(a,b,0x1001)
    if not html or html=="" then return true end
    local lower=html:lower()
    return lower:find("<img",1,true) or lower:find("<image",1,true) or lower:find("<svg",1,true)
        or lower:find("background-image",1,true) or lower:find("<object",1,true)
end
function M.epub(s,bb,ui,device,view,allowed)
    local d=s.doc
    local function active(n,key)
        return s.mode=="read" and n==s.page+1 and key==s:renderKey() and allowed()
    end
    local function render(n,buffer)
        if d:getCurrentPage()~=s.page then return end
        local checked,hasImage=pcall(illustrated,d,n,s.count)
        if checked and not hasImage then return end
        local saved=d:getXPointer()
        if not saved or saved=="" then return end
        local dest=buffer()
        local ok=pcall(function()
            d:gotoPage(n)
            assert(d:getCurrentPage()==n)
            d:drawCurrentPage(dest,false,s.night,true,false)
        end)
        local restored=pcall(d.gotoXPointer,d,saved)
        if not restored or d:getCurrentPage()~=s.page then d:gotoPage(s.page) end
        return ok and d:getCurrentPage()==s.page
    end
    return M.new(ui,device,view,bb,active,render)
end
return M
