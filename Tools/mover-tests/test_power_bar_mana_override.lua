local NS = ...

-- ============================================================
-- POWER BAR: MANA IN FORMS (resourceBarPowerBySpec)
-- DF:GetBarPowerType (DandersFrames/Core.lua) decides which power the resource
-- bar -- and the Text Designer power text -- reads: nil = the display power
-- (the call with no powerType), Mana when the PLAYER picked it for this spec.
-- Lifted from Core.lua (the resolver block through DF:GetResourceBarColor) and
-- run against stubs. Then every reader is checked to ask it.
-- ============================================================

local function norm(s) return (s:gsub("\r\n", "\n")) end
local CORE = norm(df_file_source("Core.lua"))
local a = CORE:find("\nDF.BAR_POWER_SPECS = {", 1, true)
local c = a and CORE:find("\nfunction DF:GetResourceBarColor(", a, true)
local b = c and CORE:find("\nend\n", c, true)
check(a ~= nil and b ~= nil, "lift: the resolver block and DF:GetResourceBarColor")
if not (a and b) then return end

-- ---- world state the stubs answer from ----
local W = { playerUnits = { player = true }, secret = {}, class = "DRUID", forever = false, specID = 103,
            specIndex = 2, specCalls = 0, powerToken = "ENERGY" }

local DFs = {}
function DFs.UnitIsUnit(u1, u2)
    -- The real helper (Core.lua) folds a secret answer to nil.
    if W.secret[u1] then return nil end
    return W.playerUnits[u1] and u2 == "player" or false
end
function DFs:GetPowerColor(token)
    return ({ MANA = { r = 0, g = 0, b = 1 }, ENERGY = { r = 1, g = 1, b = 0 },
              INSANITY = { r = 0.4, g = 0, b = 0.8 } })[token]
end
function DFs:GetClassColor() return { r = 1, g = 0.5, b = 0 } end

local env = setmetatable({
    DF = DFs,
    Enum = { PowerType = { Mana = 0 } },
    UnitClass = function() return "Druid", W.class end,
    UnitPowerType = function() return 3, W.powerToken end,
    issecretvalue = function() return false end,
    C_SpecializationInfo = {
        GetSpecialization = function() W.specCalls = W.specCalls + 1; return W.specIndex end,
        GetSpecializationInfo = function() return W.specID end,
    },
}, { __index = _G })

local f, err = loadstring(CORE:sub(a + 1, b + 4), "=BarPowerType")
check(f ~= nil, "lift: parses (" .. tostring(err) .. ")")
if not f then return end
setfenv(f, env)
f()

local function reset(class, specID)
    W.class, W.specID, W.specIndex = class, specID, specID and 1 or nil
    DFs:InvalidateBarPowerSpec()
end

print("-- Power bar override: the resolver")
do
    local db = { resourceBarPowerBySpec = {} }
    reset("DRUID", 103)
    eq(DFs:GetBarPowerType("player", db), nil, "player, empty table: display power (nil)")

    db.resourceBarPowerBySpec[103] = "MANA"
    local pt, token = DFs:GetBarPowerType("player", db)
    eq(pt, 0, "Feral with MANA: Enum.PowerType.Mana")
    eq(token, "MANA", "...and the MANA token")
    eq(DFs:GetBarPowerType("party1", db), nil, "a non-player unit: nil")
    eq(DFs:GetBarPowerType(nil, db), nil, "no unit: nil, no throw")
    eq(DFs:GetBarPowerType("player", nil), nil, "no db: nil, no throw")

    for _, spec in ipairs({ 102, 103, 104, 105 }) do
        reset("DRUID", spec)
        db.resourceBarPowerBySpec = { [spec] = "MANA" }
        eq(DFs:GetBarPowerType("player", db), 0, "druid spec " .. spec .. " with MANA: Mana")
    end
    reset("DRUID", 104)
    db.resourceBarPowerBySpec = { [103] = "MANA" }
    eq(DFs:GetBarPowerType("player", db), nil, "Guardian reads its own key, not Feral's")

    reset("PRIEST", 258)
    db.resourceBarPowerBySpec = { [258] = "MANA" }
    eq(DFs:GetBarPowerType("player", db), 0, "Shadow with MANA: Mana")
    reset("SHAMAN", 262)
    db.resourceBarPowerBySpec = { [262] = "MANA" }
    eq(DFs:GetBarPowerType("player", db), 0, "Elemental with MANA: Mana")

    -- A key for a spec with no choice is never read (an import from another class,
    -- or a hand-edit): Holy priest, Arms warrior.
    reset("PRIEST", 257)
    db.resourceBarPowerBySpec = { [257] = "MANA" }
    eq(DFs:GetBarPowerType("player", db), nil, "Holy with a stale MANA key: nil")
    reset("WARRIOR", 71)
    db.resourceBarPowerBySpec = { [71] = "MANA" }
    eq(DFs:GetBarPowerType("player", db), nil, "Arms with a stale MANA key: nil")
    eq(DFs:GetBarPowerSpecKey(), nil, "...and a spec with no choice has no key")

    -- Any value but "MANA" is Match Form.
    reset("DRUID", 103)
    db.resourceBarPowerBySpec = { [103] = "ENERGY" }
    eq(DFs:GetBarPowerType("player", db), nil, "an unknown token reads as Match Form")

    -- A secret UnitIsUnit answer (folded to nil by DF.UnitIsUnit): nil, no throw.
    db.resourceBarPowerBySpec = { [103] = "MANA" }
    W.secret.player = true
    local ok, res = pcall(DFs.GetBarPowerType, DFs, "player", db)
    check(ok, "secret UnitIsUnit: no throw")
    eq(res, nil, "...and nil")
    W.secret.player = nil

    -- The player's raidN frame is the player too.
    W.playerUnits.raid7 = true
    eq(DFs:GetBarPowerType("raid7", db), 0, "the player's raid unit: Mana")
    W.playerUnits.raid7 = nil
end

print("-- Power bar override: spec key cache")
do
    local db = { resourceBarPowerBySpec = { [103] = "MANA" } }
    reset("DRUID", 103)
    W.specCalls = 0
    DFs:GetBarPowerType("player", db)
    DFs:GetBarPowerType("player", db)
    eq(W.specCalls, 1, "the spec is read once, then cached")
    W.specID = 104
    eq(DFs:GetBarPowerType("player", db), 0, "...so a spec swap is not seen until invalidated")
    DFs:InvalidateBarPowerSpec()
    eq(DFs:GetBarPowerType("player", db), nil, "after InvalidateBarPowerSpec the new spec's key is read")

    -- Spec not known yet (login): not cached, asked again next time.
    W.specIndex = nil
    DFs:InvalidateBarPowerSpec()
    eq(DFs:GetBarPowerSpecKey(), nil, "no spec yet: nil")
    W.specIndex, W.specID = 1, 103
    eq(DFs:GetBarPowerSpecKey(), 103, "...and the next call reads the spec once it is known")

    -- An empty table never touches the spec API (the hot path for everyone else).
    DFs:InvalidateBarPowerSpec()
    W.specCalls = 0
    DFs:GetBarPowerType("player", { resourceBarPowerBySpec = {} })
    eq(W.specCalls, 0, "an empty table: no spec lookup at all")
end

print("-- Power bar override: WoW Forever")
do
    DFs.IS_FOREVER = true
    reset("DRUID", nil)
    local db = { resourceBarPowerBySpec = { FOREVER = "MANA" } }
    eq(DFs:GetBarPowerSpecKey(), "FOREVER", "Forever druid: the fixed FOREVER key")
    eq(DFs:GetBarPowerType("player", db), 0, "Forever druid with MANA: Mana")
    reset("PRIEST", nil)
    eq(DFs:GetBarPowerType("player", db), nil, "Forever priest: no choice")
    DFs.IS_FOREVER = nil
end

print("-- Power bar override: the colour follows")
do
    local db = { resourceBarColorMode = "POWER_TYPE", resourceBarPowerBySpec = {} }
    reset("DRUID", 103)
    W.powerToken = "ENERGY"
    local r, g, bb = DFs:GetResourceBarColor("player", db)
    eq(r .. "," .. g .. "," .. bb, "1,1,0", "Match Form in Cat: energy yellow")
    db.resourceBarPowerBySpec[103] = "MANA"
    r, g, bb = DFs:GetResourceBarColor("player", db)
    eq(r .. "," .. g .. "," .. bb, "0,0,1", "Mana in Cat: mana blue")
    r, g, bb = DFs:GetResourceBarColor("party1", db)
    eq(r .. "," .. g .. "," .. bb, "1,1,0", "another unit keeps its display power colour")
    r, g, bb = DFs:GetResourceBarColor(nil, db, nil, "INSANITY")
    eq(r .. "," .. g .. "," .. bb, "0.4,0,0.8", "a preview's token override still wins")
    db.resourceBarColorMode = "CLASS"
    r, g, bb = DFs:GetResourceBarColor("player", db)
    eq(r .. "," .. g .. "," .. bb, "1,0.5,0", "CLASS mode is unchanged")
end

-- ============================================================
-- EVERY READER ASKS THE RESOLVER
-- ============================================================
print("-- Power bar override: every power reader passes the resolver's answer")
do
    local function count(src, pat) local _, n = src:gsub(pat, "") return n end
    local UPD = norm(df_file_source("Frames/Update.lua"))
    eq(count(UPD, "DF:GetBarPowerType%(unit, db%)"), 2, "Update.lua: DF:UpdatePower and the full update")
    eq(count(UPD, "UnitPower%(unit%)"), 0, "Update.lua: no bare UnitPower(unit) left")
    eq(count(UPD, "UnitPowerMax%(unit%)"), 0, "Update.lua: no bare UnitPowerMax(unit) left")

    local BARS = norm(df_file_source("Frames/Bars.lua"))
    eq(count(BARS, "DF:GetBarPowerType%(unit, db%)"), 2, "Bars.lua: ApplyResourceBarLayout and UpdateResourceBar")
    eq(count(BARS, "UnitPower%(unit%)"), 0, "Bars.lua: no bare UnitPower(unit) left")

    local TD = norm(df_file_source("TextDesigner/DataSource.lua"))
    for _, fn in ipairs({ "GetPowerCurrent", "GetPowerPercent", "GetPowerDeficit", "GetPowerTypeString" }) do
        local s = TD:find("function LiveSource:" .. fn .. "()", 1, true)
        local e = s and TD:find("\nend\n", s, true)
        local body = s and e and TD:sub(s, e) or ""
        check(body:find("barPowerType(self)", 1, true) ~= nil, "Text Designer " .. fn .. " follows the bar")
    end

    local RINGS = norm(uf_file_source and uf_file_source("Rings.lua")
        or df_file_source("../DandersFrames_UnitFrames/Rings.lua"))
    check(RINGS:find("DF:GetBarPowerType(unit, db)", 1, true) ~= nil, "UF rings: FeedPower asks the resolver")
    check(RINGS:find("UnitPower(unit, pt), UnitPowerMax(unit, pt)", 1, true) ~= nil,
          "UF rings: ...and passes it into both reads")
end

print("-- Power bar override: defaults, export, locale")
do
    local CFG = norm(df_file_source("Core/Config.lua"))
    check(CFG:find("\n    resourceBarPowerBySpec = {},\n", 1, true) ~= nil, "PartyDefaults: resourceBarPowerBySpec = {}")
    local EXP = norm(options_file_source("Core/ExportCategories.lua"))
    check(EXP:find('"resourceBarPowerBySpec",', 1, true) ~= nil, "export: the key is in the resource bar category")
    local ENUS = norm(df_file_source("Locales/enUS.lua"))
    local dnp = ENUS:find("--@do-not-package@", 1, true)
    local dnpEnd = ENUS:find("--@end-do-not-package@", 1, true)
    for _, key in ipairs({ "Match Form",
        "Saved for your current specialization. Match Form follows your form: Energy in Cat Form, Rage in Bear Form. Mana keeps the bar on mana in every form." }) do
        local at = ENUS:find('L["' .. key .. '"] = true', 1, true)
        check(at ~= nil and dnp and at > dnp and at < dnpEnd, "enUS: L[\"" .. key:sub(1, 30) .. "...\"] in the do-not-package block")
    end
end
