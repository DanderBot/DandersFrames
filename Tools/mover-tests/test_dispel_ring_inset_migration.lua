local NS = ...

-- ============================================================
-- DISPEL RING INSET: DIRECTION FLIP + KEY RENAME
-- DandersFrames/Core.lua  DF:MigrateDispelRingInset
-- ------------------------------------------------------------
-- Dispel Border Inset used to pull inward on positive values while the icon
-- Border Inset beside it pushes outward. The setting now matches the icon
-- border, so the stored value is negated onto a new key (old key removed) and
-- nobody's ring moves. Presence-gated, so it has to be a no-op on a re-run and
-- must reach every place the value lives.
-- ============================================================

print("-- Dispel ring inset: flip + rename migration")

local src = df_file_source("Core.lua"):gsub("\r\n", "\n")
local body = src:match("(function DF:MigrateDispelRingInset%(%).-\nend\n)")
check(body ~= nil, "migration: function found in Core.lua")
if not body then return end

local DF = {}
local layouts = {}
DF.ForEachRaidLayoutOverride = function(profile, fn)
    for _, layout in ipairs(layouts[profile] or {}) do fn(layout) end
end
local run = assert(loadstring("local DF = ...\n" .. body .. "\nreturn DF"))(DF)

local function adCfg(v)
    return { debuffGroups = { { style = { BorderDispelInset = v } }, { style = {} }, "junk" } }
end

local shared = adCfg(3)
local profile = {
    party = { debuffDispelBorderInset = 2, auraDesigner = adCfg(-4) },
    raid  = { debuffDispelBorderInset = 0, auraDesigner = shared },
    auraDesignerPresets = { a = shared, b = adCfg(1) },   -- shared with raid: must flip ONCE
}
layouts[profile] = { { overrides = { debuffDispelBorderInset = -1 } }, { overrides = {} } }
local fresh = { party = { debuffDispelRingInset = 5 }, raid = {} }
DandersFramesDB_v2 = { profiles = { p = profile, f = fresh, bad = "x" } }

run:MigrateDispelRingInset()

eq(profile.party.debuffDispelRingInset, -2, "mode: 2 inward becomes -2 on the new key")
eq(profile.party.debuffDispelBorderInset, nil, "mode: old key removed")
eq(profile.raid.debuffDispelRingInset, 0, "mode: 0 stays 0")
eq(profile.party.auraDesigner.debuffGroups[1].style.BorderDispelRingInset, 4, "AD: group value negated")
eq(profile.party.auraDesigner.debuffGroups[1].style.BorderDispelInset, nil, "AD: old group key removed")
eq(profile.party.auraDesigner.debuffGroups[2].style.BorderDispelRingInset, nil, "AD: group without a value left alone")
eq(shared.debuffGroups[1].style.BorderDispelRingInset, -3, "AD: config shared by a mode and a preset flips once")
eq(profile.auraDesignerPresets.b.debuffGroups[1].style.BorderDispelRingInset, -1, "presets: reached")
eq(layouts[profile][1].overrides.debuffDispelRingInset, 1, "raid layout overrides: reached")
eq(layouts[profile][1].overrides.debuffDispelBorderInset, nil, "raid layout overrides: old key removed")
eq(fresh.party.debuffDispelRingInset, 5, "already-new profile untouched")

run:MigrateDispelRingInset()
eq(profile.party.debuffDispelRingInset, -2, "re-run: no double flip (old key is gone)")
eq(shared.debuffGroups[1].style.BorderDispelRingInset, -3, "re-run: AD no double flip")

-- An import landing an old export onto the already-migrated profile converts again.
profile.party.debuffDispelBorderInset = 6
run:MigrateDispelRingInset()
eq(profile.party.debuffDispelRingInset, -6, "import: old key arriving later is converted")

DandersFramesDB_v2 = nil
