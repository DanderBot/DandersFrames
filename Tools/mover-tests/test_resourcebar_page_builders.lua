local NS = ...

-- ============================================================
-- RESOURCE BAR PAGE BUILDERS -- DandersFrames_Options/GUI/Pages/Auras.lua
-- ------------------------------------------------------------
-- Bars > Resource Bar: the Debuff Bar's collapsible CARDS in two page columns
-- under three category headers:
--
--   column 1   "Content"     Settings, Class Filter
--              "Layout"      Size, Position (+ Frame Level)
--   column 2   "Appearance"  Bar Style, Background (header tick), Border (header
--                            tick), Resource Colors
--
-- ☠ FOUR THINGS THIS SUITE IS HERE TO PIN:
--
--   1. ENABLE RESOURCE BAR IS THE PAGE GATE and stays in the first card's body
--      -- no tick, no hoist -- as Show Debuffs does on the Debuff Bar. Every
--      other card greys its header with it (dimOn), and its controls through
--      the group gate each builder has always carried.
--   2. SHOW BACKGROUND AND SHOW BORDER MOVE INTO THEIR CARDS' HEADERS, through
--      the hoistToggle seam, so there is one checkbox per setting.
--   3. FRAME LEVEL -- the page's one lone control -- MOVES INTO POSITION.
--   4. THE ORIENTATION PICK STILL REACHES A PINNED SIZE PANEL, and the colour
--      reset still repaints one.
--
-- ☠ THE PAGE CANNOT BE BUILT HEADLESSLY -- it is welded to the panel -- so this
-- file reads the page's SOURCE and asserts against it.
--
--   ✓ the widget CENSUS of each builder -- kind, L key, db key and slot height,
--     in order.
--   ✓ how each card mounts its builder (plus hoistToggle where the tick lives
--     in the header).
--   ✓ each card's column, stable collapse key, summary, grey gate, tick and pin.
--   ✗ nothing about runtime behaviour -- read in game.
-- ============================================================

local SRC = options_file_source("GUI/Pages/Auras.lua"):gsub("\r\n", "\n")

-- ---- the census reader (the Health Bar page's, plus one fallback) ----
local KIND = {
    CreateCheckbox = "checkbox", CreateSlider = "slider",
    CreateDropdown = "dropdown", CreateColorPicker = "colorpicker",
    CreateTextureDropdown = "texturedropdown",
    CreateHeader = "header", CreateLabel = "label",
}

local function builderBody(name)
    local head = "local function " .. name .. "(tools2)"
    local a = SRC:find(head, 1, true)
    check(a ~= nil, "source: the page declares " .. name)
    if not a then return "" end
    local b = SRC:find("\n        end\n", a, true)
    check(b ~= nil and b > a, "source: ..." .. name .. " closes at the page builder's indent")
    return SRC:sub(a, b or a)
end

local function census(body)
    local flat = body:gsub("%s+", " ")
    local starts = {}
    local i = 1
    while true do
        local s, e, kind = flat:find("GUI:(Create%a+)%(", i)
        if not s then break end
        if KIND[kind] then starts[#starts + 1] = { s = s, kind = KIND[kind] } end
        i = e
    end
    local out = {}
    for n, at in ipairs(starts) do
        local stop = starts[n + 1] and (starts[n + 1].s - 1) or #flat
        local chunk = flat:sub(at.s, stop)
        local label = chunk:match('GUI:Create%a+%(%s*[%w_%.]+%s*,%s*L%["([^"]+)"%]') or "(none)"
        local key   = chunk:match('%f[%w]db,%s*"([%w_]+)"') or "(none)"
        -- ⚠ The Custom Color picker is built into a LOCAL first and added a line
        -- later, so its height is read off the AddWidget that follows.
        local h = tonumber(chunk:match('%)%s*,%s*(%d+)%s*%)'))
                or tonumber(chunk:match('AddWidget%(%s*[%w_]+%s*,%s*(%d+)%s*%)'))
        out[#out + 1] = { kind = at.kind, label = label, key = key, height = h }
    end
    return out
end

local function checkCensus(got, want, tag)
    eq(#got, #want, tag .. ": control count")
    for i = 1, math.max(#got, #want) do
        local g, e = got[i], want[i]
        if not g then
            check(false, string.format("%s: row %d missing (wanted %s)", tag, i, e[2]))
        elseif not e then
            check(false, string.format("%s: row %d unexpected (%s %s)", tag, i, g.kind, g.label))
        else
            eq(g.kind,   e[1], string.format("%s: row %d kind", tag, i))
            eq(g.label,  e[2], string.format("%s: row %d label", tag, i))
            eq(g.key,    e[3], string.format("%s: row %d db key", tag, i))
            eq(g.height, e[4], string.format("%s: row %d slot height", tag, i))
        end
    end
end

local PAGE
do
    local a = SRC:find('L["Resource Bar"], "bars_resource")', 1, true)
    local b = SRC:find('local pageAbsorb = CreateSubTab("bars", "bars_absorb"', 1, true)
    check(a ~= nil and b ~= nil and b > a, "the Resource Bar page builder is locatable by its own ends")
    PAGE = SRC:sub(a or 1, b or 1)
end

-- ONE CARD'S BLOCK, flattened; `call` is just its OpenSection call.
local function sectionBlock(labelKey)
    local a = PAGE:find('OpenSection(L["' .. labelKey .. '"]', 1, true)
    check(a ~= nil, "source: a card is opened for " .. labelKey)
    if not a then return "", "" end
    local b = PAGE:find("CloseSection(band)", a, true)
    check(b ~= nil, "source: ..." .. labelKey .. "'s band is closed after its controls")
    local block = PAGE:sub(a, (b or a) + #"CloseSection(band)"):gsub("%s+", " ")
    local m = block:find("({ group = band,", 1, true)
    local call = m and block:sub(1, m) or block
    call = call:gsub("Build[%w]+%($", "")
    return block, call
end

-- ============================================================
-- 1. THE SHARED CARD HELPER, AND THE POPOUT FURNITURE GONE
-- ============================================================
print("-- Resource Bar page: the shared card helper")
do
    check(PAGE:find("local tools = GUI:CreatePopoutPageTools(self)", 1, true) ~= nil,
          "tools: ...and takes the shared machinery unconditionally")

    for _, gone in ipairs({ "GUI:CreatePopoutRow(", "tools.PopoutContent(", "tools.ClaimKeys(",
                            "tools.WireModifiedTick(", "tools.WireFooter(",
                            "tools.RegisterHoistedToggle(", "tools.RegisterControlRow(",
                            "GUI:CreateControlRow(", "GatePaneFirstChild", "generalBand", "layoutBand",
                            "styleBand", "frameLevelBand", "_COUNT = ", "footerStrip", "inline = true",
                            "popout = true,", "OnResourceEnableToggle", "OnResourceBorderToggle",
                            "ApplyResourceSettings", "ApplyResourceSize", "ApplyResourcePosition",
                            "ApplyResourceAppearance", "ApplyResourceBackground", "ApplyResourceColors" }) do
        check(PAGE:find(gone, 1, true) == nil, "furniture: " .. gone .. " is gone from the page")
    end
    check(PAGE:find("count%s*=%s*[%w_]") == nil, "counts: no card declares a settings count")

    local fwd = (PAGE:match("local function OpenSection%(label.-\n        end\n") or ""):gsub("%s+", " ")
    check(fwd:find("return tools.OpenSection(Add, label, key, col, summaryFn, dimFn, hideFn, builder, toggle, { twoTrack = true, quietLabels = true })", 1, true) ~= nil,
          "sections: every card goes through the shared helper, two per row with quiet captions")
    check(PAGE:find("local function CloseSection(band)\n            tools.CloseSection(Add, band)\n        end", 1, true) ~= nil,
          "sections: ...and closes through the shared helper too")

    local n = 0
    for _ in PAGE:gmatch('Add%(tools%.SectionControls%(self%.child%), 24, "both"%)') do n = n + 1 end
    eq(n, 1, "bulk: the page adds the Expand/Collapse pair once, spanning both columns")
    local stripAt = PAGE:find("tools.SectionControls", 1, true)
    local generalAt = PAGE:find('Add(GUI:CreateHeader(self.child, L["Content"]), 40, 1)', 1, true)
    check(stripAt and generalAt and stripAt < generalAt, "bulk: ...above the first category header")

    -- The three category headers, straight onto a column, once each.
    for _, pair in ipairs({ { "Content", "1" }, { "Layout", "1" }, { "Appearance", "2" } }) do
        local c = 0
        for _ in PAGE:gmatch('Add%(GUI:CreateHeader%(self%.child, L%["' .. pair[1] .. '"%]%), 40, ' .. pair[2] .. '%)') do c = c + 1 end
        eq(c, 1, "headers: the " .. pair[1] .. " category header opens column " .. pair[2] .. ", once")
    end
end

-- ============================================================
-- 2. THE VOCABULARY AT PAGE SCOPE
-- ============================================================
print("-- Resource Bar page: the vocabulary at page scope")
do
    for _, name in ipairs({ "RB_CLASS_LIST", "anchorOptions", "placementOptions", "orientOptions", "RESOURCE_COLOR_MODES" }) do
        local decls = 0
        for _ in PAGE:gmatch("local " .. name .. " = {") do decls = decls + 1 end
        eq(decls, 1, "vocab: " .. name .. " is declared exactly once")
        local at = PAGE:find("local " .. name .. " = {", 1, true)
        local firstBuilder = PAGE:find("local function BuildResourceSettingsGroup(tools2)", 1, true)
        check(at and firstBuilder and at < firstBuilder, "vocab: ..." .. name .. " is above the first builder")
    end
    check(PAGE:find("local function TextureName(path)", 1, true) ~= nil,
          "vocab: the texture-name resolver is a named page-scope helper")
end

-- ============================================================
-- 3. THE CARDS
-- ============================================================
local RESOURCE_SETTINGS = {
    { "checkbox", "Enable Resource Bar", "resourceBarEnabled",           30 },
    { "checkbox", "Healers",             "resourceBarShowHealer",        30 },
    { "checkbox", "Tanks",               "resourceBarShowTank",          30 },
    { "checkbox", "DPS",                 "resourceBarShowDPS",           30 },
    { "checkbox", "Show in Solo Mode",   "resourceBarShowInSoloMode",    30 },
    -- resourceBarPowerBySpec, through custom get/set (keyed by the player's spec).
    { "dropdown", "Power Type",          "(none)",                       55 },
    -- The player's mana strip: its switch, then Height and Position (grey while off).
    { "checkbox", "Show Mana in Forms",  "resourceBarManaStripEnabled",  30 },
    { "slider",   "Height",              "resourceBarManaStripHeight",   55 },
    { "dropdown", "Position",            "resourceBarManaStripPosition", 55 },
}
-- ⚠ ONE CENSUS ROW FOR THIRTEEN: they come out of a loop over RB_CLASS_LIST.
local RESOURCE_CLASS_FILTER = { { "checkbox", "(none)", "(none)", 25 } }
local RESOURCE_SIZE = {
    { "checkbox", "Match Health Bar Width",   "resourceBarMatchWidth",             30 },
    { "checkbox", "Adjust For Frame Border",  "resourceBarMatchAdjustFrameBorder", 30 },
    { "slider",   "Width",                    "resourceBarWidth",                  55 },
    { "slider",   "Thickness",                "resourceBarHeight",                 55 },
}
local RESOURCE_POSITION = {
    { "dropdown", "Placement", "resourceBarPlacement", 55 },
    { "dropdown", "Anchor",   "resourceBarAnchor", 55 },
    { "slider",   "Offset X", "resourceBarX",      55 },
    { "slider",   "Offset Y", "resourceBarY",      55 },
    { "slider",   "Offset X", "resourceBarStripX", 55 },
    { "slider",   "Offset Y", "resourceBarStripY", 55 },
}
local RESOURCE_APPEARANCE = {
    { "texturedropdown", "Texture",                "resourceBarTexture",     55 },
    { "dropdown",        "Orientation",            "resourceBarOrientation", 55 },
    { "checkbox",        "Reverse Fill Direction", "resourceBarReverseFill", 30 },
    { "checkbox",        "Smooth Bar Animation",   "resourceBarSmooth",      30 },
}
local RESOURCE_BACKGROUND = {
    { "checkbox",    "Show Background",  "resourceBarBackgroundEnabled", 30 },
    { "colorpicker", "Background Color", "resourceBarBackgroundColor",   35 },
}
-- No census: CreateBorderControls builds the whole group (test_border_builders.lua).
local RESOURCE_BORDER = {}
local RESOURCE_COLORS = {
    { "label",       "Customize resource bar colors per power type. Shared across party and raid frames.",
                     "(none)",                  40 },
    { "dropdown",    "Color Mode",   "resourceBarColorMode",   54 },
    { "colorpicker", "Custom Color", "resourceBarCustomColor", 30 },
    { "colorpicker", "(none)",       "(none)",                 30 },
}

-- label, stable collapse key, card column, summary;
-- `dim` = header greys with the page gate, `pin` = passes its builder (decides
-- how the bar LOOKS), `tick` = its on/off moved into the header.
local CARDS = {
    { label = "Settings", key = "resource_settings", col = 1, 
      builder = "BuildResourceSettingsGroup", golden = RESOURCE_SETTINGS, summary = "ResourceSettingsCardSummary" },
    { label = "Class Filter", key = "resource_classfilter", col = 1, 
      builder = "BuildResourceClassFilterGroup", golden = RESOURCE_CLASS_FILTER,
      summary = "ResourceClassFilterSummary", dim = true },
    { label = "Size", key = "resource_size", col = 1, 
      builder = "BuildResourceSizeGroup", golden = RESOURCE_SIZE, summary = "ResourceSizeSummary", dim = true, pin = true },
    { label = "Position", key = "resource_position", col = 1, 
      builder = "BuildResourcePositionGroup", golden = RESOURCE_POSITION, summary = "ResourcePositionSummary",
      dim = true, pin = true, cardBuilder = "BuildResourcePositionCardGroup" },
    { label = "Bar Style", key = "resource_appearance", col = 2, 
      builder = "BuildResourceAppearanceGroup", golden = RESOURCE_APPEARANCE, summary = "ResourceAppearanceSummary",
      dim = true, pin = true },
    { label = "Background", key = "resource_background", col = 2, 
      builder = "BuildResourceBackgroundGroup", golden = RESOURCE_BACKGROUND, summary = "ResourceBackgroundSummary",
      dim = true, pin = true, tick = { key = "resourceBarBackgroundEnabled", name = "Show Background" } },
    { label = "Border", key = "resource_border", col = 2, 
      builder = "BuildResourceBorderGroup", golden = RESOURCE_BORDER, summary = "ResourceBorderSummary",
      dim = true, pin = true, tick = { key = "resourceBarShowBorder", name = "Show Border" }, composite = true },
    { label = "Resource Colors", key = "resource_colors", col = 2, 
      builder = "BuildResourceColorsGroup", golden = RESOURCE_COLORS, summary = "ResourceColorsSummary",
      dim = true, pin = true },
}

for _, g in ipairs(CARDS) do
    print("-- Resource Bar page: " .. g.label)
    local body = builderBody(g.builder)
    checkCensus(census(body), g.golden, g.label:lower())

    local block, call = sectionBlock(g.label)
    check(block:find('OpenSection(L["' .. g.label .. '"], "' .. g.key .. '", ' .. g.col .. ', ' .. g.summary, 1, true) ~= nil,
          g.label .. ": a card keyed " .. g.key .. " in column " .. g.col .. ", printing " .. g.summary)
    eq(call:find("ResourceOffRow", 1, true) ~= nil and call:find(g.summary .. ", ResourceOffRow", 1, true) ~= nil, g.dim == true,
       g.label .. (g.dim and ": its header greys with the page gate" or ": holds the page gate, so never greys with it"))
    -- `cardBuilder`: the card mounts a wrapper round the builder (Position
    -- + Frame Level), and the pin is handed that SAME wrapper.
    local cardBuilder = g.cardBuilder or g.builder
    eq(call:find(cardBuilder, 1, true) ~= nil, g.pin == true,
       g.label .. (g.pin and ": pinnable, from its own builder" or ": decides what the bar DOES, so it grows no pin"))

    if g.tick then
        check(call:find('db = db, key = "' .. g.tick.key .. '", label = L["' .. g.tick.name .. '"]', 1, true) ~= nil,
              g.label .. ": the header tick is bound to " .. g.tick.key .. " under its own name")
        check(call:find("disableOn = ResourceOffRow", 1, true) ~= nil,
              g.label .. ": ...greyed by the page gate")
        check(call:find("onChanged = function()", 1, true) ~= nil
          and call:find("self:RefreshStates()", 1, true) ~= nil
          and call:find("tools.ReflowMounted()", 1, true) ~= nil
          and call:find("RefreshCurrentPage", 1, true) == nil,
              g.label .. ": ...committing through a state pass and a panel reflow, never a page rebuild")
        if g.composite then
            check(body:find("noShowToggle = tools2.hoistToggle or nil", 1, true) ~= nil,
                  g.label .. ": the composite is told not to build its own toggle")
        else
            local guard = body:find("if not tools2.hoistToggle then", 1, true)
            local cb = body:find('GUI:CreateCheckbox(parent, L["' .. g.tick.name .. '"]', guard or 1, true)
            check(guard ~= nil and cb ~= nil and cb > guard,
                  g.label .. ": the builder builds that checkbox only when not hoisted")
        end
    else
        check(call:find('key = "', 1, true) == nil, g.label .. ": no header tick")
    end

    local mount = cardBuilder .. "({ group = band, parent = self.child, refreshStates = function() self:RefreshStates() end,"
        .. (g.tick and " hoistToggle = true," or "") .. " })"
    check(block:find(mount, 1, true) ~= nil,
          g.label .. (g.tick and ": mounts its builder with hoistToggle for its header tick"
                              or ": mounts its builder into the card's band"))
end

-- ============================================================
-- 4. THE PAGE GATE, THE ORIENTATION PICK AND THE COLOUR RESET
-- ============================================================
print("-- Resource Bar page: the gate, the orientation pick and the reset")
do
    check(PAGE:find("local function ResourceOffRow(d) return not (d or db).resourceBarEnabled end", 1, true) ~= nil,
          "gate: the page gate is named once")
    -- ☠ THE MASTER SWITCH STAYS IN THE BODY.
    local body = builderBody("BuildResourceSettingsGroup")
    check(body:find('GUI:CreateCheckbox(parent, L["Enable Resource Bar"], db, "resourceBarEnabled"', 1, true) ~= nil
      and body:find("resourceBarEnable.keepEnabled = true", 1, true) ~= nil,
          "gate: the builder still builds Enable Resource Bar, live under its own grey")
    check((sectionBlock("Settings")):find("hoistToggle", 1, true) == nil,
          "gate: ...and its card never hoists it")
    local s = PAGE:match("local function ResourceSettingsCardSummary%(d%)(.-)\n        end")
    check(s ~= nil and s:find('if d and not d.resourceBarEnabled then return L["Off"] end', 1, true) ~= nil,
          "gate: the first card's corner says Off while the bar is off")
    -- Every builder but the border carries the group gate it always had.
    for _, b in ipairs({ "BuildResourceSettingsGroup", "BuildResourceClassFilterGroup", "BuildResourceSizeGroup",
                         "BuildResourcePositionGroup", "BuildResourceAppearanceGroup",
                         "BuildResourceBackgroundGroup", "BuildResourceColorsGroup" }) do
        check(builderBody(b):find("group.disableChildrenOn = function(d) return not d.resourceBarEnabled end", 1, true) ~= nil,
              "gate: " .. b .. " keeps its group gate")
    end
    -- The border factory owns its group, so the gate goes in as its consumer gate.
    check(builderBody("BuildResourceBorderGroup"):find("disableWhen  = ResourceOffRow,", 1, true) ~= nil,
          "gate: the border's controls take the page gate through the factory")

    -- ☠ THE ORIENTATION PICK REACHES A PINNED SIZE PANEL.
    local gate = PAGE:match("local function OrientationChanged%(tools2%)(.-)\n        end")
    check(gate ~= nil and gate:find("tools2.refreshStates()", 1, true) ~= nil
      and gate:find("tools.ReflowMounted()", 1, true) ~= nil,
          "orientation: a state pass, then a reflow of every mounted panel")

    -- The colour reset repaints the card's own band, then any pinned copy.
    local colors = builderBody("BuildResourceColorsGroup")
    check(colors:find("if not tools2.popout then group:RefreshChildValues() end\n                tools.ReflowMounted(true)", 1, true) ~= nil,
          "reset: the card sweeps its own swatches and then any pinned copy's")

    local rebuilds = 0
    for _ in PAGE:gmatch("RefreshCurrentPage") do rebuilds = rebuilds + 1 end
    eq(rebuilds, 0, "no builder or tick rebuilds the page")
end

-- ============================================================
-- 5. FRAME LEVEL MOVED INTO POSITION
-- ============================================================
print("-- Resource Bar page: Frame Level inside Position")
do
    -- ☠ IN THE CARD BUILDER, NOT ADDED TO THE BAND AFTER IT. The pin mounts the
    -- builder it is handed; a slider bolted onto the band after the builder
    -- never reached a pinned Position panel.
    local card = builderBody("BuildResourcePositionCardGroup")
    local b = card:find("BuildResourcePositionGroup(tools2)", 1, true)
    local s = card:find('tools2.group:AddWidget(GUI:SetFrameLevelTooltip(GUI:CreateSlider(tools2.parent, L["Frame Level"], 0, 100, 1, db, "resourceBarFrameLevel", nil, function() DF:LightweightUpdateResourceBarFrameLevel() end, true)), 55)', 1, true)
    check(b ~= nil and s ~= nil and b < s,
          "frame level: the card builder is Position's builder, then the slider call -- same key, range, callbacks and tooltip")
    local block, call = sectionBlock("Position")
    check(call:find("BuildResourcePositionCardGroup", 1, true) ~= nil
      and block:find("BuildResourcePositionCardGroup({ group = band,", 1, true) ~= nil,
          "frame level: the pin and the card mount the same card builder -- a pinned Position panel has Frame Level")
    check(block:find("band:AddWidget", 1, true) == nil,
          "frame level: nothing is added to the Position band outside the builder")
    check(builderBody("BuildResourcePositionGroup"):find("Frame Level", 1, true) == nil,
          "frame level: the plain Position builder does not build the slider -- the card builder adds it")
end

-- ============================================================
-- 6. THE ORDER
-- ============================================================
print("-- Resource Bar page: the card order")
do
    local order = {}
    for name in PAGE:gmatch('OpenSection%(L%["([^"]+)"%]') do order[#order + 1] = name end
    eq(table.concat(order, " | "),
       "Settings | Class Filter | Size | Position | Bar Style | Background | Border | Resource Colors",
       "order: the cards open in reading order, which is the one-column fold's")
    check(SRC:find('CreateCopyButton(self.child, {"resourceBar"}, L["Resource Bar"], "bars_resource")', 1, true) ~= nil,
          "page: the copy button is untouched")
end

-- ============================================================
-- 7. ZERO NEW LOCALE STRINGS
-- ============================================================
-- ============================================================
-- POWER TYPE (resourceBarPowerBySpec): the Settings card's dropdown, lifted and
-- run against stubs -- its options, get/set and visibility are behaviour.
-- ============================================================
print("-- Resource Bar page: the Power Type dropdown (mana in forms)")
do
    local head = "local function BuildResourceSettingsGroup(tools2)"
    local a = SRC:find(head, 1, true)
    local b = a and SRC:find("\n        end\n", a, true)
    check(a ~= nil and b ~= nil, "lift: BuildResourceSettingsGroup")
    if a and b then
        local chunk = SRC:sub(a, b + #"\n        end") .. "\nreturn BuildResourceSettingsGroup"
        local specKey = 103
        local dropdown, watched
        local db = { resourceBarPowerBySpec = {} }
        local page = {}
        local DFs = {
            BAR_POWER_SPECS = { [102] = "DRUID", [103] = "DRUID", [104] = "DRUID", [105] = "DRUID",
                                [258] = "PRIEST", [262] = "SHAMAN" },
            BAR_POWER_FOREVER_KEY = "FOREVER",
        }
        function DFs:GetBarPowerSpecKey() return specKey end
        function DFs:UpdateAllFrames() end
        function DFs:UpdateAllPowerEventRegistration() end
        function DFs:WatchBarPowerSpec(w, fn) watched = { w = w, fn = fn } end
        local GUIs = { SelectedMode = "party" }
        local strip = {}
        function GUIs:CreateCheckbox(_, label, dbT, dbK)
            local w = { label = label, dbT = dbT, dbK = dbK }
            if dbK == "resourceBarManaStripEnabled" then strip.toggle = w end
            return w
        end
        function GUIs:CreateSlider(_, label, lo, hi, step, dbT, dbK)
            local w = { label = label, dbT = dbT, dbK = dbK }
            if dbK == "resourceBarManaStripHeight" then strip.height = w end
            return w
        end
        function GUIs:CreateDropdown(_, label, options, dbT, dbK, cb, get, set)
            local w = { label = label, options = options, dbT = dbT, dbK = dbK, cb = cb, get = get, set = set }
            function w:RebuildOptions(o) self.options = o end
            if label == "Power Type" then dropdown = w end
            if dbK == "resourceBarManaStripPosition" then strip.position = w end
            return w
        end
        local fn, err = loadstring(chunk, "=BuildResourceSettingsGroup")
        check(fn ~= nil, "lift: parses (" .. tostring(err) .. ")")
        if fn then
            setfenv(fn, setmetatable({
                DF = DFs, GUI = GUIs, db = db, self = page,
                L = setmetatable({}, { __index = function(_, k) return k end }),
                _G = { MANA = "Mana", INSANITY = "Insanity", MAELSTROM = "Maelstrom" },
            }, { __index = _G }))
            local build = fn()
            local group = { AddWidget = function(_, w) return w end }
            build({ group = group, parent = {}, refreshStates = function() end })
            check(dropdown ~= nil, "the Settings card builds a Power Type dropdown")
            if dropdown then
                eq(dropdown.dbT, nil, "...through custom get/set, never a raw db key")
                eq(dropdown.options.MATCH, "Match Form", "druid: the default reads Match Form")
                eq(dropdown.options.MANA, "Mana", "druid: the other choice reads Mana")
                eq(dropdown.get(), "MATCH", "an empty table reads as Match Form")
                dropdown.set("MANA")
                eq(db.resourceBarPowerBySpec[103], "MANA", "choosing Mana stores it under the spec ID")
                eq(dropdown.get(), "MANA", "...and reads back")
                specKey = 104
                eq(dropdown.get(), "MATCH", "another spec keeps its own choice")
                specKey = 103
                dropdown.set("MATCH")
                eq(db.resourceBarPowerBySpec[103], nil, "choosing Match Form clears the key (sparse)")
                eq(next(db.resourceBarPowerBySpec), nil, "...leaving the table empty")
                check(not dropdown.hideOn(), "shown for a druid on the party page")
                specKey = 258
                dropdown.refreshContent(dropdown)
                eq(dropdown.options.MATCH, "Insanity", "Shadow: the default reads Insanity")
                specKey = 262
                dropdown.refreshContent(dropdown)
                eq(dropdown.options.MATCH, "Maelstrom", "Elemental: the default reads Maelstrom")
                specKey = "FOREVER"
                dropdown.refreshContent(dropdown)
                eq(dropdown.options.MATCH, "Match Form", "Forever druid: Match Form")
                specKey = nil
                check(dropdown.hideOn(), "hidden for a spec with no choice (a warrior)")
                local before = next(db.resourceBarPowerBySpec)
                dropdown.set("MANA")
                eq(next(db.resourceBarPowerBySpec), before, "...and a write without a spec stores nothing")
                check(watched and watched.w == dropdown, "the dropdown is watched for a spec swap")
            end
            -- A unit frame page for another unit: the override is player-only.
            page.dfUFUnit = "target"
            dropdown = nil
            specKey = 103
            build({ group = group, parent = {}, refreshStates = function() end })
            check(dropdown and dropdown.hideOn(), "hidden on the target's unit frame page")
            page.dfUFUnit = "player"
            dropdown = nil
            build({ group = group, parent = {}, refreshStates = function() end })
            check(dropdown and not dropdown.hideOn(), "shown on the player's unit frame page")
            -- The mana strip: player-only like Power Type; Height / Position grey while off.
            for _, w in ipairs({ "toggle", "height", "position" }) do
                check(strip[w] ~= nil and not strip[w].hideOn(), "mana strip " .. w .. ": shown on the player's unit frame page")
            end
            if strip.position then
                eq(strip.position.options.ABOVE, "Above", "mana strip position: Above")
                eq(strip.position.options.BELOW, "Below", "mana strip position: Below")
            end
            check(strip.toggle and strip.toggle.disableOn == nil, "mana strip switch: never greys itself")
            check(strip.height and strip.height.disableOn({ resourceBarManaStripEnabled = false }), "mana strip height: grey while off")
            check(strip.height and not strip.height.disableOn({ resourceBarManaStripEnabled = true }), "...live while on")
            check(strip.position and strip.position.disableOn({ resourceBarManaStripEnabled = false }), "mana strip position: grey while off")
            page.dfUFUnit = "target"
            build({ group = group, parent = {}, refreshStates = function() end })
            for _, w in ipairs({ "toggle", "height", "position" }) do
                check(strip[w] and strip[w].hideOn(), "mana strip " .. w .. ": hidden on the target's unit frame page")
            end
            page.dfUFUnit = nil
            build({ group = group, parent = {}, refreshStates = function() end })
            for _, w in ipairs({ "toggle", "height", "position" }) do
                check(strip[w] and not strip[w].hideOn(), "mana strip " .. w .. ": shown on the party/raid page")
            end
        end
    end
end

print("-- Resource Bar page: every locale string the page asks for already ships")
do
    local ENUS = options_file_source("../DandersFrames/Locales/enUS.lua")
    local seen = {}
    for key in PAGE:gmatch('L%["([^"]+)"%]') do seen[key] = true end
    local missing = 0
    for key in pairs(seen) do
        if not ENUS:find('L["' .. key .. '"] = true', 1, true) then
            missing = missing + 1
            check(false, "locale: enUS ships L[\"" .. key .. "\"]")
        end
    end
    eq(missing, 0, "locale: the page adds no new string")
end
