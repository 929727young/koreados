-- Adaptive delayed, RAM-only lookahead per settled page. A scheduled callback
-- runs on the UI loop, never as a wake alarm or a second document instance.
local M={}
local function enoughMemory()
    local f=io.open("/proc/meminfo","r")
    if not f then return true end
    local text=f:read(1024) or "";f:close()
    local kb=tonumber(text:match("MemAvailable:%s*(%d+)"))
    return not kb or kb>=65536
end
function M.new(ui,device,view,bb,active,render,following)
    local cache={hits=0,draws=0}
    local spare,nextPage,variant,ready,waiting
    local extra,second,deep,extraHits=nil,nil,nil,0
    local function drop()
        if deep then ui:unschedule(deep);deep=nil end
        if extra then extra:free();extra=nil end
        second=nil
    end
    local function ample(m)
        return following and m and m.available and m.available>=384*1024 and not m.pressure and not m.low
    end
    local maxCPU=0
    local function cancel()
        drop()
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
        if not ample(memory) then drop() end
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
            if not ok or not ample(memory) or maxCPU>320 then return end
            local n=following(page)
            if not n then return end
            local function later()
                if deep~=later then return end
                deep=nil
                if device.screen_saver_mode or ui:getTopmostVisibleWidget()~=view or not active(n,key,2) then return end
                memory:sample(true)
                if not ample(memory) then return end
                local start=os.clock()
                local success,done=pcall(render,n,function()
                    extra=bb.new(1272,1696,bb.TYPE_BB8)
                    return extra
                end)
                maxCPU=math.max(maxCPU,math.floor((os.clock()-start)*1000))
                if success and done and extra then
                    second=n;self.draws=self.draws+1
                else drop() end
            end
            deep=later
            ui:scheduleIn(.65,later)
        end
        waiting=run
        ui:scheduleIn(ample(memory) and .38 or .75,run)
    end
    function cache:take(page,key,front)
        if second and variant==key and (page==nextPage or page==second) and ample(device.kiosMemory) then
            local result
            if page==second then
                result=extra;extra=nil;second=nil;self:clear()
            else
                if ready then result=spare elseif spare then spare:free() end
                spare,nextPage,ready=extra,second,true
                second,extra=nil,nil
            end
            extraHits=extraHits+1
            if result then self.hits=self.hits+1;front:free() end
            return result
        end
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
        if extraHits>0 then print("[ahead926] promoted",extraHits) end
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
    local function active(n,key,offset)
        return s.mode=="read" and n==s.page+(offset or 1) and key==s:renderKey() and allowed()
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
    return M.new(ui,device,view,bb,active,render,function(n) if n<s.count then return n+1 end end)
end
return M
