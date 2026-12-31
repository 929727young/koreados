-- Synthetic procfs and process identifiers only; no commands or signals.
local root="install/KIOS/reader-v4/"
local dev,events,procs={}, {}, {}
local now,free,clean,freed,killed,pid=100,160,0,0,0,2000
local ui={scheduleIn=function(_,s,f)events[f]=s end,unschedule=function(_,f)events[f]=nil end,
    getTopmostVisibleWidget=function()return dev end}
local function tick(s)
    for f,t in pairs(events) do if t==s then events[f]=nil;f();return end end
    error("missing timer "..s)
end
local busy=false
local panel={releaseShelf=function()clean=clean+1 end,syncBusy=function()return busy end}
local sys={clock=function()return now end,read=function(p)
    if p=="/proc/meminfo" then
        if free then return "MemTotal: 524288 kB\nMemAvailable: "..(free*1024).." kB\n" end
        return ""
    end
    local n,key=p:match("/proc/(%d+)/(.+)")
    local v=procs[tonumber(n)]
    if not v then return end
    if key=="cmdline" then return v.name.."\0arg\0" end
    return n.." (test process) S "..("1 "):rep(18)..v.born.." 0"
end,spawn=function(cmd)
    pid=pid+1
    procs[pid]={name=cmd:match("^%S+"),born=now}
    return pid
end,stop=function(n)assert(n==pid);killed=killed+1;return true end}
local r=dofile(root.."runtime914.lua")(dev,panel,ui,sys)
assert(r:label():find("160 / 512"))
local bb={new=function()return {free=function()freed=freed+1 end}end}
local cache=dofile(root.."ahead83.lua").new(ui,dev,dev,bb,function()return true end,function(_,f)f();return true end)
panel.book={ahead=cache}
cache:plan(2,"a");tick(.75)
free=91;now=105;cache:plan(3,"a");assert(r.low and not next(events) and clean==1 and freed==1)
free=110;now=110;cache:plan(3,"a");assert(r.low and not next(events))
free=128;now=115;cache:plan(3,"a");tick(.75)
assert(not r.low)
for _,flag in ipairs{"transferBusy","endTransfer","usb"} do
    panel[flag]=true;assert(not r:trim(true));panel[flag]=nil
end
busy=true;assert(not r:trim(true));busy=false
assert(clean==1 and freed==1 and r:trim(true) and clean==2 and freed==2)
panel.comicAhead=cache;panel.book=nil
cache:plan(2,"a");tick(.75);assert(r:trim(false) and freed==3)
free=nil;assert(r:label():find("未知"))
assert(r:launch("phone","/phone"," book"));panel.endTransfer=true
now=500;r.audit();assert(killed==0)
panel.endTransfer=nil;r:closed();now=511;r.audit();assert(killed==0)
now=513;tick(13);assert(killed==1)
r.audit();assert(killed==1);procs[pid]=nil
assert(r:launch("cloud","/cloud"," close"))
assert(not r:launch("cloud","/cloud",""))
procs[pid].born=now+1;now=now+92;tick(92)
assert(killed==1 and not r.workers.cloud)
assert(r:launch("cloud","/cloud",""));procs[pid].name="/other";now=now+92;tick(92)
assert(killed==1 and not r.workers.cloud)
assert(r:launch("cloud","/cloud",""));busy=true;now=now+92;tick(92)
assert(killed==1)
busy=false;r.audit();assert(killed==2)
procs[pid]=nil;assert(r:launch("cloud","/cloud",""));r:suspend();assert(not next(events))
print("PASS memory pressure and recovery, idle, manual, USB, busy transfer, delayed cleanup, PID reuse and sleep")
