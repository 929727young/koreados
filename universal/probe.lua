-- Only read the six-character prefix; never print it or persist identifiers.
-- Resolve the code through this device's KOReader definitions without loading
-- "device" (loading it would take ownership of input and display resources).
local f=assert(io.open("/proc/usid","r"))
local prefix=f:read(6) or ""
f:close()
if #prefix~=6 or prefix:find("[^A-Z0-9]") then os.exit(1) end
local old=prefix:match("^[B9]")
local code=old and prefix:sub(3,4) or prefix:sub(4,6)
local field=old and "kindle_devcode" or "kindle_devcode_v2"
local path="frontend/device/kindle/device.lua"
local file=assert(io.open(path))
local source=file:read("*a")
file:close()
local supported={
    KindleVoyage="KV",
    KindlePaperWhite3="KPW3",KindlePaperWhite4="PW4",
    KindlePaperWhite5="PW5",KindlePaperWhite5SE="PW5SE",
    KindlePaperWhite6="PW6",KindleBasic4="Basic4",KindleBasic5="Basic5",
}
local found
source=source:gsub("%-%-[^\n]*","")
for key,entries in source:gmatch("local%s+([%w_]+_set)%s*=%s*Set%s*(%b{})") do
    if entries:find('"'..code..'"',1,true) then
        local model=source:match("%f[%w_]"..key.."%s*%[%s*"..field.."%s*%]%s*then%s+return%s+(%w+)")
        if found or not supported[model] then os.exit(1) end
        found=supported[model]
    end
end
if not found then os.exit(1) end
print(found)
