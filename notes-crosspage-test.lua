-- Unit tests for cross-page EPUB text highlighting (notes65.lua):
-- 1. Single-page highlight, save, cancel, and existing highlight delete with note confirmation.
-- 2. Dragging to bottom-right / top-left corner auto-flips page with anti-runaway corner pause.
-- 3. "跨页续划" mode: auto-turns next page, tap/drag to set or adjust endpoint across 2+ pages,
--    swipe & prev/next buttons without losing selection, and unified multi-page underline render.

local json = dofile(assert(arg[1]))
package.loaded["dkjson"] = json
package.loaded["ffi/blitbuffer"] = { COLOR_BLACK = 0, COLOR_WHITE = 255, COLOR_GRAY = 128 }

-- Synthetic 3-page document with ordered XPointers (p1_1..p1_3, p2_1..p2_3, p3_1..p3_2).
local tokens = {
    { xp = "/p1/1", page = 1, text = "第一页开头", x0 = 100, y0 = 120, x1 = 420, y1 = 170 },
    { xp = "/p1/2", page = 1, text = "第一页中段", x0 = 100, y0 = 700, x1 = 460, y1 = 750 },
    { xp = "/p1/3", page = 1, text = "跨页句前半", x0 = 600, y0 = 1380, x1 = 1100, y1 = 1430 },
    { xp = "/p2/1", page = 2, text = "第二页续文", x0 = 100, y0 = 140, x1 = 500, y1 = 190 },
    { xp = "/p2/2", page = 2, text = "第二页中句", x0 = 100, y0 = 600, x1 = 520, y1 = 650 },
    { xp = "/p2/3", page = 2, text = "第二页结尾", x0 = 500, y0 = 1380, x1 = 1080, y1 = 1430 },
    { xp = "/p3/1", page = 3, text = "第三页收尾", x0 = 100, y0 = 140, x1 = 520, y1 = 190 },
    { xp = "/p3/2", page = 3, text = "第三页后段", x0 = 100, y0 = 520, x1 = 520, y1 = 570 },
}
local xp_idx = {}
for i, t in ipairs(tokens) do xp_idx[t.xp] = i end

local function make_env()
    local cur_page = 1
    local function token_at(x, y, nearest)
        local best, best_d
        for _, t in ipairs(tokens) do
            if t.page == cur_page then
                if x >= t.x0 and x <= t.x1 and y >= t.y0 and y <= t.y1 then return t end
                if nearest then
                    local cx, cy = (t.x0 + t.x1) / 2, (t.y0 + t.y1) / 2
                    local dist = math.abs(x - cx) + math.abs(y - cy)
                    if not best_d or dist < best_d then best, best_d = t, dist end
                end
            end
        end
        return best
    end

    local doc = {}
    function doc:gotoPage(p) cur_page = p end
    function doc:getCurrentPage() return cur_page end
    function doc:isXPointerInDocument(xp) return xp_idx[xp] ~= nil end
    function doc:getPageFromXPointer(xp) return tokens[xp_idx[xp]].page end
    function doc:compareXPointers(a, b)
        local ia, ib = xp_idx[a], xp_idx[b]
        if not (ia and ib) then return nil end
        if ia < ib then return 1 elseif ia > ib then return -1 else return 0 end
    end
    function doc:getTextFromXPointers(a, b, draw1, draw2)
        assert(draw1 == false and draw2 == false, "must not mutate CRE internal draw selection")
        local ia, ib = xp_idx[a], xp_idx[b]
        if not (ia and ib) or ia > ib then return "" end
        local parts = {}
        for i = ia, ib do parts[#parts + 1] = tokens[i].text end
        return table.concat(parts, "")
    end
    function doc:getTextFromPositions(x0, y0, x1, y1, draw1, draw2)
        assert(draw1 == false and draw2 == false)
        local t0 = token_at(x0, y0, false)
        local t1 = token_at(x1, y1, false)
        if not (t0 and t1) then return nil end
        local ia, ib = xp_idx[t0.xp], xp_idx[t1.xp]
        if ia > ib then ia, ib = ib, ia end
        return {
            pos0 = tokens[ia].xp,
            pos1 = tokens[ib].xp,
            text = self:getTextFromXPointers(tokens[ia].xp, tokens[ib].xp, false, false),
        }
    end
    function doc:getNearestWordFromPosition(x, y, dir)
        assert(dir == 0, "expected DIR_ANY=0")
        local t = token_at(x, y, true)
        if not t then return nil end
        return { pos0 = t.xp, pos1 = t.xp, text = t.text }
    end
    function doc:getWordBoxesFromPositions(a, b)
        local ia, ib = xp_idx[a], xp_idx[b]
        if not (ia and ib) then return {} end
        local out = {}
        for i = ia, ib do
            local t = tokens[i]
            if t.page == cur_page then
                out[#out + 1] = { x0 = t.x0, y0 = t.y0, x1 = t.x1, y1 = t.y1 }
            end
        end
        return out
    end

    local saved_raw
    local orig_open = io.open
    local orig_rename = os.rename
    local files = {}
    io.open = function(p, m)
        if m and m:find("w") then
            return {
                write = function(self, s) files[p] = s; return true end,
                close = function() return true end,
            }
        end
        if files[p] then
            return { read = function() return files[p] end, close = function() end }
        end
        return nil, "no such file", 2
    end
    os.rename = function(a, b)
        files[b] = files[a]; files[a] = nil
        saved_raw = files[b]
        return true
    end

    local N = dofile("install/KIOS/reader-v4/notes65.lua")("testroot")
    local s = {
        doc = doc, page = 1, count = 3, turns = 0, layout65 = 1,
        chapter_title = function(_, p) return "第" .. (p or cur_page) .. "章" end,
    }
    N:bind("/mnt/us/book/demo.epub", s)

    local function paint()
        local rects, labels = {}, {}
        local b = { paintRect = function(_, x, y, w, h, c) rects[#rects + 1] = { x = x, y = y, w = w, h = h, c = c } end }
        local function middle(_, txt, cx, cy) labels[#labels + 1] = { text = txt, x = cx, y = cy } end
        s:paintNotes(b, middle, false, false)
        return rects, labels
    end

    local function cleanup()
        io.open = orig_open
        os.rename = orig_rename
    end

    return N, s, doc, paint, function() return saved_raw end, cleanup
end

-- Test 1: Method 2 ("跨页续划") across 3 pages + endpoint adjustment + swipe + save + render on all 3 pages.
do
    local N, s, doc, paint, get_saved, cleanup = make_env()
    local used, dirty = s:selectGesture({ ges = "hold", pos = { x = 700, y = 1400 } })
    assert(used and dirty == true and s:selecting())
    used, dirty = s:selectGesture({ ges = "hold_release", pos = { x = 700, y = 1400 } })
    assert(used and dirty == true and not s:selecting())

    local _, labels = paint()
    local saw_extend = false
    for _, l in ipairs(labels) do if l.text == "跨页续划" then saw_extend = true end end
    assert(saw_extend, "selection bar must show 跨页续划 button")

    -- Tap "跨页续划" -> locks page 1 anchor and auto-turns to page 2!
    used, dirty = s:selectGesture({ ges = "tap", pos = { x = 636, y = 1640 } })
    assert(used and dirty == "partial" and s.page == 2 and s:selecting())

    -- Tap second word on page 2 -> merges page 1..page 2 middle.
    used, dirty = s:selectGesture({ ges = "tap", pos = { x = 200, y = 620 } })
    assert(used and dirty == true and s.page == 2)

    -- Realize we went too far: re-tap first word on page 2 -> shrinks cleanly back to /p2/1!
    used, dirty = s:selectGesture({ ges = "tap", pos = { x = 200, y = 160 } })
    assert(used and dirty == true)

    -- Swipe left ("west") to page 3 without losing selection!
    used, dirty = s:selectGesture({ ges = "pan_release", pos = { x = 400, y = 800 } }, false, "west")
    assert(used and dirty == "partial" and s.page == 3 and s:selecting())

    -- Tap first word on page 3 (with slight miss handled by nearest word!)
    used, dirty = s:selectGesture({ ges = "tap", pos = { x = 200, y = 160 } })
    assert(used and dirty == true)

    -- Tap "保存划线" on extending bar (x >= 954, y >= 1540)
    used, dirty = s:selectGesture({ ges = "tap", pos = { x = 1100, y = 1650 } })
    assert(used and dirty == true and not s:selecting())

    local list = N.data["/mnt/us/book/demo.epub"]
    assert(list and #list == 1)
    assert(list[1].pos0 == "/p1/3" and list[1].pos1 == "/p3/1")
    assert(list[1].text == "跨页句前半第二页续文第二页中句第二页结尾第三页收尾", "got: " .. list[1].text)
    assert(list[1].chapter == "第1章")
    assert(get_saved() ~= nil)

    -- Verify saved cross-page underline renders on page 1, page 2, and page 3!
    for p = 1, 3 do
        doc:gotoPage(p); s.page = p
        local rects = paint()
        local underlines = 0
        for _, r in ipairs(rects) do if r.h == 3 then underlines = underlines + 1 end end
        assert(underlines >= 1, "expected underline on page " .. p)
    end
    cleanup()
end

-- Test 2: Method 1 (corner auto-flip during hold_pan) + corner pause guard + backward flip!
do
    local N, s, doc, paint, _, cleanup = make_env()
    -- Start hold on page 1 middle (outside corner -> cornerArmed=true)
    local used, dirty = s:selectGesture({ ges = "hold", pos = { x = 200, y = 720 } })
    assert(used and dirty == true)
    -- Drag to bottom-right corner -> auto-flips to page 2 and pauses sampling while in corner!
    used, dirty = s:selectGesture({ ges = "hold_pan", pos = { x = 1160, y = 1560 } })
    assert(used and dirty == "partial" and s.page == 2)
    -- Staying inside bottom-right corner must NOT flip to page 3 or grab page 2 bottom!
    used, dirty = s:selectGesture({ ges = "hold_pan", pos = { x = 1180, y = 1580 } })
    assert(used and dirty == false and s.page == 2)
    local _, labels = paint()
    assert(#labels == 1 and labels[1].text:find("已翻至第 2 页", 1, true), "expected corner flip hint")
    -- Move finger out of corner to top word on page 2 -> smoothly extends highlight to /p2/1!
    used, dirty = s:selectGesture({ ges = "hold_pan", pos = { x = 220, y = 160 } })
    assert(used and dirty == true and s.page == 2)
    -- Release & save!
    used, dirty = s:selectGesture({ ges = "hold_release", pos = { x = 220, y = 160 } })
    assert(used and dirty == true)
    used, dirty = s:selectGesture({ ges = "tap", pos = { x = 1060, y = 1640 } })
    assert(used and dirty == true)
    local item = N.data["/mnt/us/book/demo.epub"][1]
    assert(item.pos0 == "/p1/2" and item.pos1 == "/p2/1")
    assert(item.text == "第一页中段跨页句前半第二页续文")

    -- Backward corner drag: start on page 2 middle, drag to top-left margin corner -> flips to page 1!
    doc:gotoPage(2); s.page = 2
    s:selectGesture({ ges = "hold", pos = { x = 200, y = 620 } })
    used, dirty = s:selectGesture({ ges = "hold_pan", pos = { x = 80, y = 60 } })
    assert(used and dirty == "partial" and s.page == 1)
    -- Move finger to page 1 last word -> backward order normalized so pos0=/p1/3, pos1=/p2/2!
    s:selectGesture({ ges = "hold_pan", pos = { x = 700, y = 1400 } })
    s:selectGesture({ ges = "hold_release", pos = { x = 700, y = 1400 } })
    s:selectGesture({ ges = "tap", pos = { x = 1060, y = 1640 } })
    local back_item = N.data["/mnt/us/book/demo.epub"][1]
    assert(back_item.pos0 == "/p1/3" and back_item.pos1 == "/p2/2")
    assert(back_item.chapter == "第1章")

    -- Anti-accidental-flip: starting hold inside top-left margin corner on page 2 must NOT flip immediately!
    doc:gotoPage(2); s.page = 2
    s:selectGesture({ ges = "hold", pos = { x = 80, y = 60 } })
    used, dirty = s:selectGesture({ ges = "hold_pan", pos = { x = 110, y = 80 } })
    assert(s.page == 2, "must not flip when drag started inside corner")
    s:selectGesture({ ges = "hold_release", pos = { x = 110, y = 80 } })
    cleanup()
end

-- Test 3: Extending mode prev/next buttons, cancel, and existing highlight note-delete confirmation.
do
    local N, s, doc, paint, _, cleanup = make_env()
    -- Create and save a single-page highlight, attach a note, tap underline to confirm delete.
    s:selectGesture({ ges = "hold", pos = { x = 200, y = 140 } })
    s:selectGesture({ ges = "hold_release", pos = { x = 200, y = 140 } })
    s:selectGesture({ ges = "tap", pos = { x = 1060, y = 1640 } })
    assert(#N.data["/mnt/us/book/demo.epub"] == 1)
    N:change("/mnt/us/book/demo.epub", N.data["/mnt/us/book/demo.epub"][1], "note", "重要摘录")
    paint() -- populate hits on page 1
    local used, dirty = s:selectGesture({ ges = "tap", pos = { x = 200, y = 150 } })
    assert(used and dirty == true)
    -- First tap on "取消划线" asks confirmation because note exists
    used, dirty = s:selectGesture({ ges = "tap", pos = { x = 954, y = 1640 } })
    assert(used and dirty == true and #N.data["/mnt/us/book/demo.epub"] == 1)
    -- Second tap deletes it
    used, dirty = s:selectGesture({ ges = "tap", pos = { x = 954, y = 1640 } })
    assert(used and dirty == true and N.data["/mnt/us/book/demo.epub"] == nil)

    -- Test extending mode prev/next buttons and cancel button
    doc:gotoPage(1); s.page = 1
    s:selectGesture({ ges = "hold", pos = { x = 700, y = 1400 } })
    s:selectGesture({ ges = "hold_release", pos = { x = 700, y = 1400 } })
    s:selectGesture({ ges = "tap", pos = { x = 636, y = 1640 } }) -- enters extending -> page 2
    assert(s.page == 2)
    used, dirty = s:selectGesture({ ges = "tap", pos = { x = 477, y = 1648 } }) -- ‹ 上页 -> page 1
    assert(used and dirty == "partial" and s.page == 1)
    used, dirty = s:selectGesture({ ges = "tap", pos = { x = 795, y = 1648 } }) -- 下页 › -> page 2
    assert(used and dirty == "partial" and s.page == 2)
    used, dirty = s:selectGesture({ ges = "tap", pos = { x = 159, y = 1648 } }) -- 取消
    assert(used and dirty == true and not s:selecting() and N.data["/mnt/us/book/demo.epub"] == nil)
    cleanup()
end

print("PASS cross-page EPUB highlights: corner auto-flip, 跨页续划 3-page span, endpoint adjust, backward merge, note confirm")
