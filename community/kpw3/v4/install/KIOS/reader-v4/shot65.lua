-- Screenshot helper shared by the comic and EPUB readers.
-- Trigger: press and hold two fingers simultaneously on diagonal corners
-- (two-finger long press; midpoint near screen center and span near the
-- full screen diagonal).  Also reachable from the control-center 截屏 tile.
local M = {}
local bit = require("bit")

local W, H = 1272, 1696
local CORNER = 300
local SHOT_DIR = "/mnt/us/koreader/screenshots"

local function which_corner(p)
    if not p or not p.x or not p.y then return nil end
    if p.x <= CORNER and p.y <= CORNER then return 1 end
    if p.x >= W - CORNER and p.y <= CORNER then return 2 end
    if p.x <= CORNER and p.y >= H - CORNER then return 3 end
    if p.x >= W - CORNER and p.y >= H - CORNER then return 4 end
    return nil
end
local opposite = { [1] = 4, [2] = 3, [3] = 2, [4] = 1 }

function M.cornerSwipe(sp, ep)
    local a = which_corner(sp)
    if not a then return false end
    return which_corner(ep) == opposite[a]
end

-- Two fingers held simultaneously at opposite corners: the gesture detector
-- reports the midpoint and the distance between the two contacts.  Opposite
-- corners give a midpoint near the screen center and a span close to the
-- screen diagonal; adjacent same-side fingers fail one of the two checks.
function M.twoFingerHold(g)
    if not g or g.ges ~= "two_finger_hold" then return false end
    local p = g.pos
    if not p or not p.x or not p.y then return false end
    local diag = math.sqrt(W * W + H * H)
    local span = tonumber(g.span) or 0
    if span < diag * 0.68 then return false end
    if math.abs(p.x - W / 2) > W * 0.28 then return false end
    if math.abs(p.y - H / 2) > H * 0.30 then return false end
    return true
end

-- CRC32 (PNG chunks)
local crc_table = {}
for i = 0, 255 do
    local c = i
    for _ = 1, 8 do
        if bit.band(c, 1) == 1 then
            c = bit.bxor(bit.rshift(c, 1), 0xEDB88320)
        else
            c = bit.rshift(c, 1)
        end
    end
    crc_table[i] = c
end

local function crc32(s)
    local crc = 0xFFFFFFFF
    local byte = string.byte
    for i = 1, #s do
        local b = byte(s, i)
        crc = bit.bxor(bit.rshift(crc, 8), crc_table[bit.band(bit.bxor(crc, b), 0xFF)])
    end
    return bit.bxor(crc, 0xFFFFFFFF) % 4294967296
end

-- Adler32 (zlib checksum)
local function adler32(s)
    local a, b = 1, 0
    local byte = string.byte
    local n = #s
    local i = 1
    while i <= n do
        local stop = math.min(i + 5551, n)
        for j = i, stop do
            a = a + byte(s, j)
            b = b + a
        end
        a = a % 65521
        b = b % 65521
        i = stop + 1
    end
    return b * 65536 + a
end

local function be32(n)
    n = n % 4294967296
    return string.char(
        math.floor(n / 16777216) % 256,
        math.floor(n / 65536) % 256,
        math.floor(n / 256) % 256,
        n % 256)
end

local function chunk(tag, data)
    local body = tag .. data
    return be32(#data) .. body .. be32(crc32(body))
end

-- Build a grayscale PNG from raw scanline data (each row already prefixed
-- with its filter byte 0x00). Pure Lua, no native PNG library required.
function M.pngFromRaw(raw, w, h)
    local out = { "\120\1" } -- zlib header: deflate, 32K window, no preset dict
    local n = #raw
    local i = 1
    while i <= n do
        local len = math.min(65535, n - i + 1)
        local final = (i + len - 1 >= n) and 1 or 0
        out[#out + 1] = string.char(final, len % 256, math.floor(len / 256),
            255 - (len % 256), 255 - math.floor(len / 256))
        out[#out + 1] = raw:sub(i, i + len - 1)
        i = i + len
    end
    out[#out + 1] = be32(adler32(raw))
    local zlib = table.concat(out)
    local ihdr = be32(w) .. be32(h) .. "\8\0\0\0\0"
    return "\137PNG\r\n\26\n" .. chunk("IHDR", ihdr) .. chunk("IDAT", zlib) .. chunk("IEND", "")
end

local function exists(path)
    local f = io.open(path, "rb")
    if not f then return false end
    local size = f:seek("end")
    f:close()
    return size and size > 0
end

-- Capture the current screen (what the user is looking at) into destdir.
-- Returns absolute path on success, or nil plus a short reason.
function M.capture(device, opts)
    opts = opts or {}
    local dir = opts.dir or SHOT_DIR
    local ok_lfs, lfs = pcall(require, "libs/libkoreader-lfs")
    if ok_lfs and lfs and lfs.attributes then
        if lfs.attributes(dir, "mode") ~= "directory" then pcall(lfs.mkdir, dir) end
    end
    local base = "kios_" .. os.date("%Y-%m-%d_%H%M%S")
    local path, seq = dir .. "/" .. base .. ".png", 1
    while exists(path) do
        seq = seq + 1
        path = dir .. "/" .. base .. "_" .. seq .. ".png"
    end
    local screen = device and device.screen
    local bb = screen and screen.bb
    if not bb then return nil, "屏幕缓冲不可用" end

    -- Fast path: KOReader's native PNG writer (LodePNG).
    local okw = pcall(function() return bb:writePNG(path) end)
    if okw and exists(path) then return path end

    -- Fallback: encode the 8-bit screen buffer ourselves.
    local ok, err = pcall(function()
        local ffi = require("ffi")
        local BB = require("ffi/blitbuffer")
        local w, h = bb:getWidth(), bb:getHeight()
        if bb:getType() ~= BB.TYPE_BB8 then error("unsupported buffer type") end
        if w<1 or h<1 or w>1272 or h>1696 or (bb.getRotation and bb:getRotation()~=0) then error("unsupported orientation") end
        local stride = assert(tonumber(bb.stride))
        if stride<w or stride>4096 or bb.data==nil then error("invalid buffer") end
        local ptr = ffi.cast("uint8_t*", bb.data)
        local rows = {}
        for y = 0, h - 1 do
            rows[y + 1] = "\0" .. ffi.string(ptr + y * stride, w)
        end
        local data = M.pngFromRaw(table.concat(rows), w, h)
        local f = assert(io.open(path, "wb"))
        assert(f:write(data))
        assert(f:close())
    end)
    if ok and exists(path) then return path end
    pcall(os.remove, path)
    return nil, tostring(err or "写入失败")
end

return M
