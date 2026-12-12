local NS = ...

-- ============================================================
-- AURA DESIGNER DEBUFF GROUPS: COLOR BY DISPEL TYPE
-- DandersFrames/AuraDesigner/Factory.lua  buildFilterGroupStyle / groupStyleStructSig
-- ------------------------------------------------------------
-- A debuff group's border can take the debuff's dispel colour, the way the Debuffs
-- bar's can: the factory emits the bar's NATIVE dispel block (colour applied
-- private-side), only for debuff groups, only with the group's border on, and the
-- ring's presence moves the structural sig so a toggle restyles without a reload.
-- The real builder and sig are lifted by name and run on plain tables.
-- ============================================================

print("-- AD debuff groups: Color by Dispel Type")

local src = df_file_source("AuraDesigner/Factory.lua"):gsub("\r\n", "\n")
local a = src:find("local function groupIsSquare(group)", 1, true)
local b = src:find("-- EDITOR PREVIEW CONFIG for one SAMPLE slot", 1, true)
check(a ~= nil and b ~= nil and a < b, "dispel: the group style builder + struct sig sit together")
if not (a and b) then return end

local prelude = [[
local EMPTY_STYLE = {}
local function groupStyle(group)
    local s = group.style
    return type(s) == "table" and s or EMPTY_STYLE
end
local function readADColor() return 1, 1, 1 end
local function borderArtInset(spec) return spec.size end
local function buildDurationTextSpec() return { show = true } end
local function buildStackSpec() return { show = true } end
local function rawBorderAnimStructTok() return "" end
local DF = {}
]]
local lifted = assert(loadstring(prelude .. src:sub(a, b - 1)
    .. "\nreturn buildFilterGroupStyle, groupStyleStructSig"))
local buildStyle, structSig = lifted()

local BORDER = { size = 2 }

-- ---- off by default: nothing changes for anyone who never ticks it ----------------------
do
    local g = { style = { ShowBorder = true } }
    check(buildStyle(g, BORDER, true).dispel == nil, "off: a debuff group with a plain border has no ring")
    local before = structSig(g)
    check(not before:find("dp", 1, true), "off: ...and its struct sig carries no dispel token")
    check(structSig({}) == structSig({ style = {} }), "off: a style-less group sigs as before")
end

-- ---- on: the bar's block, at the border's own weight -------------------------------------
do
    local g = { style = { ShowBorder = true, BorderColorByDispel = true } }
    local d = buildStyle(g, BORDER, true).dispel
    check(d ~= nil, "on: a debuff group with the border on gets the dispel ring")
    check(d and d.nativeBorder == true and d.style == "Color", "on: ...the NATIVE Color ring, like the bar")
    check(d and d.showWhenHarmful == true, "on: ...shown on harmful auras")
    eq(d and d.thickness, 2, "on: ...at the group border's thickness")
    eq(d and d.inset, 0, "on: ...inset 0 by default (the bar's default)")
    check(buildStyle(g, BORDER, true).border ~= nil, "on: the static group border still draws under it")

    -- The setting is outward-positive (like the icon Border Inset); the ring spec is
    -- inward-positive, so 2 outward arrives as -2.
    g.style.BorderDispelRingInset = 2
    eq(buildStyle(g, BORDER, true).dispel.inset, -2, "on: the inset slider reaches the ring, flipped to the renderer's direction")
end

-- ---- gates ---------------------------------------------------------------------------------
do
    local g = { style = { ShowBorder = false, BorderColorByDispel = true } }
    check(buildStyle(g, nil, true).dispel == nil, "gate: Show Border off = no ring (it is border art)")
    check(not structSig(g):find("dp", 1, true), "gate: ...and no struct token either")

    local f = { style = { ShowBorder = true, BorderColorByDispel = true } }
    check(buildStyle(f, BORDER, nil).dispel == nil, "gate: a buff filter group never gets a ring")
end

-- ---- live toggle: presence is structural ---------------------------------------------------
do
    local g = { style = { ShowBorder = true } }
    local off = structSig(g)
    g.style.BorderColorByDispel = true
    check(structSig(g) ~= off, "toggle: ticking it moves the struct sig (the ring region is create-once)")
    g.style.BorderDispelRingInset = 3
    local on = structSig(g)
    g.style.BorderDispelRingInset = -3
    check(structSig(g) == on, "toggle: the inset does NOT rebuild (it is cosmetic)")
end

-- ---- the wiring the lift cannot see ----------------------------------------------------------
do
    local dg = src:match("local function buildDebuffGroupConfig.-\nend\n") or ""
    check(dg:find("buildFilterGroupStyle(group, borderSpec, true)", 1, true) ~= nil,
          "wiring: the debuff group config asks for the ring")
    local fg = src:match("local function buildFilterGroupConfig.-\nend\n") or ""
    check(fg ~= "" and not fg:find("borderSpec, true)", 1, true),
          "wiring: the buff filter group config does not")
    local co = src:match("local function filterGroupCoSig.-\nend\n") or ""
    check(co:find("dpi=", 1, true) ~= nil, "wiring: the inset rides the cosmetic sig")

    local cards = options_file_source("AuraDesigner/UI/Cards.lua"):gsub("\r\n", "\n")
    check(cards:find('if isDebuffGroup then%s+local byType = GUI:CreateCheckbox%(body, L%["Color by Dispel Type"%]') ~= nil,
          "card: the checkbox is built only on debuff group cards")
    local editor = options_file_source("AuraDesigner/UI/Editor.lua"):gsub("\r\n", "\n")
    local _, n = editor:gsub("AddGroupAppearanceSection%(body, group, bodyWidth, by, cardKey, true%)", "")
    eq(n, 1, "card: the debuff group card passes isDebuffGroup")
    check(editor:find("AddGroupAppearanceSection(body, group, bodyWidth, by, expandKey)", 1, true) ~= nil,
          "card: ...and the filter group card does not")
end
