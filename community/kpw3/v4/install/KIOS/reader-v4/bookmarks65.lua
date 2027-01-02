-- Cross-book bookmark index shared by the EPUB reader, the comic reader
-- and the control-center "all bookmarks" page.  Per-book bookmark files
-- (.marks / .cbm) stay canonical; this index only adds timestamps and the
-- book path needed to list bookmarks from every book in one place.
local M = {}

local ok_lfs, lfs = pcall(require, "libs/libkoreader-lfs")
if not ok_lfs then ok_lfs, lfs = pcall(require, "lfs") end

function M.mtime(path)
    if ok_lfs and lfs and path then
        local a = lfs.attributes(path)
        return a and a.modification
    end
end

local function enc(s)
    s = tostring(s or "")
    return (s:gsub("[%%\t\r\n|\\]", function(c)
        return string.format("%%%02X", c:byte())
    end))
end

local function dec(s)
    return (tostring(s or ""):gsub("%%(%x%x)", function(h)
        return string.char(tonumber(h, 16))
    end))
end

local function idxpath(root) return root .. "/books/bookmarks65.tsv" end

function M.recordKey(r)
    return tostring(r.kind) .. "|" .. tostring(r.bid) .. "|" .. tostring(r.key)
end

local function parse(line)
    local ts, kind, bid, page, key, path, label =
        line:match("^(%d+)\t([^\t]+)\t([^\t]+)\t([^\t]*)\t([^\t]+)\t([^\t]*)\t(.*)$")
    if not ts or #ts>11 or #bid~=16 or not bid:match("^%x+$") then return nil end
    path=dec(path)
    if not (path:match("^/mnt/us/book/") or path:match("^/mnt/us/documents/"))
        or path:find("/../",1,true) or path:find("[%c]") then return nil end
    local ext=(path:match("%.([^.]+)$") or ""):lower()
    if kind=="comic" then
        if ext~="mobi" or not key:match("^%d+$") then return nil end
    elseif kind~="epub" or not key:match("^/") or not ({epub=true,mobi=true,azw=true,azw3=true})[ext] then return nil end
    return {
        ts = tonumber(ts) or 0,
        kind = kind,
        bid = bid,
        page = tonumber(page) or 0,
        key = key,
        path = path,
        label = dec(label),
    }
end

local function serial(r)
    return table.concat({
        tostring(math.floor(r.ts or 0)),
        tostring(r.kind),
        tostring(r.bid),
        tostring(r.page or 0),
        tostring(r.key),
        enc(r.path),
        enc(r.label or ""),
    }, "\t")
end

function M.load(root)
    local out = {}
    local f = io.open(idxpath(root), "rb")
    if not f then return out end
    for rawline in f:lines() do
        local line = rawline:gsub("\r$", "")
        if #line > 0 then
            local r = parse(line)
            if r then out[#out + 1] = r end
        end
    end
    f:close()
    return out
end

function M.save(root, recs)
    table.sort(recs, function(a, b)
        if a.ts ~= b.ts then return a.ts > b.ts end
        return M.recordKey(a) < M.recordKey(b)
    end)
    local lines = {}
    for _, r in ipairs(recs) do lines[#lines + 1] = serial(r) end
    local content = #lines > 0 and (table.concat(lines, "\n") .. "\n") or ""
    local sync = dofile(root .. "/sync41.lua")
    return sync.atomic_write(idxpath(root), content)
end

function M.upsert(root, rec)
    local recs = M.load(root)
    local k = M.recordKey(rec)
    local found = false
    for i, r in ipairs(recs) do
        if M.recordKey(r) == k then
            recs[i] = rec
            found = true
            break
        end
    end
    if not found then recs[#recs + 1] = rec end
    return M.save(root, recs)
end

function M.removeIndex(root, kind, bid, key)
    local k = kind .. "|" .. bid .. "|" .. key
    local recs = M.load(root)
    local out = {}
    local removed = false
    for _, r in ipairs(recs) do
        if M.recordKey(r) == k then removed = true else out[#out + 1] = r end
    end
    if removed then return M.save(root, out) end
    return false
end

-- Keep the global index in sync with one EPUB's current bookmark list.
-- items: array of { xp=..., page=..., title=... }.
function M.reconcileEpub(root, bid, path, items, fallbackTs)
    local recs = M.load(root)
    local existing = {}
    for _, r in ipairs(recs) do
        if r.kind == "epub" and r.bid == bid then existing[r.key] = r end
    end
    local base = tonumber(fallbackTs) or os.time()
    local changed = false
    local seen = {}
    for i, it in ipairs(items) do
        local key = it.xp
        if key and #key > 0 then
            seen[key] = true
            local label = tostring(it.title or "")
            local r = existing[key]
            if not r then
                r = {
                    ts = base - i + 1,
                    kind = "epub",
                    bid = bid,
                    page = tonumber(it.page) or 0,
                    key = key,
                    path = path,
                    label = label,
                }
                recs[#recs + 1] = r
                changed = true
            else
                local page = tonumber(it.page) or 0
                if r.page ~= page or r.path ~= path or r.label ~= label then
                    r.page, r.path, r.label = page, path, label
                    changed = true
                end
            end
        end
    end
    local out = {}
    for _, r in ipairs(recs) do
        if r.kind == "epub" and r.bid == bid and not seen[r.key] then
            changed = true
        else
            out[#out + 1] = r
        end
    end
    if changed then M.save(root, out) end
    return changed
end

-- Keep the global index in sync with one comic's current bookmark pages.
-- pages: array of page ordinals (numbers).
function M.reconcileComic(root, bid, path, pages, fallbackTs)
    local recs = M.load(root)
    local existing = {}
    for _, r in ipairs(recs) do
        if r.kind == "comic" and r.bid == bid then existing[r.key] = r end
    end
    local base = tonumber(fallbackTs) or os.time()
    local changed = false
    local seen = {}
    for i, n in ipairs(pages) do
        local page = tonumber(n)
        if page then
            local key = tostring(page)
            seen[key] = true
            local label = "第 " .. page .. " 页"
            local r = existing[key]
            if not r then
                r = {
                    ts = base - i + 1,
                    kind = "comic",
                    bid = bid,
                    page = page,
                    key = key,
                    path = path,
                    label = label,
                }
                recs[#recs + 1] = r
                changed = true
            elseif r.page ~= page or r.path ~= path or r.label ~= label then
                r.page, r.path, r.label = page, path, label
                changed = true
            end
        end
    end
    local out = {}
    for _, r in ipairs(recs) do
        if r.kind == "comic" and r.bid == bid and not seen[r.key] then
            changed = true
        else
            out[#out + 1] = r
        end
    end
    if changed then M.save(root, out) end
    return changed
end

-- Delete one bookmark everywhere: global index plus the book's own file.
function M.removeStore(root, rec)
    if not rec or not rec.path or not rec.bid or not rec.key then return false end
    local sync=dofile(root.."/sync41.lua")
    if sync.book_id(rec.path)~=rec.bid then return false end
    local path=root.."/books/"..rec.bid
    local keep,hit={},false
    if rec.kind=="epub" then
        local marks=dofile(root.."/marks.lua")
        for _,xp in ipairs(marks.load(path..".marks")) do
            if xp==rec.key then hit=true else keep[#keep+1]=xp end
        end
        if hit and not marks.save(path..".marks",keep) then return false end
    elseif rec.kind=="comic" then
        local f=io.open(path..".cbm","rb")
        if not f then return false end
        for line in f:lines() do
            if tonumber(line) and tonumber(line)==tonumber(rec.key) then hit=true else keep[#keep+1]=line end
        end
        f:close()
        if hit and not sync.atomic_write(path..".cbm",#keep>0 and table.concat(keep,"\n").."\n" or "") then return false end
    end
    return hit and M.removeIndex(root,rec.kind,rec.bid,rec.key)
end

-- Return every bookmark sorted by time, with bookmarks of the currently
-- open book given a modest recency boost ("本书优先").
function M.list(root, opts)
    opts = opts or {}
    local recs = M.load(root)
    local bonus = opts.bonus or (6 * 3600)
    for _, r in ipairs(recs) do
        r.same = opts.bid ~= nil and r.kind == opts.kind and r.bid == opts.bid
        r.score = (tonumber(r.ts) or 0) + (r.same and bonus or 0)
    end
    table.sort(recs, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        if a.ts ~= b.ts then return a.ts > b.ts end
        return M.recordKey(a) < M.recordKey(b)
    end)
    return recs
end

function M.utf8cut(s, maxbytes)
    s = tostring(s or "")
    if #s <= maxbytes then return s end
    local i = 1
    while i <= #s do
        local b = s:byte(i)
        local len = b < 0x80 and 1 or b < 0xE0 and 2 or b < 0xF0 and 3 or 4
        if i + len - 1 > maxbytes then break end
        i = i + len
    end
    return s:sub(1, i - 1) .. "…"
end

function M.book_title(path)
    local name = (tostring(path or ""):match("([^/\\]+)$")) or ""
    return (name:gsub("%.[^%.]+$", ""))
end

function M.format(recs, maxlen)
    local out = {}
    for _, r in ipairs(recs) do
        local title = M.book_title(r.path)
        local body
        if r.kind == "comic" then
            body = "第 " .. tostring(r.page) .. " 页"
        else
            body = "第 " .. tostring(r.page) .. " 页"
            local ch = r.label or ""
            if ch ~= "" and ch ~= title then body = body .. " · " .. ch end
        end
        local prefix
        if r.same then
            prefix = "本书 · "
        else
            prefix = "《" .. (title ~= "" and title or "未知书名") .. "》 · "
        end
        out[#out + 1] = {
            page = r.page,
            key = r.key,
            xp = r.kind == "epub" and r.key or nil,
            kind = r.kind,
            bid = r.bid,
            path = r.path,
            ts = r.ts,
            same = r.same,
            label = M.utf8cut(prefix .. body, maxlen or 36),
            timestr = os.date("%m-%d %H:%M", tonumber(r.ts) or os.time()),
        }
    end
    return out
end

return M
