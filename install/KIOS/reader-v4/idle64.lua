-- Kindle powerd alone decides automatic suspend. These callbacks never request sleep.
return function(root,device,controls,UI)
    local stopped,quiet=false,false
    local function stopReceiver()
        if not stopped and not controls.transferBusy and controls.endTransfer then controls.endTransfer() end
    end
    local function rest()
        if stopped or device.screen_saver_mode then return end
        quiet=true
        controls:quiet()
        if controls.care then controls.care:idleLog() end
        if controls.book then pcall(controls.book.save,controls.book,false) end
        if controls.saveComic then controls.saveComic() end
        if controls.endTransfer then UI:scheduleIn(120,stopReceiver) end
        if controls.runtime then controls.runtime:trim(false) end
    end
    local function cancel()
        UI:unschedule(rest);UI:unschedule(stopReceiver)
    end
    local function activity()
        if stopped or device.screen_saver_mode then return end
        if quiet then quiet=false;controls:activeAgain() end
        cancel()
        UI:scheduleIn(60,rest)
    end
    function controls:idleStop()
        stopped=true;quiet=false;cancel()
    end
    function controls:idleResume()
        stopped=false;activity()
    end
    function controls:sleepNow()
        if stopped or device.screen_saver_mode or self.transferBusy or self.usb or self.endTransfer then return false end
        local ok,state=pcall(device.powerd.getPowerdState,device.powerd)
        if not ok or (state~="active" and state~="Active") then return false end
        if self.book then pcall(self.book.save,self.book,false) end
        if self.saveComic then self.saveComic() end
        return pcall(device.powerd.toggleSuspend,device.powerd)
    end
    controls.activity=activity
    UI.event_hook:register("InputEvent",activity)
    activity()
end
