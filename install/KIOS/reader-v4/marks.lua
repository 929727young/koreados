local M = {}

local MAX_BYTES = 4096
local MAX_COUNT = 100
local CHUNK_SIZE = 8192
local IS_WINDOWS = package.config:sub(1, 1) == "\\"

local tmp_seq = 0

local function is_valid_xp(s)
    if type(s) ~= "string" then
        return false
    end
    local len = #s
    if len == 0 or len > MAX_BYTES then
        return false
    end
    if s:byte(1) ~= 47 then -- '/'
        return false
    end
    if s:find("[%z\1-\31\127]") ~= nil then
        return false
    end
    return true
end

local function is_valid_page(page)
    return type(page) == "number"
        and page == page
        and page ~= math.huge
        and page ~= -math.huge
        and page >= 1
        and math.floor(page) == page
end

local function sanitize_list(list)
    local out = {}
    local seen = {}
    local n = 0
    for i = 1, #list do
        local xp = list[i]
        if is_valid_xp(xp) and not seen[xp] then
            seen[xp] = true
            n = n + 1
            out[n] = xp
            if n >= MAX_COUNT then
                break
            end
        end
    end
    return out
end

function M.load(path)
    if type(path) ~= "string" or path == "" then
        return {}
    end
    local f = io.open(path, "rb")
    if not f then
        return {}
    end

    local out = {}
    local seen = {}
    local n = 0
    local buf = ""
    local skip_line = false

    local function push_line(line)
        if #line > 0 and line:byte(#line) == 13 then -- strip trailing '\r'
            line = line:sub(1, -2)
        end
        if is_valid_xp(line) and not seen[line] then
            seen[line] = true
            n = n + 1
            out[n] = line
            return n >= MAX_COUNT
        end
        return false
    end

    while true do
        local chunk = f:read(CHUNK_SIZE)
        if not chunk then
            if not skip_line and #buf > 0 then
                push_line(buf)
            end
            break
        end

        local data = (#buf > 0) and (buf .. chunk) or chunk
        local pos = 1
        local done = false

        while true do
            local nl = data:find("\n", pos, true)
            if nl then
                if not skip_line then
                    if push_line(data:sub(pos, nl - 1)) then
                        done = true
                        break
                    end
                end
                skip_line = false
                pos = nl + 1
            else
                if not skip_line then
                    local rem = data:sub(pos)
                    if #rem > MAX_BYTES + 1 then
                        skip_line = true
                        buf = ""
                    else
                        buf = rem
                    end
                else
                    buf = ""
                end
                break
            end
        end

        if done then
            break
        end
    end

    f:close()
    return out
end

function M.save(path, list)
    if type(path) ~= "string" or path == "" then
        return nil, "invalid path"
    end
    if type(list) ~= "table" then
        return nil, "invalid list"
    end

    local clean = sanitize_list(list)
    local payload = (#clean > 0) and (table.concat(clean, "\n") .. "\n") or ""

    tmp_seq = tmp_seq + 1
    local tmp = string.format("%s.tmp.%d.%d", path, os.time(), tmp_seq)

    local f, err = io.open(tmp, "wb")
    if not f then
        return nil, err or "open tmp failed"
    end

    local ok, werr = true, nil
    if #payload > 0 then
        ok, werr = f:write(payload)
    end
    if ok then
        ok, werr = f:flush()
    end
    local cok, cerr = f:close()
    if not ok then
        os.remove(tmp)
        return nil, werr or "write failed"
    end
    if not cok then
        os.remove(tmp)
        return nil, cerr or "close failed"
    end

    local rok, rerr = os.rename(tmp, path)
    if rok then
        return true
    end

    if IS_WINDOWS then
        local bak = tmp .. ".bak"
        local had_bak = os.rename(path, bak)
        local rok2, rerr2 = os.rename(tmp, path)
        if rok2 then
            if had_bak then
                os.remove(bak)
            end
            return true
        end
        if had_bak then
            os.rename(bak, path)
        end
        os.remove(tmp)
        return nil, rerr2 or rerr or "rename failed"
    end

    os.remove(tmp)
    return nil, rerr or "rename failed"
end

function M.pages(list, resolve)
    if type(list) ~= "table" or type(resolve) ~= "function" then
        return {}
    end

    local clean = sanitize_list(list)
    local rows = {}
    local n = 0

    for i = 1, #clean do
        local xp = clean[i]
        local ok, page = pcall(resolve, xp)
        if ok and is_valid_page(page) then
            n = n + 1
            rows[n] = { xp = xp, page = page, _idx = i }
        end
    end

    table.sort(rows, function(a, b)
        if a.page ~= b.page then
            return a.page < b.page
        end
        return a._idx < b._idx
    end)

    for i = 1, n do
        rows[i]._idx = nil
    end

    return rows
end

return M
