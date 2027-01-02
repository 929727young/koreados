-- Standalone CREngine loader for PW6 v4 reader.
-- Runs from a KOReader runtime directory without ReaderUI, plugins, or heavy patches.
require("setupkoenv")
local cre = require("libs/libkoreader-cre")
local bb = require("ffi/blitbuffer")

local cache = os.getenv("PW6_CACHE")
if cache and cache ~= "" then
    cre.initCache(cache, 48 * 1024 * 1024, true, 8)
end

local function file_exists(p)
    local f = io.open(p, "rb")
    if f then f:close(); return true end
    return false
end

local registered = {}
local function try_register(face, paths)
    for _, p in ipairs(paths) do
        if file_exists(p) then
            local ok,result = pcall(cre.registerFont, p)
            if ok and result~=false then
                registered[face] = p
                return true
            end
        end
    end
    return false
end

try_register("LXGW WenKai", {
    "./fonts/LXGWWenKai-Regular.ttf",
    "/mnt/us/fonts/LXGWWenKai-Regular.ttf",
})
try_register("LXGW ZhenKai GB", {
    "./fonts/LXGWZhenKaiGB-Regular.ttf",
    "/mnt/us/fonts/LXGWZhenKaiGB-Regular.ttf",
})

-- Defer the larger families until selected, including on saved-preference reload.
local optional={
    ["Source Han Serif CN"]={"./fonts/SourceHanSerifCN-Regular.otf"},
    ["Noto Sans CJK SC"]={"./fonts/noto/NotoSansCJKsc-Regular.otf"},
}
local function has_font(face)
    return registered[face]~=nil or (optional[face]~=nil and file_exists(optional[face][1]))
end
local function resolve_font(face)
    if optional[face] and not registered[face] then try_register(face,optional[face]) end
    if face and registered[face] then return face end
    return "LXGW WenKai"
end

local function prefer(face)
    if cre.setAsPreferredFontWithBias then
        pcall(cre.setAsPreferredFontWithBias, face, 1 + 128 * 5 + 256 * 5)
    end
end

local function apply_style(d, opts)
    local face = resolve_font(opts.font)
    prefer(face)
    d:setStringProperty("font.face.default", face)
    d:setFontSize(opts.size or 48)
    if d.setDefaultInterlineSpace then
        d:setDefaultInterlineSpace(opts.spacing or 120)
    end
    local m = opts.margin or 70
    for _, k in ipairs{"left", "right", "top", "bottom"} do
        d:setIntProperty("crengine.page.margin." .. k, m)
    end
end

local function open(book, opts, mark)
    opts = type(opts) == "table" and opts or { size = tonumber(opts) or 48 }
    local d = cre.newDocView(1272, 1696, 1)
    if cache and cache ~= "" then
        d:setIntProperty("crengine.cache.filesize.min", 65536)
    end
    d:setVisiblePageCount(1)
    d:setStringProperty("window.status.line", "1")
    d:setHeaderInfo(0)
    d:setStyleSheet("./data/epub.css", "")
    prefer(resolve_font(opts.font))
    if mark then mark("configured") end
    assert(d:loadDocument(book, false), "EPUB load failed: " .. tostring(book))
    apply_style(d, opts)
    if mark then mark("loaded") end
    if cache and cache ~= "" then print("cache present", d:hasCacheFile()) end
    d:renderDocument()
    if mark then mark("layout") end
    return d
end

return {
    open = open,
    apply = apply_style,
    bb = bb,
    has_font = has_font,
    resolve_font = resolve_font,
}
