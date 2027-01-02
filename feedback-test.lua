-- Regression tests for community and real-device feedback fixes in 9.3.8-universal03:
-- 1. engine.lua sets preferred font bias and applies style after loadDocument().
-- 2. comic69.lua rejects text MOBI (>=64 KiB uncompressed PalmDOC text) with "text".
-- 3. desk69.lua routes EPUB/AZW3/AZW and text MOBI to CREngine, and PDF/CBZ to KOReader (rc=42).
-- 4. reader70.lua preserves exit code 42 in its exit allowlist.

local dir = "install/KIOS/reader-v4/"

-- 1. Verify reader70.lua exit code 42 allowlist.
do
    local f = assert(io.open(dir .. "reader70.lua", "rb"))
    local src = f:read("*a")
    f:close()
    assert(src:find("code==42 or code==43", 1, true), "reader70.lua must preserve exit code 42")
end

-- 2. Verify engine.lua font bias and post-loadDocument style application.
do
    local calls = {}
    local function record(name, ...)
        calls[#calls + 1] = { name = name, args = { ... } }
    end
    package.loaded["setupkoenv"] = true
    package.loaded["ffi/blitbuffer"] = {}
    local registered = {}
    local mock_cre = {
        registerFont = function(p)
            registered[p] = true
            return true
        end,
        setAsPreferredFontWithBias = function(face, bias)
            record("prefer", face, bias)
        end,
        newDocView = function()
            return {
                setIntProperty = function(_, k, v) record("int", k, v) end,
                setVisiblePageCount = function() end,
                setStringProperty = function(_, k, v) record("str", k, v) end,
                setHeaderInfo = function() end,
                setStyleSheet = function() record("css") end,
                setFontSize = function(_, sz) record("size", sz) end,
                setDefaultInterlineSpace = function(_, sp) record("spacing", sp) end,
                loadDocument = function(_, book) record("load", book); return true end,
                hasCacheFile = function() return false end,
                renderDocument = function() record("render") end,
            }
        end,
    }
    package.loaded["libs/libkoreader-cre"] = mock_cre
    local orig_open = io.open
    io.open = function(p, m)
        if p == "./fonts/LXGWWenKai-Regular.ttf" or p == "./fonts/SourceHanSerifCN-Regular.otf" then
            return { close = function() end }
        end
        return orig_open(p, m)
    end
    local engine = dofile(dir .. "engine.lua")
    engine.open("/mnt/us/book/sample.epub", { font = "Source Han Serif CN", size = 52, spacing = 135, margin = 55 })
    io.open = orig_open

    local load_idx, render_idx, font_after_load, size_after_load, prefer_count = nil, nil, false, false, 0
    for i, c in ipairs(calls) do
        if c.name == "load" then load_idx = i end
        if c.name == "render" then render_idx = i end
        if c.name == "prefer" and c.args[1] == "Source Han Serif CN" and c.args[2] == 1 + 128 * 5 + 256 * 5 then
            prefer_count = prefer_count + 1
        end
        if load_idx and not render_idx then
            if c.name == "str" and c.args[1] == "font.face.default" and c.args[2] == "Source Han Serif CN" then
                font_after_load = true
            end
            if c.name == "size" and c.args[1] == 52 then
                size_after_load = true
            end
        end
    end
    assert(load_idx and render_idx and load_idx < render_idx, "load must precede render")
    assert(prefer_count >= 2, "expected setAsPreferredFontWithBias before and after loadDocument")
    assert(font_after_load and size_after_load, "style must be applied after loadDocument and before renderDocument")

    -- Also verify graceful fallback if older CREngine lacks setAsPreferredFontWithBias.
    mock_cre.setAsPreferredFontWithBias = nil
    calls = {}
    io.open = function(p, m)
        if p == "./fonts/LXGWWenKai-Regular.ttf" then return { close = function() end } end
        return orig_open(p, m)
    end
    engine.open("/mnt/us/book/sample.epub", { font = "LXGW WenKai", size = 48 })
    io.open = orig_open
    assert(#calls > 0)
end

-- 3. Verify comic69.lua rejects PalmDOC text MOBI (>=64 KiB) with ("text") and accepts comic header.
do
    local function u16(v) return string.char(math.floor(v / 256) % 256, v % 256) end
    local function u32(v)
        return string.char(
            math.floor(v / 16777216) % 256,
            math.floor(v / 65536) % 256,
            math.floor(v / 256) % 256,
            v % 256
        )
    end
    local function make_mobi(text_len)
        local n = 3
        local rec0_off = 78 + n * 8
        local rec1_off = rec0_off + 120
        local rec2_off = rec1_off + 600
        local hdr = string.rep("\0", 60) .. "BOOKMOBI" .. string.rep("\0", 8) .. u16(n)
        local tbl = u32(rec0_off) .. "\0\0\0\0" .. u32(rec1_off) .. "\0\0\0\1" .. u32(rec2_off) .. "\0\0\0\2"
        local rec0 = u16(2) .. u16(0) .. u32(text_len) .. u16(1) .. u16(4096) .. u16(0) .. u16(0)
            .. "MOBI" .. string.rep("\0", 88) .. u32(1) .. string.rep("\0", 8)
        assert(#rec0 == 120)
        local rec1 = string.rep("A", 600)
        local rec2 = string.rep("B", 600)
        return hdr .. tbl .. rec0 .. rec1 .. rec2
    end
    local text_mobi = "feedback_text.mobi"
    local f = assert(io.open(text_mobi, "wb"))
    f:write(make_mobi(90000))
    f:close()

    local nop = function() end
    package.loaded["ui/uimanager"] = { setDirty = nop, show = nop, close = nop }
    package.loaded["ffi/blitbuffer"] = { COLOR_BLACK = 0, COLOR_WHITE = 255, COLOR_GRAY = 128 }
    package.loaded["ui/renderimage"] = {}
    package.loaded["libs/libkoreader-lfs"] = { attributes = function() return "directory" end, mkdir = function() return true end }
    local comic = dofile(dir .. "comic69.lua")(dir:sub(1, -2), {}, {}, {}, function() return {} end)
    local ok, why = comic(text_mobi)
    os.remove(text_mobi)
    assert(ok == false and why == "text", "expected text MOBI rejection, got: " .. tostring(ok) .. "," .. tostring(why))
end

-- 4. Verify desk69.lua openFile routing for EPUB, AZW3, AZW, text MOBI, broken MOBI, PDF, CBZ.
do
    local files = {}
    local nop = function() end
    local rc, opened_path
    package.loaded["libs/libkoreader-lfs"] = {
        dir = function() return nop end,
        attributes = function() return nil end,
        symlinkattributes = function() return nil end,
        mkdir = function() return true end,
    }
    package.loaded["ui/uimanager"] = {
        setDirty = nop, show = nop, close = nop, forceRePaint = nop,
        quit = function(_, c) rc = c end,
    }
    for _, n in ipairs({ "ui/font", "ui/geometry", "ui/widget/container/inputcontainer", "ui/widget/textwidget", "ffi/blitbuffer", "dkjson", "ffi/util", "ui/time" }) do
        package.loaded[n] = { new = function(_, o) return o end }
    end
    local orig_dofile = dofile
    local orig_open = io.open
    io.open = function(p, m)
        if m and m:find("w") then
            return { write = function(self, ...) files[p] = table.concat({ ... }); return self end, close = function() return true end }
        end
        return nil
    end
    dofile = function(p)
        if p:find("comic69") then
            return function()
                return function(path)
                    if path:find("novel", 1, true) then return false, "text" end
                    if path:find("broken", 1, true) then return false end
                    return true
                end
            end
        end
        if p:find("ime72") then return {} end
        if p:find("library69") then return function() return { on = true, reset = nop } end end
        if p:find("home68") then return function() return { active = true, reset = nop, detailOpen = nop } end end
        if p:find("files69") then return function() return { show = nop } end end
        if p:find("download69") then return function() return { inbox = "in", scan = function() return {} end } end end
        if p:find("phone91") then return function() return { stop = nop, active = function() return false end } end end
        return orig_dofile(dir .. p:match("[^/]+$"))
    end
    local controls = { powerGesture = nop, notes = { data = {}, move = function() return true end } }
    local desk = orig_dofile(dir .. "desk69.lua")({}, function(row) opened_path = row.Path end, controls, "lab")
    dofile = orig_dofile

    for _, tc in ipairs({
        { "/mnt/us/book/a.epub", "EPUB" },
        { "/mnt/us/book/b.azw3", "AZW3" },
        { "/mnt/us/book/c.azw", "AZW" },
        { "/mnt/us/documents/novel.mobi", "MOBI" },
    }) do
        opened_path, rc = nil, nil
        desk:openFile(tc[1], tc[2])
        assert(opened_path == tc[1] and rc == nil, "expected CREngine open for " .. tc[1])
    end

    opened_path, rc = nil, nil
    desk:openFile("/mnt/us/documents/broken.mobi", "MOBI")
    assert(opened_path == nil and rc == nil, "broken MOBI must not fall back to CREngine")

    for _, tc in ipairs({
        { "/mnt/us/book/doc.pdf", "PDF" },
        { "/mnt/us/documents/vol.cbz", "CBZ" },
    }) do
        opened_path, rc = nil, nil
        desk:openFile(tc[1], tc[2])
        assert(rc == 42 and files["/var/tmp/pw6lab-reader.lock/book"] == tc[1] .. "\n", "expected KOReader handoff for " .. tc[1])
    end
    io.open = orig_open
end

print("PASS feedback fixes: rc=42, engine font bias/timing, text MOBI detection, AZW/AZW3/PDF/CBZ routing")
