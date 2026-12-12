local NS = ...

-- ============================================================
-- MISSING BUFFS: OUT-OF-COMBAT PACKING (#1149)
-- DandersFrames/Features/Auras.lua  MissingPack (+ layoutMissingStrip)
-- ------------------------------------------------------------
-- The real code is lifted out of Auras.lua and run against stubbed aura/unit APIs.
--   present   any rank of a tracked buff counts; the own-blessing cell only counts yours;
--             a secret / failed read is "can't tell" (nil)
--   packFrame missing cells first, present after, strip sized for the missing count;
--             ANY unanswerable read aborts with the layout untouched; no-op in combat,
--             in test mode, and when nothing changed
--   reset     back to fixed slots
--   request   one coalesced timer, none in combat
-- ✗ nothing about the container itself -- the badges are read in game.
-- ============================================================

print("-- Missing buffs: out-of-combat packing")

local src = df_file_source("Features/Auras.lua"):gsub("\r\n", "\n")
local a = src:find("local function missingBadgeSizeFor(db)", 1, true)
local b = src:find("function MissingPack:OnUnitAura", 1, true)
check(a ~= nil and b ~= nil and a < b, "source: the packing section is locatable")
if not (a and b) then return end

local SECRET = setmetatable({}, { __tostring = function() return "SECRET" end })
local W = {}
local DFns = { auraLayoutVersion = 1 }
function DFns:GetFrameDB() return W.db end
function DFns:SnapPointToPixelGrid() end
function DFns:DebugActive() return false end
function DFns:Debug() end

local env = setmetatable({
    DF = DFns,
    MISSING_BADGE_SIZE = 24, MISSING_BADGE_GAP = 2,
    missingAnimSpill = function() return W.spill or 0 end,
    InCombatLockdown = function() return W.combat == true end,
    issecretvalue = function(v) return v == SECRET end,
    UnitExists = function(u) return u ~= nil end,
    UnitIsVisible = function() return W.visible ~= false end,
    C_UnitAuras = { GetUnitAuraBySpellID = function(unit, id)
        W.calls = W.calls + 1
        if W.errorOn == id then error("boom") end
        local a = W.auras[unit] and W.auras[unit][id]
        return a
    end },
    C_Timer = { After = function(d, fn) W.timers[#W.timers + 1] = fn end },
}, { __index = _G })

local chunk = assert(loadstring(src:sub(a, b - 1) .. "\nreturn MissingPack, layoutMissingStrip"))
setfenv(chunk, env)
local MP, layoutStrip = chunk()

local function reset(t)
    W.combat, W.visible, W.errorOn, W.spill = t.combat, t.visible, t.errorOn, t.spill
    W.auras = t.auras or {}
    W.calls = 0
    W.timers = {}
    W.db = t.db or { missingBuffIconEnabled = true, missingBuffIconAnchor = "CENTER", missingBuffIconSize = 20 }
    DFns.testMode, DFns.raidTestMode = nil, nil
end

-- A fake handle / strip / frame that records geometry.
local function fakeCell()
    local h = { points = 0 }
    function h:ClearAllPoints() self.x = nil end
    function h:SetPoint(_, _, _, x) self.x = x; self.points = self.points + 1 end
    return h
end
local function fakeFrame(unit, tracked)
    local strip = { sets = 0 }
    function strip:SetSize(w, h) self.w = w; self.sets = self.sets + 1 end
    function strip:SetScale() end
    function strip:ClearAllPoints() end
    function strip:SetPoint(anchor) self.anchor = anchor end
    function strip:SetFrameLevel() end
    local cells = {}
    for i = 1, #tracked do cells[tracked[i][2]] = fakeCell() end
    local frame = { unit = unit, missingBuffStrip = strip, missingFactory = cells, dfMissingTracked = tracked }
    function frame:GetFrameLevel() return 10 end
    return frame, strip, cells
end
local function slotOf(cells, key, pitch) return cells[key].x / pitch end

-- Four tracked buffs, the first with several ranks (Forever shape).
local TRACKED = {
    { { 1243, 1244, 1245 }, "fort" },
    { 1459, "int" },
    { 6673, "shout" },
    { { 1126, 5232 }, "motw" },
}
local SIZE, PITCH = 20, 22

-- ---- present(): ranks, own-only, secret, error ------------------------------------
do
    reset({ auras = { party1 = { [1245] = {} } } })
    eq(MP.present("party1", TRACKED[1]), true, "present: a later rank of the buff counts")
    eq(MP.present("party1", TRACKED[2]), false, "present: no id on the unit = missing")
    reset({ auras = { party1 = { [1459] = SECRET } } })
    eq(MP.present("party1", TRACKED[2]), nil, "present: a secret answer = can't tell")
    reset({ errorOn = 1244 })
    eq(MP.present("party1", TRACKED[1]), nil, "present: an API error = can't tell")
    local own = { { 19740, 19834 }, "bless", filter = "HELPFUL|PLAYER" }
    reset({ auras = { party1 = { [19834] = { isFromPlayerOrPlayerPet = false } } } })
    eq(MP.present("party1", own), false, "present: another paladin's blessing doesn't satisfy your own-blessing cell")
    reset({ auras = { party1 = { [19834] = { isFromPlayerOrPlayerPet = true } } } })
    eq(MP.present("party1", own), true, "present: ...yours does")
    reset({ auras = { party1 = { [19740] = { sourceUnit = "player" } } } })
    eq(MP.present("party1", own), true, "present: sourceUnit fallback when the flag is absent")
    reset({ auras = { party1 = { [19740] = { isFromPlayerOrPlayerPet = SECRET } } } })
    eq(MP.present("party1", own), nil, "present: a secret caster flag = can't tell")
end

-- ---- packFrame: one missing of four packs onto the anchor ---------------------------
do
    reset({ auras = { party1 = { [1244] = {}, [1459] = {}, [5232] = {} } } })   -- shout missing
    local frame, strip, cells = fakeFrame("party1", TRACKED)
    MP.packFrame(frame)
    eq(frame.dfMissingPackedCount, 1, "pack: one missing")
    eq(slotOf(cells, "shout", PITCH), 0, "pack: the missing cell moves to slot 0")
    eq(strip.w, SIZE, "pack: the strip is sized for ONE cell, so CENTER centres it")
    eq(strip.anchor, "CENTER", "pack: the strip keeps its anchor")
    eq(slotOf(cells, "fort", PITCH) .. "," .. slotOf(cells, "int", PITCH) .. "," .. slotOf(cells, "motw", PITCH),
       "1,2,3", "pack: present cells park after the missing ones (a mid-combat drop shows next to them)")

    -- nothing changed -> no re-place
    local before = cells.fort.points
    MP.packFrame(frame)
    eq(cells.fort.points, before, "pack: an unchanged answer moves nothing")

    -- two missing, in tracked order
    W.auras.party1[1459] = nil
    MP.packFrame(frame)
    eq(frame.dfMissingPackedCount, 2, "pack: two missing")
    eq(slotOf(cells, "int", PITCH) .. "," .. slotOf(cells, "shout", PITCH), "0,1", "pack: missing cells stay in tracked order")
    eq(strip.w, 2 * SIZE + 2, "pack: strip sized for two cells")

    -- with a spill the cells keep their -spill shift
    W.spill = 5
    W.auras.party1[1459] = {}
    MP.packFrame(frame)
    eq(cells.shout.x, -5, "pack: the animation spill shift is kept")
end

-- ---- all missing / all present: fixed slots, strip for every cell -------------------
do
    reset({})
    local frame, strip, cells = fakeFrame("party1", TRACKED)
    MP.packFrame(frame)
    eq(frame.dfMissingPackedCount, 4, "all missing: count")
    eq(slotOf(cells, "fort", PITCH) .. "," .. slotOf(cells, "motw", PITCH), "0,3", "all missing: fixed slots")
    eq(strip.w, 4 * SIZE + 3 * 2, "all missing: strip for every cell")
    reset({ auras = { party1 = { [1243] = {}, [1459] = {}, [6673] = {}, [1126] = {} } } })
    MP.packFrame(frame)
    eq(frame.dfMissingPackedCount, 0, "all present: count")
    eq(slotOf(cells, "shout", PITCH), 2, "all present: fixed slots, so a mid-combat drop lands where it always did")
end

-- ---- abort: any secret read leaves the layout alone ---------------------------------
do
    reset({ auras = { party1 = { [1244] = {}, [1459] = {}, [5232] = {} } } })
    local frame, strip, cells = fakeFrame("party1", TRACKED)
    MP.packFrame(frame)
    local x, w = cells.shout.x, strip.w
    W.auras.party1[1459] = SECRET
    W.auras.party1[1244] = nil   -- would change the answer if it were believed
    MP.packFrame(frame)
    eq(frame.dfMissingPackedCount, 1, "abort: the packed count is untouched")
    eq(cells.fort.dfMissingPresent, true, "abort: no cell flag was written")
    eq(cells.shout.x, x, "abort: no cell moved")
    eq(strip.w, w, "abort: the strip is untouched")
end

-- ---- gates: combat, test mode, invisible unit, single buff ---------------------------
do
    reset({ combat = true })
    local frame = fakeFrame("party1", TRACKED)
    MP.packFrame(frame)
    eq(frame.dfMissingPackedCount, nil, "gate: no pack in combat")
    eq(W.calls, 0, "gate: ...and no aura read in combat")
    reset({}); DFns.testMode = true
    MP.packFrame(frame)
    eq(frame.dfMissingPackedCount, nil, "gate: no pack in test mode (every test badge shows, fixed slots already centre)")
    reset({ visible = false })
    MP.packFrame(frame)
    eq(frame.dfMissingPackedCount, nil, "gate: a unit the client can't see is 'don't know', not 'missing'")
    reset({})
    local one = fakeFrame("party1", { TRACKED[1] })
    MP.packFrame(one)
    eq(W.calls, 0, "gate: a single tracked buff has nothing to pack")
end

-- ---- reset: back to fixed slots ------------------------------------------------------
do
    reset({ auras = { party1 = { [1244] = {}, [1459] = {}, [5232] = {} } } })
    local frame, strip, cells = fakeFrame("party1", TRACKED)
    MP.packFrame(frame)
    MP.reset(frame, W.db, strip, TRACKED, cells)
    eq(frame.dfMissingPackedCount, nil, "reset: packed state cleared")
    eq(slotOf(cells, "shout", PITCH), 2, "reset: cells back on their fixed slots")
    eq(strip.w, 4 * SIZE + 3 * 2, "reset: strip back to every cell")
end

-- ---- request: coalesced, none in combat ---------------------------------------------
do
    reset({ combat = true })
    MP.scheduled = false
    MP.request({}, "party1")
    eq(#W.timers, 0, "request: nothing scheduled in combat")
    reset({ auras = { party1 = { [1244] = {}, [1459] = {}, [5232] = {} } } })
    local frame = fakeFrame("party1", TRACKED)
    MP.request(frame); MP.request(frame); MP.request(nil, "party2")
    eq(#W.timers, 1, "request: a burst schedules ONE pass")
    W.timers[1]()
    eq(frame.dfMissingPackedCount, 1, "request: the pass packs the pending frame")
    eq(next(MP.pending), nil, "request: pending set wiped (reused, not reallocated)")
    eq(MP.scheduled, false, "request: ready for the next burst")
end

-- ---- layoutMissingStrip uses the placed (quantized) gap ------------------------------
do
    reset({})
    local _, strip = fakeFrame("party1", TRACKED)
    layoutStrip({ GetFrameLevel = function() return 1 end }, W.db, strip, 3)
    eq(strip.w, 3 * SIZE + 2 * 2, "strip: width = cells + gaps")
end
