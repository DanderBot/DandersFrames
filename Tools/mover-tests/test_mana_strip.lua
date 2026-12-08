local NS = ...

-- ============================================================
-- MANA STRIP (resourceBarManaStrip*)
-- DF:ShouldShowManaStrip (DandersFrames/Core.lua) decides whether the thin mana
-- bar along the PLAYER's power bar shows. Lifted from Core.lua (DF:IsManaStripOwner
-- through DF:ShouldShowManaStrip) and run against stubs. Then the readers that
-- must drive it are checked to call it.
-- ============================================================

local function norm(s) return (s:gsub("\r\n", "\n")) end
local CORE = norm(df_file_source("Core.lua"))
local a = CORE:find("\nfunction DF:IsManaStripOwner(", 1, true)
local c = a and CORE:find("\nfunction DF:ShouldShowManaStrip(", a, true)
local b = c and CORE:find("\nend\n", c, true)
check(a ~= nil and b ~= nil, "lift: DF:IsManaStripOwner and DF:ShouldShowManaStrip")
if not (a and b) then return end

local MANA, ENERGY, RAGE, INSANITY = 0, 3, 1, 13
local W = { playerUnits = { player = true }, power = { player = ENERGY }, maxMana = 1000,
            secretMax = false, secretType = false, override = nil }

local DFs = {}
function DFs.UnitIsUnit(u1, u2) return W.playerUnits[u1] and u2 == "player" or false end
function DFs:GetBarPowerType(unit) return W.override end

local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
local env = setmetatable({
    DF = DFs,
    Enum = { PowerType = { Mana = MANA } },
    UnitPowerMax = function(unit, pt)
        if W.secretMax then return SECRET end
        return (unit == "player" and pt == MANA) and W.maxMana or 0
    end,
    UnitPowerType = function(unit)
        if W.secretType then return SECRET end
        return W.power[unit]
    end,
    issecretvalue = function(v) return v == SECRET end,
}, { __index = _G })

local f, err = loadstring(CORE:sub(a + 1, b + 4), "=ManaStrip")
check(f ~= nil, "lift: parses (" .. tostring(err) .. ")")
if not f then return end
setfenv(f, env)
f()

local function reset()
    W.playerUnits = { player = true }
    W.power = { player = ENERGY }
    W.maxMana, W.secretMax, W.secretType, W.override = 1000, false, false, nil
    DFs._manaStripHasPool = nil
end

local ON = { resourceBarManaStripEnabled = true }
local OFF = { resourceBarManaStripEnabled = false }

print("-- Mana strip: the decision")
do
    reset()
    local party = { unit = "player" }
    eq(DFs:ShouldShowManaStrip(party, ON), true, "player in Cat Form (energy) with mana: shown")
    eq(DFs:ShouldShowManaStrip(party, OFF), false, "...not with the option off")
    eq(DFs:ShouldShowManaStrip(party, nil), false, "no db: hidden, no throw")
    eq(DFs:ShouldShowManaStrip(nil, ON), false, "no frame: hidden, no throw")

    W.power.player = MANA
    eq(DFs:ShouldShowManaStrip(party, ON), false, "caster form (the bar shows mana): hidden")
    W.power.player = INSANITY
    eq(DFs:ShouldShowManaStrip(party, ON), true, "Shadow (insanity): shown")
    W.power.player = RAGE
    W.maxMana = 0
    eq(DFs:ShouldShowManaStrip(party, ON), false, "a class with no mana pool (warrior): hidden")
    W.maxMana = 1000

    -- Power Type already pins the bar to mana: nothing to add.
    W.override = MANA
    eq(DFs:ShouldShowManaStrip(party, ON), false, "Power Type = Mana: hidden")
    W.override = nil
end

print("-- Mana strip: only the frame showing the player")
do
    reset()
    eq(DFs:ShouldShowManaStrip({ unit = "party2" }, ON), false, "another party member: hidden")
    W.playerUnits.raid7 = true
    W.power.raid7 = ENERGY
    eq(DFs:ShouldShowManaStrip({ unit = "raid7" }, ON), true, "the player's own raid unit: shown")
    eq(DFs:ShouldShowManaStrip({ unit = nil }, ON), false, "a frame with no unit: hidden")

    -- Unit frames answer from the frame's own unit, never the token.
    W.power.target = ENERGY
    W.playerUnits.target = true
    eq(DFs:ShouldShowManaStrip({ unit = "target", dfUFUnit = "target" }, ON), false,
       "the target frame showing you: hidden")
    eq(DFs:ShouldShowManaStrip({ unit = "player", dfUFUnit = "pet" }, ON), false,
       "the pet frame showing you in a vehicle: hidden")
    eq(DFs:ShouldShowManaStrip({ unit = "player", dfUFUnit = "player" }, ON), true,
       "the unit frames' player frame: shown")
end

print("-- Mana strip: vehicle")
do
    reset()
    W.power.player = MANA          -- a mage: the bar would normally show mana
    W.power.vehicle = ENERGY
    eq(DFs:ShouldShowManaStrip({ unit = "vehicle", dfUFUnit = "player" }, ON), true,
       "the player frame showing a vehicle: the player's mana shows")
    W.maxMana = 0
    eq(DFs:ShouldShowManaStrip({ unit = "vehicle", dfUFUnit = "player" }, ON), false,
       "...not for a player with no mana")
end

print("-- Mana strip: secret values never decide")
do
    reset()
    local party = { unit = "player" }
    W.secretMax = true
    eq(DFs:ShouldShowManaStrip(party, ON), false, "secret max before any readable answer: hidden")
    W.secretMax = false
    eq(DFs:ShouldShowManaStrip(party, ON), true, "a readable max is remembered...")
    W.secretMax = true
    eq(DFs:ShouldShowManaStrip(party, ON), true, "...and a secret one keeps that answer")
    W.secretMax = false
    W.secretType = true
    local ok, res = pcall(DFs.ShouldShowManaStrip, DFs, party, ON)
    check(ok, "secret power type: no throw")
    eq(res, false, "...and hidden")
end

-- ============================================================
-- THE PATHS THAT MUST DRIVE IT
-- ============================================================
print("-- Mana strip: every power path updates it")
do
    local UPD = norm(df_file_source("Frames/Update.lua"))
    local s = UPD:find("function DF:UpdatePower(frame)", 1, true)
    local e = s and UPD:find("\nend\n", s, true)
    local body = s and e and UPD:sub(s, e) or ""
    check(body:find("DF:UpdateManaStrip(frame, db)", 1, true) ~= nil, "DF:UpdatePower updates the strip")
    local _, n = UPD:gsub("DF:UpdateManaStrip%(frame, db%)", "")
    eq(n, 2, "Update.lua: DF:UpdatePower and the full update")

    local BARS = norm(df_file_source("Frames/Bars.lua"))
    s = BARS:find("function DF:ApplyResourceBarLayout(frame)", 1, true)
    e = s and BARS:find("\nend\n", s, true)
    body = s and e and BARS:sub(s, e) or ""
    check(body:find("DF:UpdateManaStrip(frame, db)", 1, true) ~= nil, "the layout pass updates the strip")
    s = BARS:find("function DF:LayoutResourceBar(frame, db)", 1, true)
    e = s and BARS:find("\nend\n", s, true)
    body = s and e and BARS:sub(s, e) or ""
    check(body:find("DF:LayoutManaStrip(frame, db)", 1, true) ~= nil, "every bar layout (drags included) lays out the strip")
    s = BARS:find("function DF:UpdateManaStrip(frame, db)", 1, true)
    e = s and BARS:find("\nend\n", s, true)
    body = s and e and BARS:sub(s, e) or ""
    check(body:find("frame.dfIsTestFrame", 1, true) ~= nil, "live updates leave test frames to the test painter")
    check(body:find("{", 1, true) == nil, "the live update allocates no table")

    local UNITS = norm(uf_file_source("Units.lua"))
    check(UNITS:find('if unit == "player" and self.dfUFUnit == "player"', 1, true) ~= nil,
          "unit frames: in a vehicle, the player's own power events still reach the strip")

    local TM = norm(options_file_source("TestMode/TestMode.lua"))
    check(TM:find("DF:UpdateTestManaStrip(frame, db, isSelf)", 1, true) ~= nil, "test mode paints the strip")
end

print("-- Mana strip: defaults")
do
    local CFG = norm(df_file_source("Core/Config.lua"))
    check(CFG:find("resourceBarManaStripEnabled = false,", 1, true) ~= nil, "group frames: off by default")
    check(CFG:find('resourceBarManaStripPosition = "ABOVE",', 1, true) ~= nil, "position default")
    local UFD = norm(uf_file_source("Defaults.lua"))
    local p = UFD:find("    player = {", 1, true)
    local q = p and UFD:find("\n    },\n", p, true)
    local player = p and q and UFD:sub(p, q) or ""
    check(player:find("resourceBarManaStripEnabled = true,", 1, true) ~= nil, "unit frames player: on by default")
end
