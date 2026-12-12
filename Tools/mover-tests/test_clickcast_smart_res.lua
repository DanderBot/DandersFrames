-- ============================================================
-- CLICK-CASTING SMART RESURRECTION (bug #1146)
-- DandersFrames/ClickCasting/Constants.lua (RESURRECTION_SPELLS / _IDS) and
-- Bindings.lua (GetPlayerResurrectionSpells, IsResurrectionSpell,
-- GetResurrectionSpellNames, GetSmartResurrectionParts, /dfccres).
-- The real files are LOADED, once as WoW Forever and once as retail.
-- ============================================================

local savedDF, savedEnum, savedCSpell, savedCSpellBook, savedSlash, savedUnitClass, savedPrint =
    DandersFrames, Enum, C_Spell, C_SpellBook, SlashCmdList, UnitClass, print

-- Spell data the stubs serve: id -> name. `cold` makes every lookup miss.
local SPELL_NAMES = {
    -- Forever ranks
    [437138] = "Revive", [1237948] = "Revive", [1237949] = "Revive", [1237950] = "Revive", [1237951] = "Revive",
    [20484] = "Rebirth", [20739] = "Rebirth", [20742] = "Rebirth", [20747] = "Rebirth", [20748] = "Rebirth",
    [7328] = "Redemption", [10322] = "Redemption", [10324] = "Redemption", [20772] = "Redemption", [20773] = "Redemption",
    [2006] = "Resurrection", [2010] = "Resurrection", [10880] = "Resurrection", [10881] = "Resurrection", [20770] = "Resurrection",
    [2008] = "Ancestral Spirit", [20609] = "Ancestral Spirit", [20610] = "Ancestral Spirit",
    [20776] = "Ancestral Spirit", [20777] = "Ancestral Spirit",
    -- Retail
    [50769] = "Revive", [212040] = "Revitalize",
}
local state = { cold = false, known = {}, nameToId = {}, class = "DRUID" }

local function MakeEnv(isForever)
    SlashCmdList = {}
    local CC = {}
    local DF = { ClickCast = CC, IS_MODERN_ENGINE = true, IS_FOREVER = isForever or nil }
    DF.L = setmetatable({}, { __index = function(_, k) return k end })
    function DF:Debug() end
    function DF:DebugWarn() end
    function DF:DebugError() end
    function DF:DebugActive() return false end
    function DF:MemTestDisabled() return false end
    function DF:RegisterDebugSlash() end
    function DF:Err(t) error("DF:Err " .. tostring(t)) end
    function DF:Out() end
    CC.GetCombatCondition = function() return nil end
    DandersFrames = DF
    Enum = Enum or {}
    Enum.SpellBookSpellBank = Enum.SpellBookSpellBank or { Player = 0, Pet = 1 }
    C_Spell = {
        GetSpellInfo = function(ref)
            if state.cold then return nil end
            if type(ref) == "number" then
                local n = SPELL_NAMES[ref]
                return n and { spellID = ref, name = n } or nil
            end
            return { spellID = state.nameToId[ref] or 1, name = ref }
        end,
        GetSpellName = function(id) return SPELL_NAMES[id] end,
    }
    C_SpellBook = { IsSpellInSpellBook = function(id) return state.known[id] == true end }
    UnitClass = function() return state.class, state.class end
    load_df_file_into("ClickCasting/Constants.lua", DF)
    load_df_file_into("ClickCasting/Bindings.lua", DF)
    CC.profile = { options = { smartResurrection = "normal+combat" } }
    return CC, DF
end

-- ------------------------------------------------------------
print("-- Smart res: WoW Forever table")
-- ------------------------------------------------------------
local CC = MakeEnv(true)
for _, id in ipairs({ 2006, 20770, 7328, 20773, 2008, 20777, 437138, 1237951, 20484, 20748 }) do
    check(CC.RESURRECTION_SPELL_IDS[id], "forever ids: rank id " .. id .. " is a res")
end
check(not CC.RESURRECTION_SPELL_IDS[50769], "forever ids: retail Revive is not listed")
check(not CC.RESURRECTION_SPELL_IDS[391054], "forever ids: Intercession is not listed")
for cls, data in pairs(CC.RESURRECTION_SPELLS) do
    eq(data.mass, nil, "forever: no mass res for " .. cls)
end
eq(CC.RESURRECTION_SPELLS.WARLOCK, nil, "forever: no Warlock entry")
eq(CC.RESURRECTION_SPELLS.DEATHKNIGHT, nil, "forever: no Death Knight entry")

-- Druid who knows only a mid rank of each
state.class = "DRUID"
state.known = { [1237949] = true, [20739] = true }
local res = CC:GetPlayerResurrectionSpells()
eq(res.normal, "Revive", "forever druid: Revive known from a higher rank")
eq(res.combat, "Rebirth", "forever druid: Rebirth known from rank 2")
eq(res.mass, nil, "forever druid: no mass res")

local parts = CC:GetSmartResurrectionParts("Regrowth", "friendly", "")
eq(parts and #parts, 2, "forever druid: two smart res lines")
eq(parts and parts[1], "[@mouseover,help,exists,dead,combat] Rebirth", "forever druid: Rebirth in combat")
eq(parts and parts[2], "[@mouseover,help,exists,dead,nocombat] Revive", "forever druid: Revive out of combat")

CC.profile.options.smartResurrection = "normal"
parts = CC:GetSmartResurrectionParts("Regrowth", "friendly", "")
eq(parts and #parts, 1, "forever druid normal mode: one line")
eq(parts and parts[1], "[@mouseover,help,exists,dead,nocombat] Revive", "forever druid normal mode: Revive")
CC.profile.options.smartResurrection = "normal+combat"

-- Druid who knows nothing yet
state.known = {}
res = CC:GetPlayerResurrectionSpells()
eq(res.normal, nil, "forever druid: unknown Revive stays out")
eq(CC:GetSmartResurrectionParts("Regrowth", "friendly", ""), nil, "forever druid: no lines with no res known")

-- Priest who knows only rank 5
state.class = "PRIEST"
state.known = { [20770] = true }
res = CC:GetPlayerResurrectionSpells()
eq(res.normal, "Resurrection", "forever priest: rank 5 counts")

-- IsResurrectionSpell: any rank ID, then the name
check(CC:IsResurrectionSpell("Resurrection", 20770), "forever: rank 5 id is a res")
state.nameToId["Resurrection"] = 55555          -- name resolves to an unlisted id
check(CC:IsResurrectionSpell("Resurrection", 55555), "forever: name fallback catches an unlisted rank")
check(not CC:IsResurrectionSpell("Flash Heal", 2061), "forever: a heal is not a res")
state.nameToId = {}

-- The res line goes onto the binding with ,dead (not ,nodead)
do
    local binding = { actionType = CC.ACTION_TYPES.SPELL, spellName = "Resurrection", spellId = 20770,
                      bindType = "mouse", button = "LeftButton" }
    local ok, text = pcall(CC.BuildMacroTextForBinding, CC, binding)
    check(ok, "forever: macro builds for a rank-5 res binding" .. (ok and "" or (": " .. tostring(text))))
    if ok and text then
        check(text:find(",dead", 1, true) ~= nil, "forever: rank-5 res binding targets the dead")
        check(text:find(",nodead", 1, true) == nil, "forever: rank-5 res binding has no ,nodead")
    end
end

-- ------------------------------------------------------------
print("-- Smart res: name cache waits for warm spell data")
-- ------------------------------------------------------------
CC = MakeEnv(true)
state.cold = true
local names = CC:GetResurrectionSpellNames()
eq(next(names), nil, "cold: no names resolved")
state.cold = false
names = CC:GetResurrectionSpellNames()
check(names["Revive"] and names["Rebirth"] and names["Resurrection"] and names["Redemption"]
      and names["Ancestral Spirit"], "warm: every Forever res name resolved after a cold start")
check(CC:GetResurrectionSpellNames() == names, "warm: the complete set is cached")

-- /dfccres no longer errors
do
    print = function() end
    CC.db = { bindings = { { spellName = "Resurrection", spellId = 20770 } } }
    local ok1, err1 = pcall(SlashCmdList["DFCCRES"], "")
    local ok2, err2 = pcall(SlashCmdList["DFCCRES"], "Resurrection")
    print = savedPrint
    check(ok1, "/dfccres: list runs" .. (ok1 and "" or (": " .. tostring(err1))))
    check(ok2, "/dfccres: test runs" .. (ok2 and "" or (": " .. tostring(err2))))
end

-- ------------------------------------------------------------
print("-- Smart res: retail unchanged")
-- ------------------------------------------------------------
CC = MakeEnv(false)
eq(CC.RESURRECTION_SPELLS.DRUID.normal.id, 50769, "retail: druid Revive 50769")
eq(CC.RESURRECTION_SPELLS.DRUID.mass.id, 212040, "retail: druid Revitalize")
eq(CC.RESURRECTION_SPELLS.PALADIN.combat.id, 391054, "retail: paladin Intercession")
eq(CC.RESURRECTION_SPELLS.PRIEST.normal.ids, nil, "retail: no rank lists")
check(not CC.RESURRECTION_SPELL_IDS[20770], "retail: Forever ranks not listed")
do
    local n = 0
    for _ in pairs(CC.RESURRECTION_SPELL_IDS) do n = n + 1 end
    eq(n, 19, "retail: 16 class res ids + 3 engineering ids")
end
state.class = "DRUID"
state.known = { [50769] = true, [212040] = true, [20484] = true }
res = CC:GetPlayerResurrectionSpells()
eq(res.mass, "Revitalize", "retail druid: mass res")
parts = CC:GetSmartResurrectionParts("Regrowth", "friendly", "")
eq(parts and parts[2], "[@mouseover,help,exists,dead,nocombat] Revitalize", "retail druid: mass res preferred")
state.nameToId["Resurrection"] = 55555
check(not CC:IsResurrectionSpell("Resurrection", 55555), "retail: no name-set fallback")
state.nameToId = {}
state.known = {}

DandersFrames, Enum, C_Spell, C_SpellBook, SlashCmdList, UnitClass, print =
    savedDF, savedEnum, savedCSpell, savedCSpellBook, savedSlash, savedUnitClass, savedPrint
