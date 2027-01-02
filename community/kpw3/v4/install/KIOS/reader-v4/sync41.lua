-- Per-book state, global prefs, KOReader .sdr metadata sync, and history.lua sync.
-- Atomic writes everywhere so power loss never corrupts metadata or history.
local M = {}

local ok_lfs, lfs = pcall(require, "libs/libkoreader-lfs")
if not ok_lfs then
    ok_lfs, lfs = pcall(require, "lfs")
end

local IS_WINDOWS = package.config:sub(1, 1) == "\\"
local tmp_seq = 0

local function ensure_dir(path)
    if not path or path == "" then return false end
    if ok_lfs and lfs and lfs.mkdir then
        local attr = lfs.attributes(path, "mode")
        if attr == "directory" then return true end
        local ok = lfs.mkdir(path)
        if ok then return true end
        return lfs.attributes(path, "mode") == "directory"
    end
    return false
end

local function atomic_write(path, content)
    tmp_seq = tmp_seq + 1
    local tmp = string.format("%s.tmp.%d.%d", path, os.time(), tmp_seq)
    local f, err = io.open(tmp, "wb")
    if not f then return nil, err or "open failed" end
    local ok, werr = f:write(content)
    if ok then ok, werr = f:flush() end
    local cok, cerr = f:close()
    if not ok or not cok then
        os.remove(tmp)
        return nil, werr or cerr or "write failed"
    end
    local rok, rerr = os.rename(tmp, path)
    if rok then return true end
    if IS_WINDOWS then
        local bak = tmp .. ".bak"
        local had = os.rename(path, bak)
        local rok2, rerr2 = os.rename(tmp, path)
        if rok2 then
            if had then os.remove(bak) end
            return true
        end
        if had then os.rename(bak, path) end
        os.remove(tmp)
        return nil, rerr2 or rerr
    end
    os.remove(tmp)
    return nil, rerr or "rename failed"
end

-- Stable 16-hex-char hash (dual 32-bit FNV-1a with distinct seeds) for book file paths.
function M.book_id(book_path)
    local h1, h2 = 2166136261, 33554467
    for i = 1, #book_path do
        local b = book_path:byte(i)
        h1 = ((h1 * 16777619) + b) % 4294967296
        h2 = ((h2 * 1315423911) + b + i) % 4294967296
    end
    return string.format("%08x%08x", h1, h2)
end

function M.lua_quote(s)
    local escaped = tostring(s)
        :gsub("\\", "\\\\")
        :gsub('"', '\\"')
        :gsub("\r", "\\r")
        :gsub("\n", "\\n")
        :gsub("\t", "\\t")
    return '"' .. escaped .. '"'
end

function M.lua_unquote(q)
    if type(q) ~= "string" or #q < 2 then return nil end
    if q:sub(1, 1) ~= '"' or q:sub(-1) ~= '"' then return nil end
    local inner = q:sub(2, -2)
    local out = inner:gsub('\\(.)', function(c)
        if c == 'n' then return '\n'
        elseif c == 'r' then return '\r'
        elseif c == 't' then return '\t'
        else return c end
    end)
    return out
end

function M.sdr_dir(book_path)
    local stem = book_path:gsub("%.[^/%.]+$", "")
    return stem .. ".sdr"
end

function M.sdr_meta_path(book_path)
    return M.sdr_dir(book_path) .. "/metadata.epub.lua"
end

function M.read_sdr_xpointer(book_path)
    local f = io.open(M.sdr_meta_path(book_path), "rb")
    if not f then return nil end
    local data = f:read("*a")
    f:close()
    if not data then return nil end
    local q = data:match('%["last_xpointer"%]%s*=%s*(".-")%s*,')
    if not q then return nil end
    local xp = M.lua_unquote(q)
    if xp and #xp > 0 and #xp < 4096 and xp:sub(1, 1) == "/" then
        return xp
    end
    return nil
end

function M.sync_sdr(book_path, xpointer, page, total_pages)
    if type(book_path) ~= "string" or book_path == "" then return nil, "bad book" end
    if type(xpointer) ~= "string" or xpointer:sub(1, 1) ~= "/" then return nil, "bad xp" end
    local pct = math.max(0, math.min(1, (tonumber(page) or 1) / math.max(1, tonumber(total_pages) or 1)))
    local pct_str = string.format("%.6f", pct)
    local xp_q = M.lua_quote(xpointer)
    local meta = M.sdr_meta_path(book_path)

    local f = io.open(meta, "rb")
    if f then
        local data = f:read("*a")
        f:close()
        if not data or not data:find("return%s*{") then
            return nil, "unexpected metadata format"
        end
        local updated = data
        local n1
        updated, n1 = updated:gsub('(%["percent_finished"%]%s*=%s*)([0-9%.eE%+%-]+)(%s*,?)', '%1' .. pct_str .. '%3', 1)
        if n1 == 0 then
            updated = updated:gsub('(return%s*{%s*\r?\n)', '%1    ["percent_finished"] = ' .. pct_str .. ',\n', 1)
        end
        local n2
        updated, n2 = updated:gsub('(%["last_xpointer"%]%s*=%s*)(".-")(%s*,?)', function(pre, _, suf)
            return pre .. xp_q .. suf
        end, 1)
        if n2 == 0 then
            updated = updated:gsub('(return%s*{%s*\r?\n)', function(pre)
                return pre .. '    ["last_xpointer"] = ' .. xp_q .. ',\n'
            end, 1)
        end
        if not updated:find('%["last_xpointer"%]%s*=') or not updated:find('%["percent_finished"%]%s*=') then
            return nil, "unsupported metadata layout"
        end
        if updated == data then return true end
        return atomic_write(meta, updated)
    end

    if ok_lfs and lfs.attributes(meta) then return nil, "metadata unreadable" end
    local dir = M.sdr_dir(book_path)
    if not ensure_dir(dir) then
        return nil, "mkdir sdr failed"
    end
    local body = table.concat({
        "-- " .. meta,
        "return {",
        '    ["doc_pages"] = ' .. tostring(math.max(1, math.floor(tonumber(total_pages) or 1))) .. ",",
        '    ["doc_path"] = ' .. M.lua_quote(book_path) .. ",",
        '    ["last_xpointer"] = ' .. xp_q .. ",",
        '    ["percent_finished"] = ' .. pct_str .. ",",
        "}",
        "",
    }, "\n")
    return atomic_write(meta, body)
end

-- Move or insert book_path at [1] in KOReader's history.lua while preserving all other entries.
function M.sync_history(hist_path, book_path, timestamp)
    if type(hist_path) ~= "string" or hist_path == "" then return nil, "bad hist_path" end
    if type(book_path) ~= "string" or book_path == "" then return nil, "bad book_path" end
    local ts = math.floor(tonumber(timestamp) or os.time())

    local entries = {}
    local header = { "-- ./history.lua", "return {" }
    local tail = { "}", "" }

    local f = io.open(hist_path, "rb")
    if f then
        local raw = f:read("*a")
        f:close()
        if raw and #raw > 0 then
            raw = raw:gsub("\r\n", "\n")
            local lines = {}
            for ln in (raw .. "\n"):gmatch("(.-)\n") do
                lines[#lines + 1] = ln
            end
            local ret_idx = nil
            for i, ln in ipairs(lines) do
                if ln:match("^%s*return%s*{%s*$") then
                    ret_idx = i
                    break
                end
            end
            if not ret_idx then
                return nil, "unexpected history.lua format"
            end
            header = {}
            for i = 1, ret_idx do header[#header + 1] = lines[i] end

            local i = ret_idx + 1
            local end_idx = nil
            while i <= #lines do
                local tr = lines[i]:match("^%s*(.-)%s*$")
                if tr == "}" then
                    end_idx = i
                    break
                end
                local indent = lines[i]:match("^(%s*)%[%d+%]%s*=%s*{%s*$")
                if not indent then
                    return nil, "unexpected entry format at line " .. i
                end
                local body = {}
                local file_val = nil
                i = i + 1
                local closed = false
                while i <= #lines do
                    local ctr = lines[i]:match("^%s*(.-)%s*$")
                    if ctr == "}," or ctr == "}" then
                        closed = true
                        i = i + 1
                        break
                    end
                    local fq = lines[i]:match('^%s*%["file"%]%s*=%s*(".*")%s*,?$')
                    if fq then file_val = M.lua_unquote(fq) end
                    body[#body + 1] = lines[i]
                    i = i + 1
                end
                if not closed then
                    return nil, "unclosed history entry"
                end
                if file_val ~= book_path then
                    entries[#entries + 1] = { indent = indent, body = body }
                end
            end
            if not end_idx then
                return nil, "missing closing brace in history.lua"
            end
            tail = {}
            for j = end_idx, #lines do
                if j < #lines or lines[j] ~= "" then
                    tail[#tail + 1] = lines[j]
                end
            end
        end
    end

    if not f and ok_lfs and lfs.attributes(hist_path) then return nil, "history unreadable" end
    local out = {}
    for _, h in ipairs(header) do out[#out + 1] = h end
    out[#out + 1] = "    [1] = {"
    out[#out + 1] = '        ["time"] = ' .. tostring(ts) .. ","
    out[#out + 1] = '        ["file"] = ' .. M.lua_quote(book_path) .. ","
    out[#out + 1] = "    },"
    for idx, en in ipairs(entries) do
        out[#out + 1] = string.format("%s[%d] = {", en.indent, idx + 1)
        for _, bl in ipairs(en.body) do out[#out + 1] = bl end
        out[#out + 1] = en.indent .. "},"
    end
    for _, tl in ipairs(tail) do out[#out + 1] = tl end

    return atomic_write(hist_path, table.concat(out, "\n") .. "\n")
end

function M.load_prefs(path)
    local p = {
        font = "LXGW WenKai",
        size = 48, weight=0, contrast=2,
        spacing = 120,
        margin = 70,
        anim = true,
        footer = 1,
        night = false,
    }
    local f = io.open(path, "rb")
    if not f then return p end
    for line in f:lines() do
        line = line:gsub("\r$", "")
        local k, v = line:match("^([a-z]+)=(.*)$")
        if k == "font" and type(v) == "string" and #v > 0 and #v <= 128 and not v:find("[\r\n|]") then
            p.font = v
        elseif k=="weight" then
            local n=tonumber(v)
            if n and n>=-1 and n<=4 and n*2%1==0 then p.weight=n end
        elseif k=="contrast" then
            local n=tonumber(v)
            if n and n>=1 and n<=12 and n%1==0 then p.contrast=n end
        elseif k == "size" then
            local n = tonumber(v)
            if n and n >= 36 and n <= 68 then p.size = math.floor(n) end
        elseif k == "spacing" then
            local n = tonumber(v)
            if n and n>=80 and n<=200 then p.spacing = n end
        elseif k == "margin" then
            local n = tonumber(v)
            if n and n>=20 and n<=120 then p.margin = n end
        elseif k == "anim" then
            p.anim = (v ~= "0")
        elseif k == "footer" then
            local n = tonumber(v)
            if n == 1 or n == 2 or n == 3 or n == 4 then p.footer = n end
        elseif k == "night" then
            p.night = (v == "1")
        end
    end
    f:close()
    return p
end

function M.save_prefs(path, p)
    local body = table.concat({
        "font=" .. tostring(p.font or "LXGW WenKai"),
        "weight=" .. tostring(p.weight or 0),
        "contrast=" .. tostring(p.contrast or 2),
        "size=" .. tostring(p.size or 48),
        "spacing=" .. tostring(p.spacing or 120),
        "margin=" .. tostring(p.margin or 70),
        "anim=" .. (p.anim and "1" or "0"),
        "footer=" .. tostring(p.footer or 1),
        "night=" .. (p.night and "1" or "0"),
        "",
    }, "\n")
    return atomic_write(path, body)
end

function M.load_book_xp(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local xp = f:read("*l")
    f:close()
    if xp then
        xp = xp:gsub("\r$", "")
        if #xp > 0 and #xp < 4096 and xp:sub(1, 1) == "/" then
            return xp
        end
    end
    return nil
end

function M.save_book_xp(path, xp)
    if type(xp) ~= "string" or xp:sub(1, 1) ~= "/" then return nil, "bad xp" end
    return atomic_write(path, xp .. "\n")
end

function M.choose_xp(localxp, sdrxp, localmtime, sdrmtime, valid)
    local a,b=sdrxp,localxp
    if type(localmtime)=="number" and type(sdrmtime)=="number" and localmtime>sdrmtime then
        a,b=localxp,sdrxp
    end
    local function check(p)
        if not p then return end
        local ok, usable=pcall(valid,p)
        if ok and usable then return p end
    end
    return check(a) or check(b)
end

function M.resume(pos_path,book,valid)
    local meta=M.sdr_meta_path(book)
    local function mtime(p)
        if ok_lfs then return lfs.attributes(p,"modification") end
    end
    return M.choose_xp(M.load_book_xp(pos_path),M.read_sdr_xpointer(book),mtime(pos_path),mtime(meta),valid)
end

M.ensure_dir = ensure_dir
M.atomic_write=atomic_write
return M
