-- Standalone CREngine loader for the KIOS reader.
-- Fonts are discovered from KOReader's own font folder (/mnt/us/koreader/fonts,
-- which is ./fonts because KIOS runs with the KOReader directory as cwd).
require("setupkoenv")
local cre = require("libs/libkoreader-cre")
local bb = require("ffi/blitbuffer")

local cache = os.getenv("PW6_CACHE")
if cache and cache ~= "" then
    cre.initCache(cache, 48 * 1024 * 1024, true, 8)
end

local ok_lfs, lfs = pcall(require, "libs/libkoreader-lfs")
if not ok_lfs then ok_lfs, lfs = pcall(require, "lfs") end

local FONT_DIR = "/mnt/us/koreader/fonts"
local FONT_REL = "./fonts/"
local CATALOG_PATH = "/mnt/us/KIOS/reader-v4/fonts65.tsv"
local DEFAULT_FACE = "LXGW WenKai"
local DEFAULT_REL = "LXGWWenKai-Regular.ttf"
local BUNDLED="/mnt/us/KIOS/fonts/LXGWWenKai-Regular.ttf"

local function file_exists(p)
    local f = io.open(p, "rb")
    if f then f:close(); return true end
    return false
end

local registered = {}
local function register_path(p)
    if registered[p] then return true end
    local ok, res = pcall(cre.registerFont, p)
    if ok and res ~= false then
        registered[p] = true
        return true
    end
    return false
end

local function norm(s)
    s = tostring(s or ""):gsub("\\", "/")
    s = s:gsub("^%./", "")
    s = s:gsub("^/mnt/us/koreader/", "")
    s = s:gsub("^fonts/", "")
    s = s:gsub("^/+", "")
    return s
end

-- Recursively scan the KOReader font folder for usable text fonts.
local function scan()
    local out = {}
    if not (ok_lfs and lfs and lfs.dir and lfs.attributes) then return out end
    local function walk(abs, rel,depth)
        if depth>12 then return end
        -- LuaFileSystem returns (iterator, directory_object); the generic for
        -- needs both, otherwise LuaJIT aborts with "directory metatable expected".
        local ok, iter, dir_obj = pcall(lfs.dir, abs)
        if not ok or type(iter) ~= "function" then return end
        local names = {}
        for n in iter, dir_obj do
            if n ~= "." and n ~= ".." and n:sub(1, 1) ~= "." then
                names[#names + 1] = n
            end
        end
        if type(dir_obj) == "userdata" and dir_obj.close then pcall(dir_obj.close, dir_obj) end
        table.sort(names)
        for _, n in ipairs(names) do
            local p = abs .. "/" .. n
            local r = rel == "" and n or (rel .. "/" .. n)
            local mode = (lfs.symlinkattributes or lfs.attributes)(p, "mode")
            if mode == "directory" then
                -- Skip variant folders KOReader itself never registers as text faces.
                if n ~= "urw" and n ~= "nerdfonts" then walk(p, r,depth+1) end
            elseif mode == "file" then
                local low = n:lower()
                if low:match("%.ttf$") or low:match("%.otf$") or low:match("%.ttc$") then
                    local a = lfs.attributes(p)
                    out[#out + 1] = {
                        rel = r,
                        size = a and a.size or 0,
                        mtime = a and math.floor(a.modification or 0) or 0,
                    }
                end
            end
        end
    end
    walk(FONT_DIR, "",0)
    -- Top-level fonts first (where the main CJK fonts live), then subfolders.
    table.sort(out, function(a, b)
        local ca, cb = 0, 0
        for _ in a.rel:gmatch("/") do ca = ca + 1 end
        for _ in b.rel:gmatch("/") do cb = cb + 1 end
        if ca ~= cb then return ca < cb end
        return a.rel < b.rel
    end)
    return out
end

local function hash(s)
    local h = 2166136261
    for i = 1, #s do
        h = ((h * 16777619) + s:byte(i)) % 4294967296
    end
    return string.format("%08x", h) .. "#" .. #s
end

local function signature(files)
    local t = {}
    for _, f in ipairs(files) do
        t[#t + 1] = f.rel .. ":" .. f.size .. ":" .. f.mtime
    end
    return hash(table.concat(t, "|"))
end

local function read_cache(sig)
    local f = io.open(CATALOG_PATH, "rb")
    if not f then return nil end
    local head = f:read("*l")
    if head ~= ("v2\t" .. sig) then f:close(); return nil end
    local rows = {}
    for rawline in f:lines() do
        local line = rawline:gsub("\r$", "")
        local rel, face, label = line:match("^([^\t]+)\t([^\t]+)\t(.+)$")
        if rel and face and not rel:find("%.%.") and not rel:match("^/") and not face:find("[?%c|]") then
            rows[#rows + 1] = { rel = rel, face = face, label = label }
        end
    end
    f:close()
    if #rows == 0 then return nil end
    return rows
end

local function write_cache(sig, rows)
    local out = { "v2\t" .. sig }
    for _, r in ipairs(rows) do
        out[#out + 1] = r.rel .. "\t" .. r.face .. "\t" .. r.label
    end
    local f = io.open(CATALOG_PATH, "wb")
    if f then
        f:write(table.concat(out, "\n") .. "\n")
        f:close()
    end
end

local function build_catalog(files, sig)
    for _, f in ipairs(files) do register_path(FONT_REL .. f.rel) end
    local map = {}
    local ok, faces = pcall(cre.getFontFaces)
    if ok and type(faces) == "table" then
        for _, face in ipairs(faces) do
            local got, fn = pcall(cre.getFontFaceFilenameAndFaceIndex, face)
            if got and fn then map[norm(fn)] = face end
        end
    end
    local function face_for(rel)
        local key = norm(FONT_REL .. rel)
        if map[key] then return map[key] end
        for k, v in pairs(map) do
            if k == key or k:sub(-(#key + 1)) == ("/" .. key) then return v end
        end
    end
    local posOf = {}
    for pos, f in ipairs(files) do posOf[f.rel] = pos end
    local weights = {
        regular = true, normal = true, book = true, medium = true, light = true,
        thin = true, bold = true, heavy = true, black = true, italic = true,
        oblique = true, semibold = true, demibold = true,
        extralight = true, extrabold = true, condensed = true,
        ["常规"] = true, ["常规体"] = true, ["粗体"] = true, ["细体"] = true,
        ["中等"] = true, ["中粗"] = true,
    }
    local function weight_score(stem)
        local low = stem:lower()
        if low:find("regular", 1, true) or stem:find("常规", 1, true) or low:find("normal", 1, true) then
            return 4
        elseif low:find("medium", 1, true) or low:find("book", 1, true) then
            return 3
        elseif low:find("light", 1, true) or low:find("thin", 1, true) then
            return 2
        elseif low:find("bold", 1, true) or low:find("heavy", 1, true)
            or low:find("black", 1, true) or low:find("italic", 1, true)
            or low:find("oblique", 1, true) then
            return 1
        end
        return 2.5
    end
    local function stem_of(rel)
        return (rel:match("([^/]+)$") or rel):gsub("%.[^%.]+$", "")
    end
    local function family_key(rel)
        local dir = rel:match("^(.*)/") or ""
        local base = stem_of(rel)
        for _ = 1, 4 do
            local head, tok = base:match("^(.*)[%s_%-]+([^%s_%-]+)$")
            if head and head ~= "" and weights[tok:lower()] then
                base = head
            else
                break
            end
        end
        if base == "" then base = stem_of(rel) end
        return dir .. "|" .. base:lower()
    end
    -- Group files by family-looking stem so that a family with Regular /
    -- Light / Bold files resolves to its Regular file while listing once.
    local mapRelFace = {}
    local mapped = {}
    for _, f in ipairs(files) do
        local face = face_for(f.rel)
        if face and not face:find("[?%c|]") and not face:find("�") and #face<=128 then
            mapRelFace[f.rel] = face
            mapped[#mapped + 1] = { rel = f.rel, face = face }
        end
    end
    local siblings = {}
    for _, f in ipairs(files) do
        local k = family_key(f.rel)
        siblings[k] = siblings[k] or {}
        siblings[k][#siblings[k] + 1] = f.rel
    end
    local chosen, order = {}, {}
    for _, m in ipairs(mapped) do
        local face = m.face
        local k = family_key(m.rel)
        local bestRel, bestScore = m.rel, weight_score(stem_of(m.rel))
        for _, rel in ipairs(siblings[k] or {}) do
            local otherFace = mapRelFace[rel]
            if (not otherFace or otherFace == face) then
                local sc = weight_score(stem_of(rel))
                if sc > bestScore then bestRel, bestScore = rel, sc end
            end
        end
        local cur = chosen[face]
        local pos = posOf[bestRel] or posOf[m.rel] or 0
        if not cur then
            chosen[face] = { rel = bestRel, face = face, label = stem_of(bestRel), pos = pos }
            order[#order + 1] = face
        elseif bestScore > cur.score then
            cur.rel, cur.label, cur.score, cur.pos = bestRel, stem_of(bestRel), bestScore, pos
        end
        chosen[face].score = chosen[face].score or bestScore
    end
    local rows = {}
    for _, face in ipairs(order) do
        local r = chosen[face]
        rows[#rows + 1] = { rel = r.rel, face = r.face, label = r.label, pos = r.pos }
    end
    table.sort(rows, function(a, b) return (a.pos or 0) < (b.pos or 0) end)
    for _, r in ipairs(rows) do r.pos = nil end
    write_cache(sig, rows)
    return rows
end

local catalog, by_face, by_rel
local function load_catalog()
    if catalog then return catalog end
    local files = scan()
    if #files == 0 then
        catalog, by_face, by_rel = {}, {}, {}
        return catalog
    end
    local sig = signature(files)
    local rows = read_cache(sig)
    if rows then
        local exists={}
        for _,file in ipairs(files) do exists[file.rel]=true end
        for _,row in ipairs(rows) do
            if not exists[row.rel] then rows=nil;break end
        end
    end
    if not rows then rows = build_catalog(files, sig) end
    catalog, by_face, by_rel = rows, {}, {}
    for _, r in ipairs(rows) do
        by_face[r.face] = r
        by_rel[r.rel] = r
    end
    return catalog
end

local function ensure_catalog()
    if not catalog then
        local ok=pcall(load_catalog)
        if not ok then
            local item={face=DEFAULT_FACE,rel=DEFAULT_REL,label=DEFAULT_FACE}
            catalog,by_face,by_rel={item},{[DEFAULT_FACE]=item},{[DEFAULT_REL]=item}
            print("[font] catalog unavailable")
        end
    end
    return catalog
end

local function has_font(face)
    if not face then return false end
    if face == DEFAULT_FACE then return file_exists(FONT_DIR .. "/" .. DEFAULT_REL) or file_exists(BUNDLED) end
    ensure_catalog()
    return by_face[face] ~= nil
end

local function resolve_font(face)
    if face == DEFAULT_FACE and (register_path(FONT_REL .. DEFAULT_REL) or register_path(BUNDLED)) then
        return face
    end
    ensure_catalog()
    if face then
        local row = by_face[face]
        if row and register_path(FONT_REL .. row.rel) then return face end
    end
    local d = by_face[DEFAULT_FACE]
    if not d then
        for _, r in ipairs(catalog) do
            if r.rel == DEFAULT_REL then d = r; break end
        end
    end
    if d and register_path(FONT_REL .. d.rel) then return d.face end
    if (register_path(FONT_REL .. DEFAULT_REL) or register_path(BUNDLED)) then return DEFAULT_FACE end
    return DEFAULT_FACE
end

local function list_fonts()
    ensure_catalog()
    return catalog
end

local function prefer(face)
    if cre.setAsPreferredFontWithBias then pcall(cre.setAsPreferredFontWithBias,face,1+128*5+256*5) end
end
local levels={10,15,18,21,24,27,30,33,36,39,41,43}
local function gamma(n)
    if cre.setGammaIndex then pcall(cre.setGammaIndex,levels[n] or 15) end
end
local function apply_style(d,opts)
    local face=resolve_font(opts.font)
    prefer(face)
    if not pcall(d.setStringProperty,d,"font.face.default",face) then
        pcall(d.setStringProperty,d,"font.face.default",resolve_font(DEFAULT_FACE))
    end
    d:setFontSize(opts.size or 48)
    pcall(d.setIntProperty,d,"font.face.base.weight",400+100*(opts.weight or 0))
    pcall(d.setDefaultInterlineSpace,d,opts.spacing or 120)
    for _,side in ipairs{"left","right","top","bottom"} do
        pcall(d.setIntProperty,d,"crengine.page.margin."..side,opts.margin or 70)
    end
    gamma(opts.contrast)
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
    apply_style(d,opts)
    if mark then mark("loaded") end
    if cache and cache ~= "" then print("cache present", d:hasCacheFile()) end
    d:renderDocument()
    if mark then mark("layout") end
    return d
end

return {
    open = open,
    apply = apply_style, gamma=gamma,
    bb = bb,
    has_font = has_font,
    resolve_font = resolve_font,
    list_fonts = list_fonts,
}
