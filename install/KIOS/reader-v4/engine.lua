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
            local ok = pcall(cre.registerFont, p)
            if ok then
                registered[face] = p
                return true
            end
        end
    end
    return false
end

try_register("LXGW WenKai", {
    "/mnt/us/KIOS/fonts/LXGWWenKai-Regular.ttf",
    "/mnt/us/fonts/LXGWWenKai-Regular.ttf",
})
try_register("LXGW ZhenKai GB", {
    "./fonts/LXGWZhenKaiGB-Regular.ttf",
    "/mnt/us/fonts/LXGWZhenKaiGB-Regular.ttf",
})

local function resolve_font(face)
    if face and registered[face] then return face end
    return "LXGW WenKai"
end

local function apply_style(d, opts)
    local face = resolve_font(opts.font)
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
    local file = io.open("/mnt/us/KIOS/reader-v4/prose.css","rb")
    local css = file and file:read("*a") or ""
    if file then file:close() end
    d:setStyleSheet("./data/epub.css", css)
    apply_style(d, opts)
    if mark then mark("configured") end
    assert(d:loadDocument(book, false), "EPUB load failed: " .. tostring(book))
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
    has_font = function(face) return registered[face] ~= nil end,
    resolve_font = resolve_font,
}
