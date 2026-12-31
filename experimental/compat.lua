-- The optional Go helpers require Linux 3.2+. Keep local EPUBs available without them.
local M={}
function M.supportsHelpers(release)
    local major,minor=(release or ""):match("^(%d+)%.(%d+)")
    return major~=nil and (tonumber(major)>3 or (major=="3" and tonumber(minor)>=2))
end
function M.init(device)
    local f=io.open("/proc/sys/kernel/osrelease","r")
    local release=f and f:read("*l")
    if f then f:close() end
    device.kiosLegacy=not M.supportsHelpers(release)
    print("[compat] kernel",release,"local-only",device.kiosLegacy)
end
function M.scan(lfs)
    local rows={}
    local function walk(base)
        for name in lfs.dir(base) do
            if not name:match("^%.") and not name:find("[%c]") and name~="dictionaries"
                and not name:lower():match("%.sdr$") then
                local path=base.."/"..name
                local mode=lfs.symlinkattributes(path,"mode")
                if mode=="directory" then
                    local ok=pcall(walk,path)
                    if not ok then print("[compat] skipped inaccessible directory") end
                elseif mode=="file" and name:lower():match("%.epub$") then
                    rows[#rows+1]={Path=path,Rank=0,Pct=-1}
                end
            end
        end
    end
    for _,base in ipairs({"/mnt/us/book","/mnt/us/documents"}) do
        if lfs.symlinkattributes(base,"mode")=="directory" then walk(base) end
    end
    table.sort(rows,function(a,b) return a.Path<b.Path end)
    for i,r in ipairs(rows) do r.order=i end
    print("[compat] local EPUBs",#rows)
    return rows
end
return M
