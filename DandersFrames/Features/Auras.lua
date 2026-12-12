local addonName, DF = ...

-- ============================================================
-- AURA FILTERING SYSTEM
-- Hooks into Blizzard's raid frame aura filtering to capture results
-- ============================================================

-- Local caching of frequently used globals and WoW API for performance
local pairs, ipairs, type, pcall, wipe = pairs, ipairs, type, pcall, wipe
local C_UnitAuras = C_UnitAuras

-- Additional cached API for direct aura update (Tier 1 optimization)
local UnitExists = UnitExists
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local UnitIsConnected = UnitIsConnected
local UnitIsPlayer = UnitIsPlayer
local InCombatLockdown = InCombatLockdown
local issecretvalue = issecretvalue
local C_CurveUtil = C_CurveUtil

-- Forward declaration: this helper is defined later in the file, so the later
-- `function BuildDirectDefensiveFilters()` assigns to this file-local rather
-- than creating a global.
local BuildDirectDefensiveFilters

-- ============================================================
-- DIRECT AURA API PROVIDER
-- Queries C_UnitAuras directly with user-configured filter strings
-- Builds the native filter strings the 12.1 container rows consume.
-- ============================================================

-- ☠ RESOLVES LIVE ON EVERY READ. DO NOT turn this back into a plain capture.
--
-- This was `local AuraFilters = AuraUtil and AuraUtil.AuraFilters or {}` — a
-- ONCE-PER-SESSION bind at file load. `AuraUtil` is Blizzard's, and if it had not
-- loaded yet at that instant the local latched an EMPTY table for the whole session
-- with no way to recover: nothing re-read it, so every token below silently became
-- nil until the next /reload happened to win the race.
--
-- What that cost (12.1 launch, roughly 1 user in 10): with no BigDefensive token,
-- BuildDefensiveRowConfig's "all" fallback produced NO filter and NO candidateFilters,
-- normalizeFilters applied its last-ditch `{ f = "HELPFUL" }` default, and the
-- DEFENSIVE ICON row rendered EVERY helpful aura — food buffs, Sign of the Emissary.
-- A /reload "fixed" it permanently because the file re-executed and re-captured.
-- Nothing about a settings toggle can re-bind a file-scope local, which is why
-- toggling filters did not reliably help.
--
-- The proxy keeps every existing `AuraFilters.X` call site working unchanged while
-- reading through to Blizzard each time — so a late `AuraUtil` is picked up on the
-- next access instead of never. `__index` fires for every key because this table is
-- permanently empty. These are config-build paths, not per-frame ones, so the extra
-- hop is irrelevant.
--   ⚠ The literal "RAID" fallbacks at the two AuraFilters.Raid sites below are an idiom
-- that predates this: now redundant, but harmless — left alone rather than churn them.
local AuraFilters = setmetatable({}, {
    __index = function(_, key)
        local t = AuraUtil and AuraUtil.AuraFilters
        return t and t[key] or nil
    end,
})

-- Cached filter tables per mode (rebuilt only when settings change)
-- Each is nil (show all / unavailable) or a table of individual filter strings
-- e.g. {"HELPFUL|PLAYER", "HELPFUL|RAID", "HELPFUL|BIG_DEFENSIVE"}
local cachedPartyBuffFilters = nil
local cachedRaidBuffFilters = nil
local cachedDefensiveFilters = nil   -- mode-independent

-- Build the filter string for buffs. One native group: category selection is
-- expressed via candidateFilters spell-ID maps (see BuildAuraRowConfig), so the
-- filterString only carries HELPFUL + Only Mine.
--
-- Defensive Bar dedup, HALF ONE — the CATEGORY case. When the defensive bar has
-- no filter selection it falls back to Blizzard's BIG_DEFENSIVE category, whose
-- contents are not spell IDs and cannot be enumerated. The expressible
-- complement is the negated token: the grammar takes a "!" prefix on any
-- AuraFilters component (AuraUtil.AuraFilterNegationPrefix), which is how the
-- debuff row already keeps its groups disjoint. HALF TWO — the exact,
-- spell-ID case — is in BuildAuraRowConfig.
--
-- Gated on the bar actually being ON: excluding the category while nothing else
-- displays it would make those buffs invisible on every bar.
-- WoW Forever ships an EMPTY spell database (FilterRegistry/SpellDB.lua), so the
-- default category selection resolves to an include map with NOTHING in it and
-- the buff bar would show no buffs at all. Until Forever has its own database,
-- an empty result there falls back to Blizzard's own raid-frame buff rule (the
-- RAID token) instead. A custom filter with spells in it still wins.
local function UseForeverRaidBuffFallback(db)
    if not (DF.IS_FOREVER and DF.FilterRegistry) or db.directBuffShowAll then return false end
    local res = DF.FilterRegistry:ResolveSelection(db.buffFilterSelection, false)
    return res.kind == "include" and next(res.map) == nil
end

local function BuildDirectBuffFilters(db)
    local f = db.directBuffOnlyMine and "HELPFUL|PLAYER" or "HELPFUL"
    if UseForeverRaidBuffFallback(db) then
        f = f .. "|" .. (AuraFilters.Raid or "RAID")
    end
    if db.buffDeduplicateDefensives and db.defensiveIconEnabled
        and AuraFilters.BigDefensive and DF.FilterRegistry then
        local res = DF.FilterRegistry:ResolveSelection(db.defensiveFilterSelection, false)
        -- Only the "all" fallback is category-driven; include/exclude modes are
        -- spell-ID driven and handled exactly in HALF TWO.
        if res.kind ~= "include" and res.kind ~= "exclude" then
            f = f .. "|!" .. AuraFilters.BigDefensive
        end
    end
    return { f }
end

-- Blizzard's AuraUtil.DispellableDebuffTypes verbatim — the map form of the
-- Dispellable filter in "ALL" mode. Shared READ-ONLY by reference: Blizzard
-- reads it from candidateFilters, we never mutate it (each record's cf table
-- itself is per-record; only this inner map is shared).
local DISPEL_TYPES = { Magic = true, Curse = true, Disease = true, Poison = true, Bleed = true }

-- Shared with the dispel OVERLAY (Features/Dispel.lua), which needs the identical
-- map for its own "All Dispellable" mode. Exported rather than duplicated: a second
-- copy is exactly the drift hazard that retired DISPEL_ICON_TYPES. Read-only for
-- every consumer -- see the note above.
DF.DispelTypeMap = DISPEL_TYPES

-- ============================================================
-- ☠ THE ENGINE'S DISPEL FLAGS MISS TOTEM-BASED REMOVAL.
-- RAID_PLAYER_DISPELLABLE (and the RAID flag) are computed from the player's direct
-- dispel SPELLS, and a Shaman's poison answer is Poison Cleansing Totem -- not a
-- targeted dispel, so the engine never counts it.
--
-- This helper is the ONE place that knowledge lives. Returns the dispel-type
-- map the engine flag misses for the current character, or nil when there is
-- no gap -- consumed by the overlay's by-me slot plan (Features/Dispel.lua)
-- and the debuff row's by-me records (below), each of which pairs it with a
-- "|!RAID" negation (the player-dispellable token — see the dispelToken note
-- below for why it is RAID and not the raid-scoped RAID_PLAYER_DISPELLABLE)
-- so the repair never double-renders what the flag already catches.
--
-- ★ THIS WORKS IN COMBAT. ADDON Lua cannot read aura data in combat, but
-- candidateFilters are NOT evaluated by us: the container hands them to
-- AuraContainerUtil.DoesAuraPassCandidateFilters, and Blizzard_AuraContainer
-- declares `## UseSecureEnvironment: 1`, so that matcher is TRUSTED code
-- reading REAL values. Proof by something already shipping: maxDuration is
-- compared in the very same function, and Hide Long Debuffs works in combat.
-- ☠ "Secret to addons" and "secret to Blizzard's own filter" are different
-- questions -- do not collapse them.
--
-- ⚠ Real limits, which are narrower: includeSpellIDs / excludeSpellIDs (NOT
-- the dispel-type maps) are the pair gated by CanApplyIdentityCandidateFilters,
-- so a spell-ID filter is refused on a harmful aura on an assistable unit.
-- Type maps are outside that gate.
--
-- The repair is ADDITIVE because the overlay is ONE slot: there is no per-type slot
-- to relax, so the gap has to be added back as its own record (a per-type-slot design
-- could instead drop the token for that type's slot). An intersection with the token
-- (narrowing RAID_PLAYER_DISPELLABLE by includeDispelTypes) cannot add back a type the
-- token already dropped. BLEED via the Dwarf racial is repaired the same way (see
-- ENGINE_GAP_BLEED below).
--
-- ⚠ Re-checked on every call, never cached: the totem is a TALENT, so a cached answer
-- would survive exactly the event that changes it.
--
-- ☠ THE RE-DRIVE ROUTE: UpdateAllFrames does NOT bump auraLayoutVersion, and the drives
-- are version-gated, so the talent handler bumps the version itself (Core.lua) -- a talent
-- swap must not depend on a sibling feature's refresh to re-plan the overlay.
--
-- ☠☠ NOT IsPlayerSpell. On 12.1 that function EXISTS ONLY IF A CVAR IS ON: it lives in
-- Blizzard_DeprecatedSpellBook behind `if not GetCVarBool("loadDeprecationFallbacks")
-- then return end` and is absent from the 12.1 API documentation. With the CVar off it is
-- nil, an `IsPlayerSpell and ...` guard short-circuits, and the whole repair becomes a
-- SILENT NO-OP. C_SpellBook.IsSpellInSpellBook is the documented call, with
-- includeOverrides = true so a talent-granted override still counts.
--
-- ★ THREE OUTCOMES, NOT TWO. nil means "cannot tell" and is logged once --
-- distinct from a confident false. A capability probe that cannot run must say
-- so rather than quietly answering "no".
-- ============================================================
-- PLAYER DISPEL CAPABILITY (talent-aware)
-- ============================================================
-- ☠ THE ENGINE'S FLAG IS CLASS/SPEC SHAPED AND TALENTS ARE NOT PART OF IT — in BOTH
-- directions. It misses capability a talent GRANTS (a shaman's Poison Cleansing Totem) and
-- asserts capability a talent GATES (a priest's disease cure, which needs Improved Purify).
--
-- ★ THIS IS A SPELLBOOK QUESTION, NOT AN AURA QUESTION, which is why it is answerable at
-- all under the 12.1 lockdown. Aura DATA is sealed; the player's own spellbook never was.
--
-- ⚠ EVERY ID IN THIS TABLE NEEDS FIELD VALIDATION, class by class. A wrong ID silently
-- mis-renders dispels for a whole class, and offline there is no way to confirm one. That
-- is what `/df debug dispelcap` is for: it prints what we concluded and the spell that
-- concluded it, so a bad entry shows up as a disagreement with the character in front of
-- you rather than as a quietly wrong overlay. Entries marked UNVERIFIED have not been
-- checked on a live character yet.
--
-- ☠ `talent = true` selects the probe. C_SpellBook.IsSpellKnown answers "does the player
-- KNOW this", which is the only correct question for a talent; IsSpellInSpellBook answers
-- "should this appear in the spellbook" and returns TRUE FOR UNKNOWN TALENT ENTRIES by
-- Blizzard's own documentation.
--
-- ★ Spell IDs are game data, not authored code: cross-check each one against a source
-- that already uses it on retail rather than writing it from memory.
-- ⚠ Retail only: no classic/TBC entries (Abolish Poison, Devour Magic ranks, Disease
-- Cleansing Totem).
local DISPEL_SPELLS = {
    DRUID = {
        { id = 88423,  types = { Magic = true, Poison = true, Curse = true } },  -- Nature's Cure (Resto)
        { id = 2782,   types = { Poison = true, Curse = true } },                -- Remove Corruption
    },
    EVOKER = {
        { id = 360823, types = { Magic = true, Poison = true } },                -- Naturalize (Preservation)
        { id = 365585, types = { Poison = true } },                              -- Expunge (Devastation)
        { id = 374251, types = { Poison = true, Disease = true, Curse = true, Bleed = true } }, -- Cauterizing Flame
        { id = 378438, types = { Magic = true } },                               -- Scouring Flame (PvP talent)
    },
    HUNTER = {
        -- ☠ NEARLY MISSED ENTIRELY. Hunters dispel on retail through a talent-granted
        -- salve, which is why a from-memory table left the class out and would have treated
        -- every hunter as dispelling nothing.
        { id = 459517, types = { Poison = true, Disease = true }, talent = true },
    },
    MAGE = {
        -- ✅ Verified both ways on one character: unspecced it reads unknown, with default
        -- talents it reads known. ★ So a talent-gated spell does NOT always need `talent = true`:
        -- that flag exists only for grants the spellbook probe OVER-reports, which is the
        -- override-linked kind (Poison Cleansing Totem). An ordinary talent that simply is or is
        -- not in the book tracks correctly as a base entry. Flag only the ones that lie.
        { id = 475,    types = { Curse = true } },                               -- Remove Curse
        -- ⚠ Grants Magic AS WELL as Curse — the half a from-memory entry drops.
        -- ☠ 412113 WAS HERE AND DOES NOT RESOLVE ON RETAIL — "(name unavailable)" in the
        -- first mage dump; it would have contributed a Magic claim mages do not have. Verify
        -- each ID RESOLVES on retail -- that is what the name column exists for.
    },
    MONK = {
        { id = 115450, types = { Magic = true, Poison = true, Disease = true } },-- Detox (Mistweaver)
        -- ✅ Confirmed from the talent tooltip itself: SpellID 218164, "Removes all Poison and
        -- Disease effects", a talent NOT in the default loadout. So a monk who has not taken it
        -- genuinely cannot dispel, and reading unknown here is the right answer.
        -- ★ Another non-override talent that tracks correctly as a BASE entry, like the mage's
        -- Remove Curse — see the note on the talent flag above.
        { id = 218164, types = { Poison = true, Disease = true } },              -- Detox (Brewmaster/Windwalker)
        -- ⚠ Poison/Disease, NOT Magic. My first pass had this one exactly backwards.
        { id = 388874, types = { Poison = true, Disease = true }, talent = true },-- Improved Detox
    },
    PALADIN = {
        { id = 4987,   types = { Magic = true, Poison = true, Disease = true } },-- Cleanse (Holy)
        -- ☠ 1152 "Purify" IS NOT A RETAIL SPELL ("(name unavailable)" in a paladin dump) and
        -- does not belong here. ⚠ Verify each ID RESOLVES, not just that someone else uses it.
        { id = 213644, types = { Poison = true, Disease = true } },              -- Cleanse Toxins
    },
    PRIEST = {
        { id = 527,    types = { Magic = true } },                               -- Purify (Disc/Holy)
        { id = 32375,  types = { Magic = true } },                               -- Mass Dispel
        { id = 213634, types = { Disease = true } },                             -- Purify Disease (Shadow)
        -- ✅ Confirmed both directions in game.
        { id = 390632, types = { Disease = true }, talent = true },              -- Improved Purify
    },
    SHAMAN = {
        { id = 77130,  types = { Magic = true, Curse = true } },                 -- Purify Spirit (Resto)
        { id = 51886,  types = { Curse = true } },                               -- Cleanse Spirit
        -- ✅ Confirmed both directions in game.
        { id = 383013, types = { Poison = true }, talent = true },                -- Poison Cleansing Totem
    },
    WARLOCK = {
        -- ☠ A PET SPELL, and the only one here that is. Singe Magic belongs to the Imp, so
        -- the probe must ask the PET spellbook rather than the player's, and UNIT_PET joins the
        -- capability watcher.
        -- ✅ Verified both ways: unknown with no Imp out, known with one summoned. That is the
        -- only live proof the PET bank resolves at all -- a broken Enum.SpellBookSpellBank.Pet
        -- would show up as "?" here and nowhere else.
        { id = 89808,  types = { Magic = true }, pet = true },                   -- Singe Magic (Imp)
    },
}

-- Races whose racial clears a type no class spell covers. ✅ Dwarf/Bleed verified in game.
-- ☠ SELF ONLY — a racial cleanses its own caster. See GetEngineDispelFlagGaps.
local RACIAL_DISPEL = {
    Dwarf = { Bleed = true },   -- Stoneform
}

-- ⚠ Same three-outcome contract as the totem probe: nil means "could not tell", which is
-- NOT the same as false. A capability probe that cannot run must say so.
-- ☠☠ TWO PROBES, AND WHICH ONE IS RIGHT DEPENDS ON THE ENTRY.
--   talent entries -> IsSpellKnown. IsSpellInSpellBook returns TRUE FOR UNKNOWN TALENTS by
--     Blizzard's own doc, which is the over-report that showed poison for every shaman.
--   base entries   -> IsSpellInSpellBook with includeOverrides. A base spell replaced by an
--     upgraded version is still usable, and only the spellbook probe follows that chain;
--     IsSpellKnown on the superseded ID can answer false and lose the capability.
-- ⚠ Using one call for both is wrong in one direction or the other, which is why the peers
-- split it exactly here too. I had it as IsSpellKnown for everything and would have started
-- losing overridden base spells.
local function PlayerKnowsSpell(id, isTalent, isPet)
    local sb, en = C_SpellBook, Enum and Enum.SpellBookSpellBank
    if not (sb and en) then return nil end
    local bank = isPet and en.Pet or en.Player
    if not bank then return nil end
    if isTalent then
        if sb.IsSpellKnown then return sb.IsSpellKnown(id, bank) and true or false end
        -- No safe fallback for a talent: the spellbook probe would answer yes for one the
        -- player does not have, recreating the exact bug this exists to remove. Say
        -- "cannot tell" rather than guess.
        return nil
    end
    if sb.IsSpellInSpellBook then
        return sb.IsSpellInSpellBook(id, bank, true) and true or false
    end
    if sb.IsSpellKnown then return sb.IsSpellKnown(id, bank) and true or false end
    return nil
end

-- What can this player actually dispel, right now? Returns a type map plus a per-type note
-- of which spell granted it, for the debug dump. Never cached — a talent edit changes the
-- answer and a cached one would survive exactly that.
function DF:GetPlayerDispelCapability()
    local _, class = UnitClass("player")
    local types, via = {}, {}
    for _, entry in ipairs(DISPEL_SPELLS[class] or {}) do
        if PlayerKnowsSpell(entry.id, entry.talent, entry.pet) == true then
            for t in pairs(entry.types) do
                if not types[t] then
                    types[t] = true
                    via[t] = entry.id
                end
            end
        end
    end
    local _, race = UnitRace("player")
    local racial = race and RACIAL_DISPEL[race]
    return types, via, racial
end

-- Types this character demonstrably CANNOT cleanse, for subtracting from the engine's
-- answer. Returns nil when we should not act at all.
--
-- ★ CORRECT THE ENGINE, DO NOT REPLACE IT — Krathe's call, and the failure modes are the
-- argument. Driving the overlay purely from our own table would fail CLOSED: one wrong
-- spell ID, or a class nobody has curated, and that type silently stops showing at all.
-- Subtracting from the engine's answer fails OPEN — the worst a mistake does is show a
-- type you cannot actually cleanse, which is exactly what the overlay does today and is
-- plainly better than a healer not seeing a debuff they CAN cure.
--
-- ☠☠ THE FAIL-OPEN IS NOT AUTOMATIC, IT IS THIS PRECONDITION. If NOTHING in the class list
-- probed true, the table is not working for this character — bad IDs, an uncurated class,
-- a spellbook that has not populated yet — and its negatives are worth nothing, so we
-- subtract nothing and leave the engine's answer alone. Only once at least one spell has
-- proven the list functional HERE do we trust it to say what is missing.
-- ⚠ Types the class list does not cover at all are never excluded either: silence is not
-- evidence. A priest list carrying no Curse entry says nothing about curses.
--
-- ☠ THE PRECONDITION HAS A BLIND SPOT, AND THREE CLASSES LIVE ENTIRELY INSIDE IT.
-- HUNTER, WARLOCK and MAGE each have exactly one usable entry, and none of it is a
-- baseline always-known spell (talent salve / Imp pet spell / spec-tracked Remove
-- Curse). For them "the list proved functional" and "the capability is missing" can
-- NEVER separate: an untalented hunter probes empty, which reads identical to "the
-- table is broken here", so the bail above kept the engine's over-report forever for
-- exactly the players the subtraction exists for. For those classes an empty probe is
-- allowed to act, but only once it is shown to be a real answer and not an API failure:
--   (a) at least one probe answered a definitive false — PlayerKnowsSpell ran and said
--       no, rather than nil ("could not tell"); and
--   (b) at least one spell ID in the table is known to the game (C_Spell.GetSpellName
--       resolves) — the bad-ID failure mode the name column exists to catch.
-- Classes with a baseline dispel keep the strict bail: their empty probe still means
-- "spellbook not populated / table broken", never "genuinely dispels nothing".
local NO_BASELINE_DISPEL_CLASS = { HUNTER = true, WARLOCK = true, MAGE = true }

function DF:GetDispelTypesToExclude()
    -- WoW Forever: DISPEL_SPELLS is retail's list. A Forever Priest knows 527 (Dispel
    -- Magic there), which would make the table "prove" it can't cure Disease and hide
    -- diseases it can cure (Cure/Abolish Disease aren't listed). No subtraction until
    -- Forever has its own table.
    if DF.IS_FOREVER then return nil end
    local _, class = UnitClass("player")
    local entries = DISPEL_SPELLS[class]
    if not entries then return nil end          -- uncurated class: not our place to say

    local types = DF:GetPlayerDispelCapability()
    if next(types) == nil then
        -- the list proved nothing here; for a class with a baseline spell, do not act
        if not NO_BASELINE_DISPEL_CLASS[class] then return nil end
        -- Gated-only class: separate "the player genuinely lacks every capability
        -- spell" from "the probe could not run" — see the header note.
        local probeRan, idResolves = false, false
        for _, e in ipairs(entries) do
            if PlayerKnowsSpell(e.id, e.talent, e.pet) == false then probeRan = true end
            if C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(e.id) then idResolves = true end
        end
        if not (probeRan and idResolves) then return nil end
        -- Fall through: types is empty, so every covered type below is excluded —
        -- the genuine "this character dispels nothing" answer.
    end

    -- Every type this class can cleanse in principle, per the table above. Covered-but-not-
    -- known is what gets SUBTRACTED, so this set is the whole claim the correction rests on
    -- -- which is why the table is cross-checked against the peers rather than remembered.
    local covered = {}
    for _, e in ipairs(entries) do
        for t in pairs(e.types) do covered[t] = true end
    end

    local exclude
    for t in pairs(covered) do
        if not types[t] then
            exclude = exclude or {}
            exclude[t] = true
        end
    end
    return exclude
end

-- ☠ THE VALIDATION TOOL FOR THE TABLE ABOVE, and the reason it is safe to ship a table of
-- unverified spell IDs at all. Every ID is a claim about a class the author may not have
-- played; this prints the claim and the evidence side by side so a wrong one is visible on
-- the character that disproves it, rather than silently mis-rendering that class's overlay.
-- ⚠ Read the PROBE column: "known" means C_SpellBook.IsSpellKnown said yes, "unknown" means
-- it said no, and "?" means it could not answer — which for a talent entry is deliberate
-- (the spellbook fallback over-reports talents, so it is refused rather than guessed).
-- ☠ DECLARED HERE, BELOW ITS DATA, NOT BESIDE THE OTHER DEBUG DUMPS. The first cut sat
-- above DISPEL_SPELLS and PlayerKnowsSpell, so both compiled as nil GLOBALS — legal Lua
-- that parses clean and dies at the call. The `_ENV` globals diff is what caught it; it is
-- the second time this file has done it to me in one session.
function DF:DebugDispelCapability()
    local _, class = UnitClass("player")
    local _, race = UnitRace("player")
    local o = DF:Out("Dispel Capability", (class or "?") .. " / " .. (race or "?"))

    local entries = DISPEL_SPELLS[class]
    o:Section("Spells probed")
    if not entries then
        o:Line("No dispel spells are curated for this class — it is treated as dispelling "
            .. "nothing. If that is wrong, the class is missing from DISPEL_SPELLS.", "WARN")
    else
        for _, e in ipairs(entries) do
            local known = PlayerKnowsSpell(e.id, e.talent, e.pet)
            local list = {}
            for t in pairs(e.types) do list[#list + 1] = t end
            table.sort(list)
            local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(e.id)
            o:Line(string.format("%-7d %-24s %-8s %-22s%s%s",
                e.id, tostring(name or "(name unavailable)"),
                known == true and "known" or (known == false and "unknown" or "?"),
                table.concat(list, "/"),
                e.talent and " [talent]" or "",
                e.pet and " [pet]" or ""),
                known == true and "GOOD" or nil)
        end
    end

    local types, via, racial = DF:GetPlayerDispelCapability()
    o:Section("Conclusion — what DF thinks you can cleanse")
    local any = false
    for _, t in ipairs({ "Magic", "Curse", "Disease", "Poison", "Bleed" }) do
        local from = via[t]
        local racialFrom = racial and racial[t]
        if types[t] or racialFrom then
            any = true
            o:Line(string.format("%-8s yes   %s", t,
                from and ("via spell " .. from) or (racialFrom and ("via the " .. tostring(race)
                    .. " racial — SELF ONLY") or "")), "GOOD")
        else
            o:Line(string.format("%-8s no", t))
        end
    end
    if not any then
        o:Line("Nothing — 'Only Dispellable by You' should show an empty overlay.", "WARN")
    end

    -- ★ THE CONSEQUENCE, not just the conclusion. Capability alone does not tell you what
    -- the overlay will DO — only the subtraction does, and the subtraction is the half that
    -- can regress someone. Printing it is what makes this dump a safety check rather than
    -- a curiosity.
    o:Section("Effect on 'Only Dispellable by You'")
    local exclude = DF.GetDispelTypesToExclude and DF:GetDispelTypesToExclude()
    if not exclude then
        o:Line("Nothing subtracted — the engine's answer stands unchanged.")
        o:Line("Either this class is not in the table, nothing it can cleanse in principle "
            .. "is missing, or no spell probed known at all — that last one leaves the "
            .. "engine alone on purpose.", "NEUTRAL")
    else
        local list = {}
        for t in pairs(exclude) do list[#list + 1] = t end
        table.sort(list)
        o:Line("Subtracting: " .. table.concat(list, ", "), "GOOD")
        o:Line("These are types this class CAN cleanse in principle, that you cannot right "
            .. "now. If any of them is wrong, a dispel you have is being hidden — that is "
            .. "the one failure worth reporting immediately.", "WARN")
    end

    o:Section("Cross-check")
    o:Line("Compare the yes/no column against the character in front of you. A row that "
        .. "disagrees means that entry's spell ID or its talent gating is wrong, not that "
        .. "the feature is broken.", "NEUTRAL")
    o:Line("⚠ The check that matters is the NAME column: if a row resolves to a spell that "
        .. "is not the one the comment claims, that ID is wrong and its types are being "
        .. "attributed to the wrong ability.", "NEUTRAL")
end

local ENGINE_GAP_POISON = { Poison = true }
-- ★ THE RACIAL GAP. RAID_PLAYER_DISPELLABLE knows class and spec dispels, and NOTHING a
-- class learns removes a Bleed -- only the Dwarf racial, Stoneform. So without this, "Only
-- Dispellable by You" can never light for a bleed, for anybody, ever.
-- ☠ SELF ONLY, and BLEED only. A racial cleanses its own caster, so it says nothing about
-- anyone else's frame -- hence the selfOnly argument rather than a class-wide answer.
-- Stoneform also clears poison/disease/curse, but any class that dispels those already
-- passes the token, and treating a two-minute racial as a dispel would overlay most of
-- what a dwarf ever catches.
local ENGINE_GAP_BLEED  = { Bleed = true }
local ENGINE_GAP_BOTH   = { Poison = true, Bleed = true }   -- a dwarf shaman is a real thing
local POISON_CLEANSING_TOTEM = 383013
local warnedNoSpellProbe = false
local function KnowsPoisonCleansingTotem()
    local sb = C_SpellBook
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    if sb and bank then
        -- ☠☠ IsSpellKnown, NOT IsSpellInSpellBook. THE TWO ANSWER DIFFERENT QUESTIONS and
        -- we shipped the wrong one — Blizzard's own documentation says so outright:
        --   IsSpellInSpellBook — "Returns true if a spell should be found in the spellbook.
        --     This function CAN ALSO RETURN TRUE FOR SPELLS THAT AREN'T KNOWN, such as
        --     override spells granted by an aura linked to CLASS TALENTS."
        --   IsSpellKnown      — "Returns true if a player KNOWS a spell."
        -- Poison Cleansing Totem is precisely a talent-linked entry, so the spellbook probe
        -- answered true for every shaman alive and the poison gap slot was added whether or
        -- not the totem was talented. Field-reported: "it's still showing when they don't
        -- have the totem talent. It's a half fix."
        -- ⚠ A capability probe must ask about the CAPABILITY. "Would this appear in the
        -- spellbook UI" is a rendering question and was never the right one.
        if sb.IsSpellKnown then
            return sb.IsSpellKnown(POISON_CLEANSING_TOTEM, bank) and true or false
        end
        -- ⚠ LAST RESORT, AND IT OVER-REPORTS — see above. Kept only so a build without
        -- IsSpellKnown still repairs the gap for the shamans who DO have the totem, at the
        -- cost of also repairing it for those who do not. Better than the feature being
        -- silently dead, worse than being right.
        if sb.IsSpellInSpellBook then
            return sb.IsSpellInSpellBook(POISON_CLEANSING_TOTEM, bank, true) and true or false
        end
    end
    -- Deprecation shim; present only with loadDeprecationFallbacks on.
    if IsPlayerSpell then
        return IsPlayerSpell(POISON_CLEANSING_TOTEM) and true or false
    end
    if not warnedNoSpellProbe then
        warnedNoSpellProbe = true
        if DF.DebugError then
            if DF:DebugActive("DISPEL") then
                DF:DebugError("DISPEL", "no spellbook API available - cannot test for "
                    .. "Poison Cleansing Totem; the Shaman dispel-flag repair is inactive")
            end
        end
    end
    return nil
end

-- selfOnly: pass true ONLY for the player's own frame. It adds the racial (Bleed) half,
-- which is meaningless on anyone else's frame. Omit it and the answer is the class-wide
-- one, which is what the debuff row wants — the row builds its records per db, not per
-- frame, so it has no self to distinguish and must not claim one.
function DF:GetEngineDispelFlagGaps(selfOnly)
    local _, class = UnitClass("player")
    -- ⚠ Three outcomes upstream: KnowsPoisonCleansingTotem returns nil for "cannot tell".
    -- Collapsed to false here, as it always was — an unreadable probe must not assert a
    -- capability, and it has already logged itself once.
    local poison = class == "SHAMAN" and KnowsPoisonCleansingTotem() == true
    local bleed = false
    if selfOnly then
        local _, race = UnitRace("player")
        bleed = race == "Dwarf"
    end
    if poison and bleed then return ENGINE_GAP_BOTH end
    if poison then return ENGINE_GAP_POISON end
    if bleed then return ENGINE_GAP_BLEED end
    return nil
end

-- The retired Raid row, onto Dispellable By Me (the same set once talent-corrected).
-- Works on the Debuff Bar's flat keys and, with `sel`, an Aura Designer group's
-- selection. Show: a Raid tick becomes a By Me tick unless Dispellable is already
-- shown (By Me is the same set, All a superset) or hidden. Hide: a Raid tick becomes a
-- Hide on Dispellable unless that row is shown or already hidden -- Show and Hide share
-- one By Me / All dropdown, so "show All, hide mine" cannot survive and shows All.
-- The engine still reads a stray Raid tick as By Me (BuildDirectDebuffFilters).
function DF:MigrateRaidDebuffRow(t, sel)
    local showRaid, hideRaid = sel and "raid" or "debuffFilterRaid", sel and "hideRaid" or "debuffHideRaid"
    local showDisp, hideDisp = sel and "dispellable" or "debuffFilterDispellable", sel and "hideDispellable" or "debuffHideDispellable"
    local modeKey = sel and "dispellableMode" or "directDebuffDispellableMode"
    local cleared = false          -- the bar keeps the key at its default; a group drops it
    if sel then cleared = nil end
    local showR, hideR = t[showRaid] == true, t[hideRaid] == true
    if not (showR or hideR) then return end
    -- A tick already on the Dispellable row wins: a Hide there already removed
    -- everything this row added. Both Raid boxes ticked meant Hide, since Hide holds.
    if not t[showDisp] and not t[hideDisp] then
        if hideR then t[hideDisp] = true else t[showDisp] = true end
        t[modeKey] = "PLAYER"
    end
    if showR then t[showRaid] = cleared end
    if hideR then t[hideRaid] = cleared end
end

-- The same move for raid auto-layout overrides. An override only holds what differs
-- from the base, so migrating it alone is wrong both ways: a layout overriding Raid
-- off on a base with Raid on would inherit the base's new Dispellable tick. Each
-- layout's effective row is migrated against the base's own result instead, and the
-- override keeps whatever still differs. ⚠ Must run BEFORE the base is migrated.
local RAID_ROW_KEYS = {
    "debuffFilterRaid", "debuffHideRaid", "debuffFilterDispellable",
    "debuffHideDispellable", "directDebuffDispellableMode",
}
function DF:MigrateRaidDebuffOverrides(baseDb, autoDb)
    if type(baseDb) ~= "table" or type(autoDb) ~= "table" then return end
    local function snapshot(ov)
        local s = {}
        for _, k in ipairs(RAID_ROW_KEYS) do
            local v = baseDb[k]
            if ov and ov[k] ~= nil then v = ov[k] end
            s[k] = v
        end
        return s
    end
    local baseAfter = snapshot(nil)
    DF:MigrateRaidDebuffRow(baseAfter)
    local function migrateLayout(layout)
        local ov = layout and layout.overrides
        if type(ov) ~= "table" then return end
        if ov.debuffFilterRaid == nil and ov.debuffHideRaid == nil
            and baseDb.debuffFilterRaid ~= true and baseDb.debuffHideRaid ~= true then
            return
        end
        local eff = snapshot(ov)
        DF:MigrateRaidDebuffRow(eff)
        for _, k in ipairs(RAID_ROW_KEYS) do
            if eff[k] ~= baseAfter[k] or ov[k] ~= nil then ov[k] = eff[k] end
        end
        -- The row is gone; the base's cleared value is what a layout inherits.
        ov.debuffFilterRaid, ov.debuffHideRaid = nil, nil
    end
    for _, ctKey in ipairs({ "instanced", "openWorld" }) do
        local ct = autoDb[ctKey]
        if type(ct) == "table" and type(ct.profiles) == "table" then
            for _, layout in pairs(ct.profiles) do migrateLayout(layout) end
        end
    end
    if type(autoDb.mythic) == "table" then migrateLayout(autoDb.mythic.profile) end
end

-- Whether a frame showing `unit` gets the racial (self-only) gap: the player is a Dwarf
-- and the unit is the player. Asked per drive, never stored on the frame as the answer --
-- header children are reassigned to other units without a layout bump. Non-Dwarves
-- short-circuit before UnitIsUnit (this runs on the per-UNIT_AURA paths).
local racialDispelRace
function DF:IsRacialDispelSelf(unit)
    if racialDispelRace == nil then
        local _, race = UnitRace("player")
        if race == nil then return false end
        racialDispelRace = race == "Dwarf"
    end
    return racialDispelRace and unit ~= nil and DF.UnitIsUnit(unit, "player") and true or false
end

-- ☠☠ A TALENT EDIT DOES NOT FIRE A SPEC EVENT, AND THE SPELLBOOK GRANT LANDS LATE.
-- PLAYER_TALENT_UPDATE is not the signal: talent edits do not necessarily raise it, and
-- even when something does fire, the spell is not KNOWN yet when we probe — the grant
-- arrives with SPELLS_CHANGED afterwards. Net effect, field-reported: untalenting the
-- totem removed the poison gap (the spell goes away promptly) while re-talenting it never
-- brought it back, because the only re-plan happened before the spellbook caught up and
-- nothing re-asked afterwards. One-way, which is the same shape as every other missing
-- trigger this week: the state has an edge, and only one side of it had a listener.
--
-- ⚠ Both events, for the two different lags — the trait config landing, and the spellbook
-- grant that follows it.
--
-- ★ FLIP-GATED. SPELLS_CHANGED fires constantly (every login, every book open, every
-- temporary grant), so the version is bumped only when the CAPABILITY actually changes.
-- The cache here exists solely to detect that flip — the probe itself stays uncached, so
-- every real read is still live. Shamans only: nobody else can hold this talent, so no
-- other class pays an event registration for it.
-- ⚠ ANY DISPEL-CAPABLE CLASS, not just shamans. The first cut watched SHAMAN alone because
-- the totem was the only known case; a priest's disease cure is talent-gated the same way
-- and would have sat stale until a reload. The predicate is "does this class have a
-- curated dispel list", which is the same set the capability table can answer for.
do
    local _, playerClass = UnitClass("player")
    if DISPEL_SPELLS[playerClass] then
        -- ☠ COMPARE THE RESULT, NOT THE INPUT. The first cut serialised the raw
        -- capability set and invalidated on any flip — but the layout consumes
        -- GetDispelTypesToExclude, not the capability itself, and the two do not move
        -- together: a warlock's sig flips on every Imp death/sacrifice/swap mid-combat,
        -- and for most of those flips the derived exclusion is identical before and
        -- after. Re-planning every row for a no-op answer is pure cost, so the watcher
        -- hashes what the layout actually reads and fires only when THAT moves.
        local function exclusionSig()
            local ex = DF.GetDispelTypesToExclude and DF:GetDispelTypesToExclude()
            if not ex then return "-" end
            local list = {}
            for t in pairs(ex) do list[#list + 1] = t end
            table.sort(list)
            return table.concat(list, ",")
        end
        -- Seeded at creation, not nil (the poolBaseline pattern): the first
        -- SPELLS_CHANGED after login always fires, and comparing it against a nil seed
        -- forced a full invalidate on every fresh session for a state that had not
        -- changed at all.
        local lastKnown = exclusionSig()
        local capWatcher = CreateFrame("Frame")
        capWatcher:RegisterEvent("TRAIT_CONFIG_UPDATED")
        capWatcher:RegisterEvent("SPELLS_CHANGED")
        -- ⚠ Warlock's only dispel is the Imp's, so summoning or swapping a pet changes what
        -- the player can cleanse without any talent or spellbook event firing. Both peers
        -- re-check on this event for the same reason.
        capWatcher:RegisterUnitEvent("UNIT_PET", "player")
        capWatcher:SetScript("OnEvent", function()
            local now = exclusionSig()
            if now == lastKnown then return end
            local before = lastKnown
            lastKnown = now
            if DF:DebugActive("DISPEL") then
                DF:Debug("DISPEL", "dispel exclusion changed: [%s] -> [%s] (re-planning)",
                    tostring(before), now)
            end
            if DF.InvalidateAuraLayout then DF:InvalidateAuraLayout() end
        end)
    end
end

-- Build the debuff filter records (native 12.1 category filters).
-- Returns nil (show all) or an array of records { filter, key, candidateFilters }
-- — the record form normalizeFilters accepts; each record becomes one container
-- group behind the single visual debuff row.
--
-- Dedup at build time (token ownership order: dispel > cc > raid): a group's
-- filterString appends "|!TOKEN" for every enabled token-backed filter with
-- higher priority than itself; the boolean-backed groups (bossrole, priority)
-- negate ALL enabled token filters. Dispellable "ALL" and "ANY" modes are BOTH
-- token-backed (DISPELLABLE) and dedup via "|!DISPELLABLE" negations -- ALL
-- moved off the includeDispelTypes map because one canonical filter component
-- beats a five-entry copy of Blizzard's own type list (NOT for the secrecy
-- reason the introducing commit gave -- see the dispelTypeToken note in
-- BuildDirectDebuffFilters). Only a token-less client degrades to the map
-- form, includes and excludes together, which is equivalent. A record never
-- negates its own token. Priority×Boss/Role overlap is accepted (bools can't
-- be negated).
--
-- `claimed` (C1 row-claim dedup, ROW path only — nil on the AD facade path):
-- the set of categories owned by enabled Aura Designer debuff groups
-- (DF:GetClaimedDebuffCategories — keys boss/role/priority/crowdControl/raid/
-- dispellable). A claimed category's RECORD is dropped from the row, but its
-- negation / exclude-dispel contributions to the OTHER records are KEPT — the
-- AD group displays those auras, so the row must keep excluding them
-- everywhere. Dispellable claims are mode-agnostic (a group claiming
-- dispellable in either mode drops the row's dispel record whatever the row's
-- own mode is — simplest rule). Boss/role narrow independently: claiming only
-- boss while the row shows boss+role narrows the record to isRoleAura.
-- (A narrowed record keeps the accepted Priority×Boss/Role bool overlap above —
-- narrowing only shrinks the record's own flag, it never adds new negations.)
-- Show All short-circuits BEFORE claims — an ALL-mode row never consults them.
-- When claims empty a NON-empty selection the return is an EMPTY array (render
-- nothing) — distinct from nil (show all); normalizeFilters would map {} back
-- to show-all, so DriveDebuffFactory intercepts the empty list and parks the
-- row instead of building a container from it.
-- A maxDuration no aura reaches: rejects permanent debuffs (duration 0 fails the
-- engine's `> 0` half) and nothing else.
local PERMANENT_DEBUFF_CAP = 2147483647

-- The row's Hide Long Debuffs cap in seconds, or nil. Seconds exist for short
-- encounter mechanics; any other unit value reads the original minutes slider, so
-- a profile that never touched the unit behaves exactly as before.
local function DebuffMaxDuration(db)
    if not db.debuffMaxDurationEnabled then return nil end
    if db.debuffMaxDurationUnit == "SECONDS" then
        local sec = tonumber(db.debuffMaxDurationSeconds) or 0
        return sec > 0 and sec or nil
    end
    local min = tonumber(db.debuffMaxDurationMinutes) or 0
    return min > 0 and min * 60 or nil
end

local function filterHasToken(filter, token)
    for own in filter:gmatch("[^|]+") do
        if own == token then return true end
    end
    return false
end

-- The token-backed categories past the original five, in declaration order. Each
-- record negates every enabled one above it, so they tile instead of repeating.
-- `claim` is the Aura Designer selection key that takes a category off the row.
local EXTRA_TOKEN_CATEGORIES = {
    { flag = "Important",        claim = "important",        token = "Important",             key = "important" },
    { flag = "RaidInCombat",     claim = "raidInCombat",     token = "RaidInCombat",          key = "raidcombat" },
    -- Cast By You. Its record also gets isFromPlayerOrPlayerPet = true from the
    -- container's caster lock (applyCasterLock), so a caster the client cannot
    -- resolve fails closed.
    { flag = "Mine",             claim = "mine",             token = "Player",                key = "mine" },
}
-- Per-type picks: db suffix -> dispelName as the engine compares it.
local DISPEL_TYPE_CATEGORIES = {
    { flag = "Magic",   claim = "magic",   type = "Magic" },
    { flag = "Curse",   claim = "curse",   type = "Curse" },
    { flag = "Poison",  claim = "poison",  type = "Poison" },
    { flag = "Disease", claim = "disease", type = "Disease" },
    { flag = "Bleed",   claim = "bleed",   type = "Bleed" },
}

-- The Hide column: debuffs that must not show, in either base and whatever the
-- Show column picked. Returns the candidate booleans to AND onto every record, the
-- tokens to negate in every filter string, and whether the two together exclude
-- everything. Every key here is applied by the engine outside the identity gate,
-- so it holds on friendly units. Nil when nothing is hidden, which leaves the
-- builder's output untouched.
local function DebuffHideSpec(db, uncleansable, gap)
    local cf, tokens = {}, {}
    -- Hide Dispellable By Me hides RAID minus the uncleansable types. A record built on
    -- the positive RAID token is narrowed to that band instead of dropped (see
    -- applyDebuffHides). Hide Raid is the same set: on a debuff, Blizzard's RAID flag
    -- means "your class can dispel it", so the Raid row is talent-corrected like By Me.
    local byMeBand
    local function addToken(t)
        if t and not filterHasToken(table.concat(tokens, "|"), t) then tokens[#tokens + 1] = t end
    end
    -- isFromPlayerOrPlayerPet means "a player cast it" (any player), so hiding
    -- non-player debuffs keeps only player-cast ones, and vice versa.
    if db.debuffHideNonPlayer then cf.isFromPlayerOrPlayerPet = true end
    if db.debuffHidePlayer then cf.isFromPlayerOrPlayerPet = false end
    local nothing = (db.debuffHideNonPlayer and db.debuffHidePlayer) and true or false
    if db.debuffHideBoss then cf.isBossAura = false end
    if db.debuffHideRole then cf.isRoleAura = false end
    if db.debuffHidePriority then cf.isPriorityAura = false end
    if db.debuffHideCrowdControl then addToken(AuraFilters.CrowdControl) end
    -- Follows the same dispel-mode dropdown the Show side uses.
    local mode = db.directDebuffDispellableMode
    local hideAll = db.debuffHideDispellable and (mode == "ALL" or mode == "ANY")
    if hideAll then
        if AuraFilters.Dispellable then
            addToken(AuraFilters.Dispellable)
        else
            cf.excludeDispelTypes = DISPEL_TYPES
        end
    end
    if db.debuffHideRaid or (db.debuffHideDispellable and not hideAll) then
        addToken(AuraFilters.Raid or "RAID")
        if uncleansable and next(uncleansable) then byMeBand = uncleansable end
        -- The types the engine flag misses but this character cleanses (Shaman poison
        -- via totem) are by-me too: the Show side adds them back, so Hide removes them.
        if gap then
            local ex = {}
            for k in pairs(cf.excludeDispelTypes or {}) do ex[k] = true end
            for k in pairs(gap) do ex[k] = true end
            cf.excludeDispelTypes = ex
        end
    end
    for _, c in ipairs(EXTRA_TOKEN_CATEGORIES) do
        if db["debuffHide" .. c.flag] then addToken(AuraFilters[c.token]) end
    end
    local types
    for _, c in ipairs(DISPEL_TYPE_CATEGORIES) do
        if db["debuffHide" .. c.flag] then
            types = types or {}
            types[c.type] = true
        end
    end
    if types then
        local ex = {}
        for k in pairs(cf.excludeDispelTypes or {}) do ex[k] = true end
        for k in pairs(types) do ex[k] = true end
        cf.excludeDispelTypes = ex
    end
    if next(cf) == nil and #tokens == 0 and not nothing then return nil end
    return { cf = cf, tokens = tokens, nothing = nothing, byMeBand = byMeBand }
end

-- AND a hide spec onto each record. A record that positively asserts what is
-- hidden (a boss record under Hide Boss, HARMFUL|RAID under Hide Raid) can match
-- nothing and is dropped rather than given a self-contradicting filter. Dispel
-- types merge: a record that includes types loses the hidden ones (and goes when
-- none are left), any other record excludes them. Never mutates a shared table.
-- Returns a new list; an empty one tells the drive to park the row.
local function applyDebuffHides(list, hide)
    if not hide then return list end
    if hide.nothing then return {} end
    local exTypes = hide.cf.excludeDispelTypes
    local out = {}
    for _, rec in ipairs(list) do
        local keep = true
        local narrowTo   -- set when a positive-RAID record survives Hide By Me as its band
        for _, tok in ipairs(hide.tokens) do
            if filterHasToken(rec.filter, tok) then
                if tok == "RAID" and hide.byMeBand then
                    narrowTo = hide.byMeBand
                else
                    keep = false; break
                end
            end
        end
        local cf = rec.candidateFilters
        if keep and narrowTo then
            local inc = {}
            for t in pairs(narrowTo) do
                local okInc = not (cf and cf.includeDispelTypes) or cf.includeDispelTypes[t]
                local okEx = not (cf and cf.excludeDispelTypes and cf.excludeDispelTypes[t])
                if okInc and okEx then inc[t] = true end
            end
            if next(inc) == nil then
                keep = false
            else
                local ncf = {}
                for k, v in pairs(cf or {}) do
                    if k ~= "includeDispelTypes" and k ~= "excludeDispelTypes" then ncf[k] = v end
                end
                ncf.includeDispelTypes = inc
                cf = ncf
                rec.candidateFilters = ncf
            end
        end
        if keep and cf then
            for k, v in pairs(hide.cf) do
                if k ~= "excludeDispelTypes" and cf[k] ~= nil and cf[k] ~= v then keep = false; break end
            end
        end
        local newInc, newEx
        if keep and exTypes then
            if cf and cf.includeDispelTypes then
                newInc = {}
                for t in pairs(cf.includeDispelTypes) do
                    if not exTypes[t] then newInc[t] = true end
                end
                if next(newInc) == nil then keep = false end
            else
                newEx = {}
                for t in pairs(cf and cf.excludeDispelTypes or {}) do newEx[t] = true end
                for t in pairs(exTypes) do newEx[t] = true end
            end
        end
        if keep then
            for _, tok in ipairs(hide.tokens) do
                if not (narrowTo and tok == "RAID") and not filterHasToken(rec.filter, "!" .. tok) then
                    rec.filter = rec.filter .. "|!" .. tok
                end
            end
            if next(hide.cf) then
                cf = cf or {}
                for k, v in pairs(hide.cf) do
                    if k ~= "excludeDispelTypes" then cf[k] = v end
                end
                if newInc then cf.includeDispelTypes = newInc end
                if newEx then cf.excludeDispelTypes = newEx end
                rec.candidateFilters = cf
            end
            out[#out + 1] = rec
        end
    end
    return out
end

-- ☠ "NOT BY ME" IS NOT "!RAID" WHEN THE ENGINE OVER-REPORTS. The by-me set is RAID minus
-- the types this character cannot really cleanse (GetDispelTypesToExclude: an untalented
-- dispel the engine still flags). A record that subtracts by-me with "!RAID" therefore also
-- loses RAID-flagged debuffs of those types -- which the by-me record excludes too, so they
-- showed nowhere (a priest without Improved Purify lost every mob disease from Non-Player).
-- Each such record gets a twin restricted to exactly that band: the same filter with the
-- positive token, includeDispelTypes = the uncleansable types. Not built when a Hide on
-- every dispellable removes the band anyway.
local function addUncleansableTwins(list, uncleansable)
    if not uncleansable or next(uncleansable) == nil then return list end
    local out = {}
    for _, rec in ipairs(list) do
        out[#out + 1] = rec
        if filterHasToken(rec.filter, "!RAID") and not filterHasToken(rec.filter, "RAID") then
            local cf = rec.candidateFilters
            local inc = {}
            for t in pairs(uncleansable) do
                local okInc = not (cf and cf.includeDispelTypes) or cf.includeDispelTypes[t]
                local okEx = not (cf and cf.excludeDispelTypes and cf.excludeDispelTypes[t])
                if okInc and okEx then inc[t] = true end
            end
            if next(inc) then
                local twinCF = {}
                for k, v in pairs(cf or {}) do
                    if k ~= "includeDispelTypes" and k ~= "excludeDispelTypes" then twinCF[k] = v end
                end
                twinCF.includeDispelTypes = inc
                -- Token by token: a pattern swap would also bite "!RAID_IN_COMBAT".
                local parts = {}
                for own in rec.filter:gmatch("[^|]+") do
                    parts[#parts + 1] = (own == "!RAID") and "RAID" or own
                end
                out[#out + 1] = { filter = table.concat(parts, "|"), key = rec.key .. "+u",
                                  candidateFilters = twinCF, style = rec.style }
            end
        end
    end
    return out
end

-- The Aura Designer claims on the new categories, as a hide spec: a claimed token
-- category is negated off every row record and claimed dispel types are excluded,
-- the same subtraction the original five get through claimNegStr/claimNegCF.
local function DebuffExtraClaimSpec(claimed)
    if not claimed then return nil end
    local tokens, types = {}, nil
    for _, c in ipairs(EXTRA_TOKEN_CATEGORIES) do
        local t = claimed[c.claim] and AuraFilters[c.token]
        if t then tokens[#tokens + 1] = t end
    end
    for _, c in ipairs(DISPEL_TYPE_CATEGORIES) do
        if claimed[c.claim] then
            types = types or {}
            types[c.type] = true
        end
    end
    if #tokens == 0 and not types then return nil end
    return { tokens = tokens, cf = { excludeDispelTypes = types }, nothing = false }
end

-- MATCH ALL (Aura Designer debuff groups): a debuff shows only if it fits EVERY ticked
-- Show category, so the categories AND into one record instead of tiling into many.
-- Dispel-type picks OR into one term (a debuff has a single type). By Me is two disjoint
-- variants -- the engine flag minus the uncleansable types, and the types the flag
-- misses -- each ANDed with the rest. Claims from earlier groups are subtracted the way
-- a Hide is (a record wholly inside a claimed category goes), then the group's own
-- hides, then the uncleansable twins.
local function BuildMatchAllDebuffRecords(db, claimed, hide, uncleansable, cantCleanseAll, engineGap)
    local tokens, cf, any, possible = { "HARMFUL" }, {}, false, true
    local function tok(t)
        if t and not filterHasToken(table.concat(tokens, "|"), t) then tokens[#tokens + 1] = t end
    end
    local function flag(k, v)
        if cf[k] ~= nil and cf[k] ~= v then possible = false end
        cf[k] = v
    end
    if db.debuffFilterBoss then any = true; flag("isBossAura", true) end
    if db.debuffFilterRole then any = true; flag("isRoleAura", true) end
    if db.debuffFilterPriority then any = true; flag("isPriorityAura", true) end
    if db.debuffFilterCrowdControl then any = true; tok(AuraFilters.CrowdControl) end
    for _, c in ipairs(EXTRA_TOKEN_CATEGORIES) do
        if db["debuffFilter" .. c.flag] then any = true; tok(AuraFilters[c.token]) end
    end
    if db.debuffFilterMine then flag("isFromPlayerOrPlayerPet", true) end
    if db.debuffFilterNonPlayer then any = true; flag("isFromPlayerOrPlayerPet", false) end
    if db.debuffFilterPlayer then any = true; flag("isFromPlayerOrPlayerPet", true) end
    local showTypes
    for _, c in ipairs(DISPEL_TYPE_CATEGORIES) do
        if db["debuffFilter" .. c.flag] then
            any = true
            showTypes = showTypes or {}
            showTypes[c.type] = true
        end
    end
    if showTypes then cf.includeDispelTypes = showTypes end

    local variants = { {} }
    -- The Raid row is By Me (see BuildDirectDebuffFilters); ANDed with All it is By Me too.
    if db.debuffFilterDispellable or db.debuffFilterRaid then
        any = true
        local mode = db.directDebuffDispellableMode
        if not db.debuffFilterRaid and (mode == "ALL" or mode == "ANY") then
            if AuraFilters.Dispellable then
                variants = { { tok = AuraFilters.Dispellable } }
            else
                variants = { { include = DISPEL_TYPES } }
            end
        else
            variants = { { tok = AuraFilters.Raid or "RAID", exclude = cantCleanseAll } }
            if engineGap then variants[2] = { tok = "!" .. (AuraFilters.Raid or "RAID"), include = engineGap } end
        end
    end
    if not any then return nil end
    if not possible then return {} end

    local maxDur = DebuffMaxDuration(db)
    local important = db.debuffFilterBoss or db.debuffFilterRole or db.debuffFilterPriority
    if maxDur and not (important and db.debuffMaxDurationKeepImportant) then cf.maxDuration = maxDur end
    if db.debuffHidePermanent and not maxDur then cf.maxDuration = PERMANENT_DEBUFF_CAP end

    local base = table.concat(tokens, "|")
    local list = {}
    for i, v in ipairs(variants) do
        local f = base
        local ok = true
        if v.tok then
            local neg = v.tok:sub(1, 1) == "!"
            if neg and filterHasToken(base, v.tok:sub(2)) then ok = false
            elseif not filterHasToken(base, v.tok) then f = f .. "|" .. v.tok end
        end
        local rcf = {}
        for k, val in pairs(cf) do rcf[k] = val end
        if ok and v.include then
            local inc = {}
            for t in pairs(v.include) do
                if not rcf.includeDispelTypes or rcf.includeDispelTypes[t] then inc[t] = true end
            end
            rcf.includeDispelTypes = inc
        end
        if ok and v.exclude then
            if rcf.includeDispelTypes then
                local inc = {}
                for t in pairs(rcf.includeDispelTypes) do
                    if not v.exclude[t] then inc[t] = true end
                end
                rcf.includeDispelTypes = inc
            else
                rcf.excludeDispelTypes = v.exclude
            end
        end
        if rcf.includeDispelTypes and next(rcf.includeDispelTypes) == nil then ok = false end
        if ok then
            list[#list + 1] = { filter = f, key = "matchall" .. i, candidateFilters = next(rcf) and rcf or nil }
        end
    end

    if claimed then
        local claimHide = DebuffHideSpec({
            debuffHideBoss = claimed.boss, debuffHideRole = claimed.role, debuffHidePriority = claimed.priority,
            debuffHideCrowdControl = claimed.crowdControl,
            debuffHideDispellable = claimed.dispellable,
            directDebuffDispellableMode = claimed.dispellableAll and "ALL" or "PLAYER",
            debuffHideImportant = claimed.important, debuffHideRaidInCombat = claimed.raidInCombat,
            debuffHideMagic = claimed.magic, debuffHideCurse = claimed.curse, debuffHidePoison = claimed.poison,
            debuffHideDisease = claimed.disease, debuffHideBleed = claimed.bleed,
        }, cantCleanseAll, engineGap)
        list = applyDebuffHides(list, claimHide)
    end
    return addUncleansableTwins(applyDebuffHides(list, hide), uncleansable)
end

-- `selfOnly`: the frame shows the player, so a racial dispel (Dwarf Stoneform: bleeds)
-- counts as By Me here and nowhere else -- the overlay's own-frame rule.
local function BuildDirectDebuffFilters(db, claimed, selfOnly)
    -- One toggle owns EVERY claim path — the record-drop below AND the ALL-mode
    -- subtraction. Pre-5.0 the claim was silent and unconditional, which meant
    -- nobody could see why a category had vanished from their bar, and nobody
    -- could keep the duplicate if they wanted it.
    if db.debuffDeduplicateDesigner == false then claimed = nil end
    -- ★ THE RAID ROW IS DISPELLABLE BY ME. On a debuff, Blizzard's RAID flag is "harmful
    -- auras the player can dispel" (its own token table; its "show dispellable debuffs"
    -- option rides it), so the row is talent-corrected exactly like By Me instead of
    -- showing the dispels the character has not talented (a priest without Improved
    -- Purify saw diseases through it). Folded in here, once, for every path: a shown Raid
    -- row reads as a shown By Me row (below), a claimed Raid category as a By Me claim.
    if claimed and claimed.raid then
        local c = {}
        for k, v in pairs(claimed) do c[k] = v end
        c.raid = nil
        c.dispellable = true
        claimed = c
    end
    local cantCleanseAll = DF.GetDispelTypesToExclude and DF:GetDispelTypesToExclude() or nil
    local engineGap = DF.GetEngineDispelFlagGaps and DF:GetEngineDispelFlagGaps(selfOnly) or nil
    local hide = DebuffHideSpec(db, cantCleanseAll, engineGap)
    -- Inert under a length cap, which already drops permanent debuffs (the box greys);
    -- otherwise a stale tick would undo Keep Important for permanent important debuffs.
    local hidePermanent = (db.debuffHidePermanent and not DebuffMaxDuration(db)) and true or false
    local extraClaims = DebuffExtraClaimSpec(claimed)
    -- The uncleansable band for addUncleansableTwins, or nil when a Hide on every
    -- dispellable removes it anyway.
    local hideAllDispel = db.debuffHideDispellable
        and (db.directDebuffDispellableMode == "ALL" or db.directDebuffDispellableMode == "ANY")
    local uncleansable = not hideAllDispel and cantCleanseAll or nil
    -- A shown Raid row = a shown By Me row (see the claim fold above). Already inside a
    -- shown Dispellable row of either mode (By Me is the same set, All a superset).
    -- After the hide spec, which reads the Raid Hide box itself, so the shared mode
    -- dropdown is only re-read for the Show side.
    if db.debuffFilterRaid and not db.debuffMatchAll then
        db = setmetatable({
            debuffFilterRaid = false,
            debuffFilterDispellable = true,
            directDebuffDispellableMode = db.debuffFilterDispellable and db.directDebuffDispellableMode or "PLAYER",
        }, { __index = db })
    end
    if db.debuffMatchAll and not db.directDebuffShowAll then
        return BuildMatchAllDebuffRecords(db, claimed, hide, uncleansable, cantCleanseAll, engineGap)
    end

    -- IMPORTANT HIGHLIGHT: the per-record button style handed to whichever records
    -- hold boss/role and priority auras. Declared HERE, above the Show All branch,
    -- because both modes need it — the first cut declared it further down and was
    -- therefore out of scope in Show All, which is the DEFAULT, so the feature did
    -- nothing at all on an untouched profile.
    --
    -- ★ Why this is expressible under 12.1: we never ask a button what it holds
    -- (spellId / dispelName / presence are secret). Blizzard filters the group, so
    -- membership IS the predicate and every button in it can be styled blind.
    --
    -- Nil for the Aura Designer facade — that caller builds a synthetic db with no
    -- debuffImportant* keys, so AD groups keep their own styling (row-only).
    local importantStyle
    if db.debuffImportantHighlight then
        local sc = tonumber(db.debuffImportantScale) or 1
        importantStyle = {
            scale = (sc > 0) and sc or 1,
            badge = db.debuffImportantBadge ~= false and {
                size = tonumber(db.debuffImportantBadgeSize) or 12,
                point = db.debuffImportantBadgePoint or "TOPRIGHT",
                offsetX = tonumber(db.debuffImportantBadgeX) or 0,
                offsetY = tonumber(db.debuffImportantBadgeY) or 0,
                color = db.debuffImportantBadgeColor,
                markColor = db.debuffImportantMarkColor,
            } or nil,
        }
    end

    -- Nothing picked in the Show column reads as All Debuffs on the bar, so the claims,
    -- the length cap and the highlight still apply (an Aura Designer group shows nothing).
    local anyShown = db.debuffFilterBoss or db.debuffFilterRole or db.debuffFilterPriority
        or db.debuffFilterCrowdControl or db.debuffFilterRaid or db.debuffFilterDispellable
        or db.debuffFilterNonPlayer or db.debuffFilterPlayer
    for _, c in ipairs(EXTRA_TOKEN_CATEGORIES) do anyShown = anyShown or db["debuffFilter" .. c.flag] end
    for _, c in ipairs(DISPEL_TYPE_CATEGORIES) do anyShown = anyShown or db["debuffFilter" .. c.flag] end
    -- ★ NON-PLAYER + FROM ANY PLAYER IS EVERY DEBUFF. The two are exact complements, so
    -- with both shown every other Show tick only splits the same debuffs into more
    -- records -- and the engine caps each record separately, so Max Debuffs 6 meant 6 PER
    -- CATEGORY (17 of them, up to 102 on an arena frame). Built as All Debuffs instead:
    -- the same debuffs, hides, claims and highlight, under one cap.
    -- ⚠ Not while Keep Important exempts shown important debuffs from the length cap:
    -- All Debuffs cannot express that exemption (see the note in the branch below).
    local coversAll = db.debuffFilterNonPlayer and db.debuffFilterPlayer
        and not (DebuffMaxDuration(db) and db.debuffMaxDurationKeepImportant
            and (db.debuffFilterBoss or db.debuffFilterRole or db.debuffFilterPriority))
    if db.directDebuffShowAll or coversAll or (not anyShown and not db.debuffEmptyShowsNothing) then
        -- ALL mode: no category filtering, but Hide Long Debuffs still applies as
        -- one native maxDuration record. Keep Important CANNOT be honoured here:
        -- exempting boss/role/priority needs a second un-capped record, and the
        -- ALL record can't negate those boolean flags — importants would render
        -- twice. The GUI hides the toggle in ALL mode.
        local allMaxDur = DebuffMaxDuration(db) or (hidePermanent and PERMANENT_DEBUFF_CAP) or nil

        -- Claims SUBTRACT here rather than dropping a record: ALL mode is one
        -- blanket HARMFUL group, so there is no per-category record to remove.
        -- Boolean-backed categories invert through candidateFilters (false =
        -- "not this"; the group ANDs them, so several falses read as "none of
        -- these"). Token-backed ones negate in the filter string, exactly as the
        -- category-mode records already do.
        -- ⚠ This is what the old "Show All short-circuits BEFORE claims" note
        -- described: an AD group showing boss/role/priority rendered those
        -- debuffs a second time on the bar. Show All is the DEFAULT, so that hit
        -- most setups, not just category-mode ones.
        local cf, filterStr = nil, "HARMFUL"
        if claimed then
            local function need() cf = cf or {}; return cf end
            if claimed.boss and claimed.role then need().isBossOrRoleAura = false
            elseif claimed.boss then need().isBossAura = false
            elseif claimed.role then need().isRoleAura = false end
            if claimed.priority then need().isPriorityAura = false end
            if claimed.crowdControl and AuraFilters.CrowdControl then
                filterStr = filterStr .. "|!" .. AuraFilters.CrowdControl
            end
            if claimed.dispellable then
                -- Mirrors the category-mode split: the token when the build has
                -- it, else the dispel-type map (same semantics, no token).
                --
                -- ☠ MODE-MATCHED TOKEN. Negating DISPELLABLE is only correct when the claiming group
                -- shows the whole superset. A PLAYER-mode group ("only dispellable by you") shows a
                -- strict SUBSET of it, so negating the superset would delete every
                -- dispellable-by-SOMEONE-ELSE debuff from the row while no group displays it.
                -- claimed.dispellableAll is set only when a claiming group runs ALL/ANY; otherwise
                -- subtract the by-me token, which is exactly the set the group renders.
                local claimTok = claimed.dispellableAll and AuraFilters.Dispellable
                    or (AuraFilters.Raid or "RAID")
                if claimTok then
                    filterStr = filterStr .. "|!" .. claimTok
                else
                    need().excludeDispelTypes = DISPEL_TYPES
                end
                -- A By Me group also shows the types the engine flag misses (Shaman
                -- poison via totem) through its gap record.
                local gap = not claimed.dispellableAll and engineGap
                if gap then
                    local ex = {}
                    for t in pairs(need().excludeDispelTypes or {}) do ex[t] = true end
                    for t in pairs(gap) do ex[t] = true end
                    need().excludeDispelTypes = ex
                end
            end
        end
        if allMaxDur then cf = cf or {}; cf.maxDuration = allMaxDur end

        -- IMPORTANT HIGHLIGHT in ALL mode. Show All is normally ONE blanket HARMFUL
        -- record, which is why the highlight did nothing here: there is no boss/role
        -- or priority record to style. Split into three MUTUALLY EXCLUSIVE records so
        -- the important ones can be styled and still lead the row (groups render in
        -- declaration order). Exclusive by construction, because groups do NOT dedupe
        -- against each other — overlapping filters would show an aura twice:
        --   1 boss-or-role                                  -> styled
        --   2 priority, NOT boss-or-role                    -> styled
        --   3 neither                                       -> normal
        -- Each inherits the claim/maxDuration cf built above, so Hide Long Debuffs and
        -- Aura Designer claims keep working. A claimed category drops its record
        -- entirely rather than being filtered out of it.
        --
        -- ⚠ ONLY when the highlight is on. With it off this stays exactly one record —
        -- Show All is the default for everyone, and splitting it unconditionally would
        -- change every existing user's row for a feature they never enabled.
        if importantStyle then
            local function withCf(extra)
                local t = {}
                if cf then for k, v in pairs(cf) do t[k] = v end end
                for k, v in pairs(extra) do t[k] = v end
                return t
            end
            local out = {}
            -- claimed.boss AND claimed.role = the whole boss-or-role pool is the AD's;
            -- a partial claim leaves the rest, and the claim cf above already excludes
            -- the claimed half (isBossAura/isRoleAura = false ANDs with the flag here).
            if not (claimed and claimed.boss and claimed.role) then
                out[#out + 1] = { filter = filterStr, key = "allboss", style = importantStyle,
                                  candidateFilters = withCf({ isBossOrRoleAura = true }) }
            end
            if not (claimed and claimed.priority) then
                out[#out + 1] = { filter = filterStr, key = "allprio", style = importantStyle,
                                  candidateFilters = withCf({ isBossOrRoleAura = false, isPriorityAura = true }) }
            end
            out[#out + 1] = { filter = filterStr, key = "all",
                              candidateFilters = withCf({ isBossOrRoleAura = false, isPriorityAura = false }) }
            return addUncleansableTwins(applyDebuffHides(applyDebuffHides(out, extraClaims), hide), uncleansable)
        end

        -- nil is show-all on the row only: an Aura Designer group reads nil as nothing,
        -- so one that covers everything gets the record spelled out.
        if cf or filterStr ~= "HARMFUL" or hide or extraClaims or db.debuffEmptyShowsNothing then
            return addUncleansableTwins(applyDebuffHides(applyDebuffHides(
                { { filter = filterStr, key = "all", candidateFilters = cf } }, extraClaims), hide), uncleansable)
        end
        return nil
    end
    local dispelOn = db.debuffFilterDispellable
    local dispelMode = db.directDebuffDispellableMode
    -- ★ BOTH non-player modes ride the DISPELLABLE token. The token says the same thing as
    -- the Lua map (includeDispelTypes = DISPEL_TYPES) in Blizzard's own words -- "Include only
    -- auras that are dispellable, regardless of whether the player's raid can dispel them"
    -- (Blizzard_FrameXMLUtil/AuraUtil.lua) -- in one filter component, with no five-entry
    -- table to keep in step with Blizzard's own list. Simpler and canonical.
    --
    -- ☠☠ IT IS **NOT** A SECRECY FIX. The map is not secrecy-blind: the matcher lives in
    -- Blizzard_AuraContainer, which is `## UseSecureEnvironment: 1`, so it reads real values
    -- -- and maxDuration, compared in the same function, demonstrably works in combat (Hide
    -- Long Debuffs). ⚠ A report of dispellable debuffs missing from the row while the
    -- overlay showed them is STILL UNDIAGNOSED. Do not treat it as closed, and do not
    -- re-derive the secrecy theory -- see DF:GetEngineDispelFlagGaps for the evidence chain.
    --
    -- Defensive read like CrowdControl: on a client without the token this stays
    -- nil and both modes fall back to the map form below, which is equivalent.
    -- ⚠ "ANY" is a RETIRED stored value, not a live mode: it means the same query as ALL.
    -- It stays accepted here because an imported profile or shared template can carry it
    -- forever; Core.lua rewrites it in profiles and the editors self-heal group copies, but
    -- the engine must never depend on that.
    local dispelTypeToken = dispelOn and (dispelMode == "ALL" or dispelMode == "ANY") and AuraFilters.Dispellable or nil
    local playerMode = dispelOn and dispelMode ~= "ALL" and dispelMode ~= "ANY"
    -- Engine-flag gap (Shaman poison via totem): resolved once per build, consumed
    -- by the by-me repair record below AND the non-player record's dedup exclude.
    -- Deliberately NOT gated on the claim: a claimed dispellable category renders
    -- in its AD group (whose facade builds its own repair record), and the row's
    -- other records must keep excluding what the group displays -- same rule as
    -- every other claim-kept negation in this function.
    local dispelGap = dispelOn and playerMode and engineGap or nil
    -- CC needs its Blizzard token; skip the group entirely if unavailable
    local ccToken = db.debuffFilterCrowdControl and AuraFilters.CrowdControl or nil
    -- ☠ By-me rides "RAID" — "harmful auras the player can dispel" per Blizzard's own
    -- token table, and what Blizzard's own "show dispellable debuffs" option uses.
    -- RAID_PLAYER_DISPELLABLE is NOT a group set despite its comment: in game it matched
    -- only the player's own dispels, in a party and in a raid (its real job is purgeable
    -- buffs on enemies, which RAID cannot express on HELPFUL).
    -- ⚠ So the Raid row was the same set; it is folded into By Me at the top of this
    -- function and its tick migrated (DF:MigrateRaidDebuffRow).
    local dispelToken = AuraFilters.Raid or "RAID"
    local maxDur = DebuffMaxDuration(db)
    local keepImportant = db.debuffMaxDurationKeepImportant

    -- Negation suffix for a group, given which higher-priority token filters
    -- apply to it. ALL-mode dispel dedups via excludeDispelTypes (see cfFor).
    -- Token precedence among the NON-important records is dispel > CC > non-player >
    -- the later categories, so each record excludes the ones above it. Every exclusion
    -- is keyed on the CONFIG flag, not on the record existing: a category claimed by an
    -- Aura Designer group is shown there instead, so subtracting it here is the dedup
    -- working, not a leak.
    local function neg(excludeDispel, excludeCC)
        local s = ""
        if excludeDispel then
            if playerMode then
                s = s .. "|!" .. dispelToken
            elseif dispelTypeToken then s = s .. "|!" .. dispelTypeToken end
        end
        if excludeCC and ccToken then s = s .. "|!" .. ccToken end
        return s
    end
    -- candidateFilters for one record. Hands each record its OWN table (extra
    -- is per-record); important groups (bossrole/priority) are exempt from
    -- maxDuration when Keep Important is on.
    local function cfFor(important, extra)
        local cf = extra or {}
        -- Map-form dedup, paired with the map-form include record: both are used
        -- only on a token-less client, and they are exact complements there.
        if dispelOn and not playerMode and not dispelTypeToken then cf.excludeDispelTypes = DISPEL_TYPES end
        if maxDur and not (important and keepImportant) then cf.maxDuration = maxDur end
        -- Keep Important exempts from the length cap only, not from Hide Permanent.
        if hidePermanent and not cf.maxDuration then cf.maxDuration = PERMANENT_DEBUFF_CAP end
        if next(cf) == nil then return nil end
        return cf
    end

    -- ★★ CLAIM SUBTRACTION — the OTHER half of the row/Aura-Designer dedup, and the
    -- half that was missing.
    --
    -- Dropping a claimed category's RECORD is only half the job. The row's SURVIVING
    -- records still match auras the AD group displays whenever the ROW does not
    -- itself enable that category, because every exclusion neg() emits is keyed on
    -- the row's OWN flag (dispelOn / ccToken) — a category the row never
    -- ticked contributes no negation at all, so there is nothing to "keep".
    -- ☠ Field shape: row = boss + role + raid, group = dispels + CC + priority, with
    -- Hide Duplicate Debuffs ON. A boss debuff that is also dispellable rendered in
    -- the row's bossrole record AND in the group's dispel record; a raid-flagged CC
    -- rendered in the row's raid record AND the group's cc record (Jânine, live
    -- 5.3.1). Nothing about the toggle was broken — it only ever covered the case
    -- where BOTH sides ticked the same category.
    -- ⚠ ALL mode has always done this (its claim block builds these very
    -- subtractions into the blanket cf); category mode is being brought into line,
    -- so the two modes finally dedup the same way.
    -- ⚠ ACCEPTED, unchanged from the record-drop that shipped before it: a claiming
    -- group with Hide Long Debuffs on displays only the SHORT half of its category,
    -- but claims all of it — so a long one is now subtracted from the row too. The
    -- record-drop already had this hole; widening the subtraction widens the hole
    -- rather than opening a new one. Fix it at the CLAIM if it bites.
    local claimNegStr, claimNegCF
    if claimed then
        local s = ""
        local function needCF() claimNegCF = claimNegCF or {}; return claimNegCF end
        if claimed.dispellable then
            -- Mode-matched, exactly as the ALL-mode block above: negate the by-me
            -- token unless a claiming group runs ALL/ANY and therefore renders the
            -- whole DISPELLABLE superset.
            local t = claimed.dispellableAll and AuraFilters.Dispellable or dispelToken
            if t then s = s .. "|!" .. t end
        end
        if claimed.crowdControl and AuraFilters.CrowdControl then
            s = s .. "|!" .. AuraFilters.CrowdControl
        end
        -- Boolean categories invert through candidateFilters (the group ANDs them).
        -- Boss/role narrowing on the row's OWN important record is already handled by
        -- effBoss/effRole below; these cover every OTHER record, where a claimed
        -- boss/role/priority aura would otherwise ride in on a token record.
        if claimed.boss and claimed.role then needCF().isBossOrRoleAura = false
        elseif claimed.boss then needCF().isBossAura = false
        elseif claimed.role then needCF().isRoleAura = false end
        if claimed.priority then needCF().isPriorityAura = false end
        if s ~= "" then claimNegStr = s end
    end

    local function filterHasComponent(filter, component)
        for own in filter:gmatch("[^|]+") do
            if own == component then return true end
        end
        return false
    end

    -- Apply the claim subtraction to ONE record, skipping any token the record
    -- already asserts POSITIVELY.
    -- ☠☠ THE SKIP IS NOT AN OPTIMISATION — it is the whole safety of this pass.
    -- By-me dispel rides the "RAID" token (see the dispelToken note above), so the
    -- dispel record's own string is "HARMFUL|RAID". Appending a By Me claim's "|!RAID"
    -- to it would make it match NOTHING — the row would lose every dispellable debuff
    -- rather than one duplicate.
    -- A By Me claim also covers the types the engine flag misses (Shaman poison via
    -- totem): the group's own gap record shows them, so the row drops them too.
    local claimGap = claimed and claimed.dispellable and not claimed.dispellableAll
        and engineGap or nil
    local function applyClaimSubtraction(rec)
        if claimGap then
            local cf = rec.candidateFilters or {}
            rec.candidateFilters = cf
            if cf.includeDispelTypes then
                local inc = {}
                for t in pairs(cf.includeDispelTypes) do
                    if not claimGap[t] then inc[t] = true end
                end
                if next(inc) == nil then rec.dead = true end
                cf.includeDispelTypes = inc
            else
                local ex = {}
                for t in pairs(cf.excludeDispelTypes or {}) do ex[t] = true end
                for t in pairs(claimGap) do ex[t] = true end
                cf.excludeDispelTypes = ex
            end
        end
        if claimNegStr then
            local add = ""
            for component in claimNegStr:gmatch("[^|]+") do
                -- Two skips, not one: the positive form (appending "!RAID" to a record
                -- that asserts RAID would empty it — the safety note above), AND the
                -- negated form itself — a record whose own neg() already emitted "!RAID"
                -- must not collect a second copy of the same component.
                if not filterHasComponent(rec.filter, component:sub(2))
                    and not filterHasComponent(rec.filter, component) then
                    add = add .. "|" .. component
                end
            end
            if add ~= "" then rec.filter = rec.filter .. add end
        end
        if claimNegCF then
            local cf = rec.candidateFilters
            if not cf then cf = {}; rec.candidateFilters = cf end
            -- Never overwrite a positive assertion the record made about itself.
            for k, v in pairs(claimNegCF) do
                if cf[k] == nil then cf[k] = v end
            end
        end
    end

    -- CATEGORY mode: the boss/role and priority records below already exist and are
    -- already declared FIRST, so "important debuffs lead the row" needs no sort work —
    -- importantStyle (declared at the top of this function) only styles them.
    local filters = {}
    local boss, role = db.debuffFilterBoss, db.debuffFilterRole
    -- Claim-effective category flags (claimed nil = all pass; the negation/exclude
    -- machinery above deliberately keeps reading the RAW enabled flags).
    local effBoss = boss and not (claimed and claimed.boss)
    local effRole = role and not (claimed and claimed.role)
    -- IMPORTANT-FIRST PRECEDENCE. These records must NOT carry neg(true, true):
    -- excluding dispellable/CC/raid here makes the important categories the LOWEST
    -- precedence, and most boss/priority debuffs in group content DO carry RAID, so a
    -- priority debuff would be pushed out of this styled record into the unstyled
    -- "raid" one below and the Important Debuffs highlight would silently do nothing
    -- for it.
    --
    -- Exclusivity runs the same direction Show All mode has always used (see the
    -- ALL-mode block near the top of this file): the important records claim their auras
    -- FIRST with no negation, and the token records below subtract them via
    -- candidateFilter flags. Same no-double-render guarantee, correct precedence, and
    -- important debuffs genuinely lead the row.
    local importantFlag   -- boss/role flag actually declared; nil if there is no such record
    local priorityDeclared = false
    if effBoss or effRole then
        importantFlag = (effBoss and effRole) and "isBossOrRoleAura" or (effBoss and "isBossAura" or "isRoleAura")
        filters[#filters + 1] = { filter = "HARMFUL", key = "bossrole",
                                  candidateFilters = cfFor(true, { [importantFlag] = true }),
                                  style = importantStyle }
    end
    if db.debuffFilterPriority and not (claimed and claimed.priority) then
        priorityDeclared = true
        local extra = { isPriorityAura = true }
        -- Only subtract boss/role when that record actually exists, and subtract the
        -- SAME flag it was declared with (isBossOrRoleAura / isBossAura / isRoleAura).
        if importantFlag then extra[importantFlag] = false end
        filters[#filters + 1] = { filter = "HARMFUL", key = "priority",
                                  candidateFilters = cfFor(true, extra),
                                  style = importantStyle }
    end
    -- Subtract whichever important records were declared. Returns a FRESH table each
    -- call because cfFor mutates and returns the table it is handed.
    local function notImportant(extra)
        extra = extra or {}
        if importantFlag then extra[importantFlag] = false end
        if priorityDeclared then extra.isPriorityAura = false end
        return extra
    end
    if ccToken and not (claimed and claimed.crowdControl) then
        filters[#filters + 1] = { filter = "HARMFUL|" .. ccToken .. neg(true, false),
                                  key = "cc", candidateFilters = cfFor(false, notImportant()) }
    end
    -- ★★ DROP ONLY WHEN THE CLAIM COVERS THE ROW. Dropping this record whatever mode either
    -- side runs is wrong in exactly one direction:
    --   row ALL + group PLAYER -> the group renders only what YOU can dispel, so
    --   dropping the row's record would delete every dispellable-by-someone-ELSE debuff
    --   from the display entirely. Not a duplicate — a disappearance.
    -- Blizzard's own token table is the authority here (Blizzard_FrameXMLUtil/
    -- AuraUtil.lua, AuraUtil.AuraFilters):
    --   RAID        = "harmful auras the player can dispel"          <- by-me, a SUBSET
    --   DISPELLABLE = "dispellable, REGARDLESS of whether the        <- the superset
    --                  player's raid can dispel them"
    -- so RAID ⊂ DISPELLABLE and the two are not interchangeable.
    -- ⚠ NARROWING IS NOT DONE HERE. Keeping the record is the whole edit: the claim
    -- subtraction pass at the end of this function appends the by-me negation to it
    -- (claimNegStr is "|!RAID" for a PLAYER-mode claim, and this record's own string
    -- is "HARMFUL|DISPELLABLE", so the self-collision skip lets it through). The
    -- result is "dispellable, but not by me" — the exact complement of the group.
    -- Every other pairing still drops, because the group's set then covers the row's:
    --   row ALL + group ALL -> same set; row PLAYER + group either -> group ⊇ row.
    local dispelClaimed = claimed and claimed.dispellable
    local dispelCovered = dispelClaimed and (playerMode or claimed.dispellableAll)
    if dispelOn and not dispelCovered then
        if playerMode then
            -- ☠ SAME TALENT OVER-REPORT AS THE OVERLAY, SAME SUBTRACTION. This record and
            -- the overlay's main slot ride the identical engine flag, so a priest without
            -- Improved Purify saw disease here too. Fixing only the overlay would have been
            -- worse than fixing neither: the two displays would disagree about the same
            -- debuff on the same frame, which reads as a rendering fault rather than a
            -- capability one.
            -- ⚠ ALL mode is deliberately untouched — it rides DISPELLABLE, which is
            -- capability-independent by Blizzard's own definition and correctly shows
            -- everything dispellable by anyone.
            -- ✅ The row's tuning signature already serialises excludeDispelTypes (cfSig,
            -- per record via filterTuningSig), so this moves the sig and re-tunes in place.
            local dispelCF = notImportant()
            local cantCleanse = DF.GetDispelTypesToExclude and DF:GetDispelTypesToExclude()
            if cantCleanse then dispelCF.excludeDispelTypes = cantCleanse end
            filters[#filters + 1] = { filter = "HARMFUL|" .. dispelToken,
                                      key = "dispel", candidateFilters = cfFor(false, dispelCF) }
            -- ★ ENGINE-FLAG GAP REPAIR (Shaman poison via totem -- see
            -- DF:GetEngineDispelFlagGaps above for the whole story). A sibling
            -- record for the types the flag misses: negates the flag token so it
            -- never doubles what the flag already catches, and negates the CC and
            -- RAID tokens per the standard precedence (dispel owns its overlap).
            -- The NON-PLAYER overlap is handled on that record instead (it
            -- excludes these types while a gap is active), so the include here
            -- and the exclude there are exact complements.
            if dispelGap then
                filters[#filters + 1] = { filter = "HARMFUL|!" .. dispelToken .. neg(false, true),
                                          key = "dispelgap",
                                          candidateFilters = cfFor(false, notImportant({ includeDispelTypes = dispelGap })) }
            end
        elseif dispelTypeToken then
            filters[#filters + 1] = { filter = "HARMFUL|" .. dispelTypeToken,
                                      key = "dispel", candidateFilters = cfFor(false, notImportant()) }
        else
            -- ⚠ TOKEN-LESS FALLBACK ONLY -- never the primary path on a live client.
            -- The map form works: the matcher (DoesAuraPassCandidateFilters, in
            -- Blizzard_AuraContainerUtil.lua INSIDE the Blizzard_AuraContainer addon,
            -- whose TOC declares UseSecureEnvironment) reads real values, not secrets
            -- -- see the evidence chain on DF:GetEngineDispelFlagGaps. The token is preferred
            -- only because it is Blizzard's own canonical filter component, with no local copy
            -- of the type list to keep in step.
            local cf = notImportant({ includeDispelTypes = DISPEL_TYPES })
            cf.maxDuration = maxDur or (hidePermanent and PERMANENT_DEBUFF_CAP) or nil
            filters[#filters + 1] = { filter = "HARMFUL", key = "dispel", candidateFilters = cf }
        end
    end
    -- ★ NON-PLAYER: everything the engine says no player or player pet applied.
    -- ☠ THIS CANNOT BE A TOKEN. `!PLAYER` negates only YOUR OWN casts, so every other
    -- player's Sated / Exhaustion / Forbearance still comes through — which is precisely
    -- the noise this category exists to remove. The candidate boolean is engine-evaluated
    -- against the real caster, so isFromPlayerOrPlayerPet = false is the only way to say
    -- "applied by nobody in the group".
    -- ⚠ The field name reads like "the player" and means "A player" — it matches ANY
    -- player's casts, not just yours. Hence false = "no player at all" rather than "not
    -- me", and hence it is not interchangeable with the PLAYER token.
    -- ⚠ No claim key yet: an Aura Designer group cannot claim this category, so the
    -- record always builds when the option is on. Add one beside the others if a group
    -- ever needs to take it over.
    -- ☠☠ IT MUST NEGATE THE TOKEN RECORDS ABOVE IT, and for its first months it did not.
    -- Every other record in this function subtracts its higher-precedence siblings;
    -- this one shipped as a bare "HARMFUL" plus one candidate boolean, so ANY mob-cast
    -- debuff that was also dispellable / crowd-control / raid-flagged rendered TWICE —
    -- once here and once in that record. There is NO cross-group dedup in the engine
    -- (each AddAuraGroup parses the whole pool independently), so overlapping filters
    -- are the only thing standing between a config and double-rendered icons.
    -- Field shape: trash packs applying poison and disease (both dispellable, both
    -- mob-cast) filled the row with pairs of identical icons and blew past the row's
    -- Max Debuffs, because that cap is PER GROUP — 4 categories x 3 = up to 12
    -- (Beans, 5.2.0-alpha.1, Vaults of Atal'Ulek and delves).
    -- ⚠ In ALL-mode dispel the exclusion rides cfFor's excludeDispelTypes instead, so
    -- neg's dispel half is correctly inert there — the two paths must not double up.
    if db.debuffFilterNonPlayer then
        local npCf = notImportant({ isFromPlayerOrPlayerPet = false })
        -- Gap-repair dedup, the other half (see the dispelgap record above): while
        -- the by-me repair is active, the types it covers are ITS overlap to own,
        -- so this record excludes them -- the exact complement of that include.
        if dispelGap then npCf.excludeDispelTypes = dispelGap end
        filters[#filters + 1] = { filter = "HARMFUL" .. neg(true, true), key = "nonplayer",
                                  candidateFilters = cfFor(false, npCf) }
    end
    -- ★ THE LATER CATEGORIES: Important, Relevant for your class, Dispellable by the
    -- group, then the per-type picks. Lowest precedence, so each negates everything
    -- enabled above it -- the five original token records, the important flags, each
    -- other -- and leaves non-player and gap-repair overlap to those records. Keyed on
    -- the CONFIG flag, like neg(): a claimed category is shown by its Aura Designer
    -- group, so subtracting it here is the dedup working.
    local laterNeg = ""
    local function laterCF(extra)
        extra = notImportant(extra)
        if db.debuffFilterNonPlayer then extra.isFromPlayerOrPlayerPet = true end
        if dispelGap then extra.excludeDispelTypes = dispelGap end
        return extra
    end
    for _, c in ipairs(EXTRA_TOKEN_CATEGORIES) do
        local tok = db["debuffFilter" .. c.flag] and AuraFilters[c.token]
        if tok then
            if not (claimed and claimed[c.claim]) then
                filters[#filters + 1] = { filter = "HARMFUL|" .. tok .. neg(true, true) .. laterNeg,
                                          key = c.key, candidateFilters = cfFor(false, laterCF()) }
            end
            laterNeg = laterNeg .. "|!" .. tok
        end
    end
    local showTypes
    for _, c in ipairs(DISPEL_TYPE_CATEGORIES) do
        if db["debuffFilter" .. c.flag] and not (claimed and claimed[c.claim]) then
            showTypes = showTypes or {}
            showTypes[c.type] = true
        end
    end
    if showTypes then
        filters[#filters + 1] = { filter = "HARMFUL" .. neg(true, true) .. laterNeg, key = "types",
                                  candidateFilters = cfFor(false, laterCF({ includeDispelTypes = showTypes })) }
    end
    -- From Any Player: the complement of Non-Player, last of all. It also leaves the
    -- picked dispel types to their own record, so a player-cast Magic debuff is not
    -- in both.
    if db.debuffFilterPlayer then
        local cf = laterCF({ isFromPlayerOrPlayerPet = true })
        if showTypes then
            local ex = {}
            for t in pairs(cf.excludeDispelTypes or {}) do ex[t] = true end
            for t in pairs(showTypes) do ex[t] = true end
            cf.excludeDispelTypes = ex
        end
        filters[#filters + 1] = { filter = "HARMFUL" .. neg(true, true) .. laterNeg, key = "anyplayer",
                                  candidateFilters = cfFor(false, cf) }
    end
    -- ★ HIGHLIGHT FOR IMPORTANT DEBUFFS THE IMPORTANT ROWS DO NOT SHOW. The highlight
    -- styles the boss/role and priority records, but a boss debuff that arrives through
    -- another row (Non-Player, Crowd Control...) because the Boss row is off went
    -- unmarked. Each other record splits like Show All's three: the not-yet-covered
    -- important flags first (styled, leading the row), then the rest. Same set of
    -- debuffs, disjoint by construction.
    if importantStyle then
        local unshownBR = (importantFlag == nil and "isBossOrRoleAura")
            or (importantFlag == "isBossAura" and "isRoleAura")
            or (importantFlag == "isRoleAura" and "isBossAura") or nil
        local unshownPrio = not priorityDeclared
        if unshownBR or unshownPrio then
            local lead, rest = {}, {}
            for _, rec in ipairs(filters) do
                if rec.key == "bossrole" or rec.key == "priority" then
                    lead[#lead + 1] = rec
                else
                    local function variant(extra, key, style)
                        local vcf = {}
                        for k, v in pairs(rec.candidateFilters or {}) do vcf[k] = v end
                        for k, v in pairs(extra) do
                            if vcf[k] ~= nil and vcf[k] ~= v then return nil end
                            vcf[k] = v
                        end
                        return { filter = rec.filter, key = key, candidateFilters = vcf, style = style }
                    end
                    local brOff = unshownBR and { [unshownBR] = false } or {}
                    local v1 = unshownBR and variant({ [unshownBR] = true }, rec.key .. "+hl", importantStyle)
                    if v1 then lead[#lead + 1] = v1 end
                    if unshownPrio then
                        local p = { isPriorityAura = true }
                        for k, v in pairs(brOff) do p[k] = v end
                        local v2 = variant(p, rec.key .. "+hp", importantStyle)
                        if v2 then lead[#lead + 1] = v2 end
                    end
                    local b = {}
                    for k, v in pairs(brOff) do b[k] = v end
                    if unshownPrio then b.isPriorityAura = false end
                    local v3 = variant(b, rec.key, rec.style)
                    if v3 then rest[#rest + 1] = v3 end
                end
            end
            filters = lead
            for i = 1, #rest do filters[#filters + 1] = rest[i] end
        end
    end

    -- Subtract everything the Aura Designer groups claim from every record that
    -- survived the drop above. Runs LAST so each record's own tokens are already in
    -- place for the self-collision skip, and before the empty-list check so a record
    -- is never both dropped and subtracted.
    if claimNegStr or claimNegCF or claimGap then
        local kept = {}
        for i = 1, #filters do
            applyClaimSubtraction(filters[i])
            if not filters[i].dead then kept[#kept + 1] = filters[i] end
        end
        filters = kept
    end

    local selected = boss or role or db.debuffFilterPriority or ccToken or dispelOn
        or db.debuffFilterNonPlayer
    for _, c in ipairs(EXTRA_TOKEN_CATEGORIES) do
        selected = selected or (db["debuffFilter" .. c.flag] and AuraFilters[c.token])
    end
    for _, c in ipairs(DISPEL_TYPE_CATEGORIES) do
        selected = selected or db["debuffFilter" .. c.flag]
    end
    selected = selected or db.debuffFilterPlayer
    if #filters > 0 then
        filters = applyDebuffHides(applyDebuffHides(filters, extraClaims), hide)
        filters = addUncleansableTwins(filters, uncleansable)
        -- Hide emptied the selection: render nothing, as a full claim does.
        return filters
    end
    -- Claims emptied a NON-empty selection: EMPTY array = render nothing
    -- (DriveDebuffFactory intercepts — see the header comment).
    if claimed and selected then return filters end
    -- An Aura Designer group with nothing picked shows nothing, whatever it hides.
    if db.debuffEmptyShowsNothing then return nil end
    -- Nothing selected: the safe fallback is show all, still minus what is hidden and
    -- still under the length cap.
    if hide or hidePermanent or maxDur then
        local capAll = maxDur or (hidePermanent and PERMANENT_DEBUFF_CAP) or nil
        return addUncleansableTwins(applyDebuffHides({ { filter = "HARMFUL", key = "all",
            candidateFilters = capAll and { maxDuration = capAll } or nil } }, hide), uncleansable)
    end
    return nil
end

-- Public facade over BuildDirectDebuffFilters for the Aura Designer's debuff
-- category groups. The AD factory builds a facade db table from a group's
-- selection (directDebuffShowAll=false + the flat debuffFilter*/debuffMaxDuration*
-- keys) and calls this — the records come out byte-identical to a row configured
-- the same way.
-- `claimed` serves TWO callers: the ROW call sites in DriveDebuffFactory (the full
-- union from GetClaimedDebuffCategories), and the AD dgroup sync's ORDERED fold —
-- each group receives the categories of the enabled groups ABOVE it, so overlapping
-- groups do not repeat a debuff once per group. Feeding the row's own derived set back
-- in would be circular; the ordered fold is not, and reuses these exact
-- drop-record/keep-negation semantics.
-- ⚠ The facade db carries no debuffDeduplicateDesigner key, so the toggle guard
-- at the top of BuildDirectDebuffFilters cannot fire for AD calls — the dgroup
-- sync gates on its OWN preset-level toggle (adDB.debuffGroupDedup) before
-- passing claimed; the two dedup paths are deliberately independent switches.
function DF:BuildDebuffFilterRecords(dbLike, claimed, selfOnly)
    return BuildDirectDebuffFilters(dbLike, claimed, selfOnly)
end

-- ☠ HOW MANY GROUPS THE DEBUFF ROW WILL BUILD — i.e. what "Max Debuffs" actually
-- multiplies by. Blizzard caps at maxFrameCount PER AURA GROUP and the engine has NO
-- container-level cap (checked against Blizzard_AuraContainerGroups: maxFrameCount is
-- group state, nothing sums across groups), so a row built from N records can render up
-- to N x max. The row is split whenever the config needs per-group STYLING or mutually
-- exclusive category records — Show All with the Important Debuffs highlight on is THREE
-- groups, and that highlight is ON BY DEFAULT, so the stock configuration already has a
-- ceiling of 3x. Category mode reaches five or six.
--
-- ⚠ THIS CANNOT BE FIXED BY BUDGETING THE GROUPS. Sharing one budget would need to know
-- how many auras each group will actually match, and the ALL-mode records are separated
-- only by candidate BOOLEANS (isBossOrRoleAura / isPriorityAura) which
-- C_UnitAuras.GetUnitAuraInstanceIDs cannot evaluate — all three carry the same filter
-- string, so a count would be identical for each. Dividing blindly under-shows the
-- common case (a unit with only ordinary debuffs would get max/3), and collapsing the
-- split to honour the cap silently deletes the highlight. The rule: never lose debuffs or
-- functionality — SAY SO INSTEAD.
--
-- A claim can ADD records: a By Me claim puts !RAID on the shown records, and each of
-- those gets an uncleansable twin. So the count uses the claims the Aura Designer REALLY
-- makes, asked of a live frame of the same mode -- claims are per mode and spec, the same
-- on every frame. A standalone frame's own table (DF:InitStandaloneFrame) is asked of that
-- frame, never of a party frame: its claims come from ITS Aura Designer, not the party's
-- (a frame that reads the table but has no unit yet means the ceiling below).
-- With no frame to ask (raid mode while not in a raid) it falls back to the
-- larger of the unclaimed and By Me-claimed builds: a ceiling, never an under-count. Each
-- build is taken with and without the racial self gap (a Dwarf's own frame). Nil records
-- mean the show-all fallback, which is a single group.
local GROUP_COUNT_CLAIMS = { false, { dispellable = true } }
function DF:GetDebuffRowGroupCount(dbLike)
    if not dbLike then return 1 end
    local claimSets = GROUP_COUNT_CLAIMS
    if DF.GetClaimedDebuffCategories then
        local frame
        local function pick(f)
            if f and f.unit then frame = f return true end
        end
        -- A standalone frame reading this very table answers for it.
        local standaloneDB = false
        -- A preview frame (frame.dfPreview) shows test data under a real token, so it
        -- marks the table as standalone but is never the frame asked.
        for f in pairs(DF.StandaloneFrames or {}) do
            if f.dfDB == dbLike then
                standaloneDB = true
                if f.unit and not f.dfPreview then frame = f break end
            end
        end
        if not standaloneDB then
            local isRaid = DF.GetRaidDB and dbLike == DF:GetRaidDB()
            local iterate = isRaid and DF.IterateRaidFrames or DF.IteratePartyFrames
            if iterate then iterate(DF, pick) end
        end
        if frame then
            local okC, claimed = pcall(DF.GetClaimedDebuffCategories, DF, frame, dbLike)
            if okC then claimSets = { claimed or false } end
        end
    end
    local most = 1
    for _, claimed in ipairs(claimSets) do
        for _, selfOnly in ipairs({ false, true }) do
            local ok, recs = pcall(BuildDirectDebuffFilters, dbLike, claimed or nil, selfOnly)
            if ok and type(recs) == "table" and #recs > most then most = #recs end
        end
    end
    return most
end

-- Build defensive filter table (BIG_DEFENSIVE + EXTERNAL_DEFENSIVE, nil if unavailable)
-- Assigned to the forward-declared local at the top of the file so it is
-- visible to code defined above this point.
function BuildDirectDefensiveFilters()
    if cachedDefensiveFilters then return cachedDefensiveFilters end
    local filters = {}
    if AuraFilters.BigDefensive then filters[#filters + 1] = "HELPFUL|" .. AuraFilters.BigDefensive end
    if AuraFilters.ExternalDefensive then filters[#filters + 1] = "HELPFUL|" .. AuraFilters.ExternalDefensive end
    if #filters == 0 then return nil end
    cachedDefensiveFilters = filters
    return cachedDefensiveFilters
end

-- Rebuild cached filter tables from current settings (per mode)
-- (Debuff filters are not cached — the debuff driver builds them fresh.)
function DF:RebuildDirectFilterStrings()
    local partyDb = DF:GetDB("party")
    local raidDb = DF:GetDB("raid")
    if partyDb then
        cachedPartyBuffFilters = BuildDirectBuffFilters(partyDb)
    end
    if raidDb then
        cachedRaidBuffFilters = BuildDirectBuffFilters(raidDb)
    end
    -- Defensive and dispel are mode-independent, clear to rebuild on next use
    cachedDefensiveFilters = nil

end

-- ============================================================
-- HOOK BLIZZARD'S COMPACT RAID FRAMES
-- ============================================================

-- ============================================================
-- EVENT FRAME FOR PROACTIVE UPDATES
-- ============================================================

-- DELIBERATE: this frame does no render work. It exists solely to feed the roster
-- diagnostics counter (/dfroster) — it tallies how many GROUP_ROSTER_UPDATE
-- handlers fire per roster change across the addon.
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")

eventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "GROUP_ROSTER_UPDATE" then
        if DF.RosterDebugEvent then DF:RosterDebugEvent("Auras.lua(blizz):GROUP_ROSTER_UPDATE") end
    end
end)

-- ============================================================
-- BUFF FACTORY BRIDGE
-- Routes the buff ROW through DF.AuraContainer (WoW 12.1 native aura widgets).
-- The container renders and self-updates; the drive below only keeps its
-- config current (build-once, sig-gated).
-- ============================================================

-- Is the factory buff path active for this frame right now? Excludes test mode:
-- the test drives (TestMode.lua) call DriveBuffFactory themselves with the test
-- provider, so the live update path must not double-drive.
function DF:UseFactoryForBuffs(frame, db)
    return DF.AuraContainer and DF.AuraContainer.IsSupported()
        and not DF:FrameInTestScope(frame, "any")
        and not DF:MemTestDisabled("enableAuras")
end

-- GUI-facing predicate: does the factory own the buff row for this mode's db? Unlike
-- UseFactoryForBuffs (the render gate, which also excludes test mode), this must NOT flip in
-- test mode — else "blocked" overlays would wrongly lift while previewing. Used by GUI when().
function DF:FactoryOwnsBuffRow(db)
    return (DF.AuraContainer and DF.AuraContainer.IsSupported()) or false
end

-- Curated atlas glyphs for the Aura Designer Expiry Alert.
-- Dropdowns display L[name] and store the KEY (never the label); the formatter
-- resolves key -> atlas at build time. Order = dropdown order; entry 1 is the
-- default. ⚠ EVERY atlas name here is UNVERIFIED against the live client — vet
-- each one in the atlas browser (Debug/AtlasBrowser.lua) before shipping.
DF.ExpiryAlertGlyphs = {
    { key = "WARNING",      atlas = "services-icon-warning",      name = "Warning Sign" },
    { key = "PING_WARNING", atlas = "Ping_Marker_Icon_Warning",   name = "Warning Ping" },
    { key = "PING_ATTACK",  atlas = "Ping_Marker_Icon_Attack",    name = "Attack Ping" },
    { key = "RED_X",        atlas = "UI-LFG-DeclineMark",         name = "Red X" },
    { key = "EXCLAMATION",  atlas = "QuestNormal",                name = "Exclamation Mark" },
    { key = "CLOCK",        atlas = "auctionhouse-icon-clock",    name = "Clock" },
    { key = "STAR",         atlas = "auctionhouse-icon-favorite", name = "Star" },
}

-- Expiry BORDER mode art: white-mask frame TGAs, revealed below the alert threshold via a |T
-- band and vertex-tinted (0-255) so one asset serves any colour. A scaled bitmap can't vary
-- its line weight, so THICKNESS is three separate arts (same 64px sheet, different band px).
-- NOT a glyph — Border is its own alert mode (own size/inset/colour/thickness controls).
local EXPIRE_BORDER_TEXSIZE = 64
local EXPIRE_BORDER_TEXTURES = {
    THIN   = "Interface\\AddOns\\DandersFrames\\Media\\DF_ExpireBorder_Thin",
    MEDIUM = "Interface\\AddOns\\DandersFrames\\Media\\DF_ExpireBorder",
    THICK  = "Interface\\AddOns\\DandersFrames\\Media\\DF_ExpireBorder_Thick",
    -- FILL = a solid 50%-alpha wash (not a frame) — same |T reveal, so the expiring
    -- overlay becomes a TINT over the icon instead of an outline. The whole pipeline is
    -- texture-agnostic, so this is just another "style" of the border overlay.
    FILL   = "Interface\\AddOns\\DandersFrames\\Media\\DF_ExpireBorder_Fill",
}
local function borderTexture(thickness) return EXPIRE_BORDER_TEXTURES[thickness] or EXPIRE_BORDER_TEXTURES.MEDIUM end

-- Resolve a glyph key -> its entry (atlas OR texture). Unknown/missing keys fall back to
-- entry 1 so a stale profile value still renders SOMETHING rather than a broken escape.
function DF:GetExpiryAlertGlyph(key)
    local list = DF.ExpiryAlertGlyphs
    for i = 1, #list do
        if list[i].key == key then return list[i] end
    end
    return list[1]
end

-- Cache-key token for a glyph: its atlas name (uniquely identifies the art). Used only to
-- key the formatter cache.
function DF:GetExpiryAlertAtlas(key)
    return DF:GetExpiryAlertGlyph(key).atlas
end

-- SINGLE source for the inline glyph escape, shared by the live alert band (element + inline
-- prefix) and the editor dropdown/preview so none can drift. `size` bakes into the escape —
-- the caller treats an alert change as structural.
function DF:GetExpiryAlertGlyphEscape(key, size)
    local gl = DF:GetExpiryAlertGlyph(key)
    local s = math.floor(tonumber(size) or 16)
    if s < 1 then s = 1 end
    return "|A:" .. tostring(gl.atlas) .. ":" .. s .. ":" .. s .. "|a"
end

-- Sanitize user alert text for use as a NumericRuleFormatter band format string.
-- Rule: '%' doubles to '%%' (the band format is printf-style — a bare % corrupts
-- it), control characters strip, '|' passes through UNTOUCHED (colour |c and
-- texture |T / |A escapes are legitimate user input here), no length cap.
local function SanitizeAlertText(text)
    if type(text) ~= "string" then return "" end
    return (text:gsub("%%", "%%%%"):gsub("[%z\1-\31\127]", ""))
end

-- Alert part of a duration formatKey. The native formatter is bind-frozen
-- (SetDurationText binds once per slot), so EVERY alert change is STRUCTURAL and
-- must move the slot signature -> Rebuild. Used by the Aura Designer factory
-- (its expiry-alert struct sigs append this).
function DF:GetExpiryAlertFmtKey(mode, threshold, text, glyphKey)
    if mode ~= "TEXT" and mode ~= "GLYPH" and mode ~= "BORDER" and mode ~= "TINT" then return "" end
    -- BORDER/TINT identity (colour mode / colour / inset / size / thickness) rides the struct
    -- key in DF.Expiration:StructSig, so the base key here is just mode + threshold.
    local tail = (mode == "GLYPH" and tostring(glyphKey or ""))
        or (mode == "TEXT" and tostring(text or "")) or ""
    return ":X" .. mode .. ":" .. tostring(tonumber(threshold) or 5) .. ":" .. tail
end

-- Display payload for one Expiry Alert band/preview: the sized |A atlas escape
-- (GLYPH) or the sanitized custom text, red-wrapped unless the user's own |c
-- escape already colours it (TEXT; empty text = ""). Shared by the alert-element
-- formatter below and the AD editor's canvas preview so the two can never drift.
function DF:GetExpiryAlertPayload(mode, text, glyphKey, size)
    if mode == "GLYPH" then
        return DF:GetExpiryAlertGlyphEscape(glyphKey, tonumber(size) or 14)
    end
    local txt = SanitizeAlertText(text)
    if txt ~= "" and not txt:find("|c", 1, true) then txt = "|cffff0000" .. txt .. "|r" end
    return txt
end

-- Duration-text formatters for the factory row, by format key:
--   NUMBER -> bare seconds (45), then "2m"/"1h"   (NumericRuleFormatter)
--   SHORT  -> "45s" / "2m" / "1h"                 (SecondsFormatter, OneLetter)
--   FULL   -> "45 Seconds" / "2 Minutes"          (SecondsFormatter, None = full word)
-- Blizzard's own default is SHORT-like; DF's legacy rows showed NUMBER. Built once per
-- format and cached (Blizzard securecopies the options table, so one object per format is fine).
-- {r,g,b} (0-1) -> "rrggbb" hex for the |cff escape.
local function colorToHex(c)
    local function b255(x) return math.max(0, math.min(255, math.floor((tonumber(x) or 1) * 255 + 0.5))) end
    return string.format("%02x%02x%02x", b255(c.r or c[1]), b255(c.g or c[2]), b255(c.b or c[3]))
end

-- Expiry BORDER/TINT escape: the full |T inline-texture form tinting the white-mask TGA to
-- (r,g,b from `hex`) at `width` x `height` px. |T wants HEIGHT then WIDTH:
-- path:h:w:offX:offY:texW:texH:l:r:t:b:R:G:B — trailing vertex-colour args (0-255) do the tint,
-- texW/texH + full texel range from the texture size. The art is a 64x64 square: h==w gives an
-- even frame/wash (icons); h~=w stretches it — a solid TINT fills any rectangle cleanly, a
-- frame would distort, so only TINT is ever fed a non-square rect. Defined
-- after colorToHex so the public wrapper below can reach it (a local isn't in scope earlier).
local function borderEscapeHex(width, height, hex, texture)
    local ts = EXPIRE_BORDER_TEXSIZE
    local r = tonumber(hex:sub(1, 2), 16) or 255
    local g = tonumber(hex:sub(3, 4), 16) or 255
    local b = tonumber(hex:sub(5, 6), 16) or 255
    return "|T" .. texture .. ":" .. height .. ":" .. width .. ":0:0:" .. ts .. ":" .. ts
        .. ":0:" .. ts .. ":0:" .. ts .. ":" .. r .. ":" .. g .. ":" .. b .. "|t"
end


-- Account-wide colour-by-time breakpoints (editable on the Colours page). Resolve to a
-- threshold-DESCENDING list of { threshold, hex } so the first match (highest threshold <=
-- remaining) wins. Falls back to the shipped low ladder if unset/malformed, and always ends
-- in a threshold-0 base band.
-- Vivid traffic-light (keep in sync with Config.lua durationColorByTimeBreakpoints).
-- Both defaults draw the SAME bar — even quarters: 9/6/3 on the seconds strip's 12s
-- preview domain == 75/50/25 in percent, so flipping the Colours-page tabs shows one
-- identical default ramp.
local DEFAULT_DURATION_BREAKPOINTS = {
    { threshold = 9, hex = "5fe05f" }, { threshold = 6, hex = "ffd23d" },
    { threshold = 3, hex = "ff9838" }, { threshold = 0, hex = "f75555" },
}
-- PERCENT scale (keep in sync with Config.lua durationColorByPercentBreakpoints).
local DEFAULT_PERCENT_BREAKPOINTS = {
    { threshold = 75, hex = "5fe05f" }, { threshold = 50, hex = "ffd23d" },
    { threshold = 25, hex = "ff9838" }, { threshold = 0,  hex = "f75555" },
}
-- TWO account-wide ramps, ONE PER UNIT — seconds remaining and percent of duration —
-- shared by EVERY colour-by-time consumer: the duration text AND the expiry border/tint
-- reveal. "Time is running out" is one idea, so it gets one set of colours; a consumer
-- keeps only an on/off, and which ramp it reads follows from its unit.
--   * Duration TEXT has no threshold, so its unit is account-wide (durationTextColorScale)
--     and it also carries the blend dial (only text can blend — |T escapes ignore the
--     vertex colour a curve writes).
--   * The expiry reveal's unit is PER INDICATOR (expiryAlertThresholdUnit): its bands and
--     its Alert Below threshold are ONE formatter sampled against ONE property, so they
--     must share a unit — but nothing makes two different indicators share one. Both ramps
--     are therefore live at once: a seconds reveal reads the seconds ramp, a percent
--     reveal the percent one.
local COLOR_SCALES = {
    TEXT_SECONDS   = { key = "durationColorByTimeBreakpoints",            fallback = DEFAULT_DURATION_BREAKPOINTS },
    TEXT_PERCENT   = { key = "durationColorByPercentBreakpoints",         fallback = DEFAULT_PERCENT_BREAKPOINTS  },
}
-- The ramp for a unit ("SECONDS" | "PERCENT"). One resolver so every consumer, cache key
-- and struct sig maps a unit to a ramp the same way.
function DF:GetDurationRampKey(unit)
    return (unit == "PERCENT") and "TEXT_PERCENT" or "TEXT_SECONDS"
end
-- Account-wide reading of each ramp. Text carries both dials; the border/tint is stepped
-- by construction (its |T escapes ignore the vertex colour a curve writes) and so carries
-- only a scale.
function DF:GetDurationTextColorScale()
    local g = DF.GetGlobalDB and DF:GetGlobalDB()
    return (g and g.durationTextColorScale == "SECONDS") and "SECONDS" or "PERCENT"
end
function DF:IsDurationTextColorSmooth()
    local g = DF.GetGlobalDB and DF:GetGlobalDB()
    return not (g and g.durationTextColorSmooth == false)
end
-- The expiry reveal's unit is PER-INDICATOR — DF.Expiration:Unit(cfg) — never an
-- account-wide one: a glyph revealing at 5 seconds and a border revealing at 30%
-- are both legitimate at the same time. Reach its ramp with
-- DF:GetDurationRampKey(DF.Expiration:Unit(cfg)).
-- ☠ MEMOISED PER SCALE, AND THE RETURNED LIST IS SHARED — do not mutate it.
-- Every call rebuilt the whole ladder: one table for the list, one table per
-- breakpoint, and a colorToHex string per breakpoint — from account-wide config
-- that only changes on a Colours-page edit. It runs per aura per tick and was
-- 6.6% of all trash-fight allocation.
--
-- Verified before sharing: all five call sites only READ (ipairs, indexed reads,
-- breakpointsSig) — none writes into the list or into an entry. A future caller
-- that needs to mutate must copy first.
--
-- Keyed on the resolved DEF TABLE rather than the scale string, so an unrecognised
-- scale (which falls back to TEXT_SECONDS) shares that entry instead of growing a
-- duplicate under its own name.
--
-- Invalidation is the one that already exists: DF:InvalidateDurationFormatters
-- wipes this next to the formatter and curve caches, and its own comment already
-- makes it the required call for anything mutating these stops. Nothing new to
-- remember, and the PERCENT scale now gets cached too — GetDurationBreakpointsSig
-- only ever memoised TEXT_SECONDS.
local durationBreakpointsCache = {}
local function GetDurationColorBreakpoints(scale)
    local def = COLOR_SCALES[scale] or COLOR_SCALES.TEXT_SECONDS
    local cached = durationBreakpointsCache[def]
    if cached then return cached end
    local g = DF.GetGlobalDB and DF:GetGlobalDB()
    local raw = g and g[def.key]
    local out = {}
    if type(raw) == "table" then
        for _, bp in ipairs(raw) do
            local t = tonumber(bp and bp.threshold)
            if t and type(bp.color) == "table" then
                out[#out + 1] = { threshold = math.max(0, t), hex = colorToHex(bp.color), color = bp.color }
            end
        end
    end
    if #out == 0 then
        durationBreakpointsCache[def] = def.fallback
        return def.fallback
    end
    table.sort(out, function(a, b) return a.threshold > b.threshold end)  -- descending
    if out[#out].threshold ~= 0 then out[#out + 1] = { threshold = 0, hex = out[#out].hex, color = out[#out].color } end
    durationBreakpointsCache[def] = out
    return out
end

-- Colour hex for an absolute remaining threshold: the highest breakpoint whose threshold <= t.
local function colorHexAt(bps, t)
    for _, bp in ipairs(bps) do if t >= bp.threshold then return bp.hex end end
    return bps[#bps].hex
end

-- Stable cache signature for a breakpoints list (so an edit builds a fresh formatter).
local function breakpointsSig(bps)
    local p = {}
    for _, bp in ipairs(bps) do p[#p + 1] = bp.threshold .. ":" .. bp.hex end
    return table.concat(p, ",")
end

-- Expiry Alert (alertMode "TEXT"/"GLYPH" + alertThreshold seconds + alertText/alertAtlas):
-- extra breakpoint bands below the threshold — evaluated C-side against the SECRET
-- remaining time like everything else here; no Lua time read, works in combat.
-- ALERT-ELEMENT variant (alertElem = true, AD Expiry Alert element): the formatter IS
-- the whole output — payload band below the threshold, EMPTY band above (no countdown,
-- no colour-by-time, no hide-above; the indicator's own duration text is untouched and
-- keeps its own formatter). format/hideAboveT/colorByTime are ignored in this variant.
-- ★ BLIZZARD'S PROMOTE POINTS, and they are not the round numbers you would guess.
-- DefaultAuraDurationFormatter (Blizzard_AuraContainerShared.lua) keeps a duration in
-- each interval for 1.5x its normal range, so 90 seconds still renders as seconds and a
-- 62-minute buff still renders as minutes. Their comment explains the +1: "Curve points
-- promote on exact matches, so each point is offset by one to keep the upper whole-second
-- value in its current band."
--
-- ☠ Promoting at 60 and 3600 instead would put DF's text 31 seconds and 30 minutes out of
-- step with the game's own frames next to it (at 61s the game says "61s"). Both paths
-- below key off these, so the plain and banded builders cannot drift apart either.
local PROMOTE_MIN  = 1 + 1.5 * SECONDS_PER_MIN    -- 91
local PROMOTE_HOUR = 1 + 1.5 * SECONDS_PER_HOUR   -- 5401

local function BuildDurationFormatter(format, hideAboveT, colorByTime, alertMode, alertThreshold, alertText, alertAtlas, alertElem, alertElemSize, alertGlyphKey)
    format = format or "NUMBER"
    local alertT
    if alertMode == "TEXT" or alertMode == "GLYPH" then
        alertT = tonumber(alertThreshold) or 5
        if alertT < 1 then alertT = 1 end
    else
        alertMode = nil
    end
    if alertElem then
        if not alertT then return nil end
        if not (C_StringUtil and C_StringUtil.CreateNumericRuleFormatter and Enum and Enum.NumericRuleFormatRounding) then return nil end
        -- Payload composed by the shared helper for BOTH modes (GLYPH resolves
        -- key->atlas inside it), so the live band string and the editor-canvas
        -- preview (buildAlertPreview) can never drift.
        local payload = DF:GetExpiryAlertPayload(alertMode, alertText, alertGlyphKey, alertElemSize)
        local ok, f = pcall(function()
            local down = Enum.NumericRuleFormatRounding.Down
            local fmt = C_StringUtil.CreateNumericRuleFormatter()
            -- Two bands, emitted ascending: [0, alertT) = the payload (constant string,
            -- no numeric directive), [alertT, inf) = empty. Evaluated C-side against the
            -- SECRET remaining time — zero Lua time reads, works in combat.
            fmt:AddBreakpoint({ threshold = 0, step = 1, rounding = down, min = 1, format = payload })
            fmt:AddBreakpoint({ threshold = alertT, step = 1, rounding = down, format = "" })
            return fmt
        end)
        return ok and f or nil
    end
    -- Hide-above-threshold and/or COLOUR-BY-TIME buckets: both need per-band format
    -- strings, which only the NumericRuleFormatter has (SecondsFormatter carries none) —
    -- so SHORT/FULL are emulated with the matching unit suffix (the pre-existing
    -- hide-above tradeoff: English unit text, not locale-aware).
    --
    -- Colour-by-time: the smooth curve is NOT addon-reachable on 12.1 (see the
    -- GetDurationColorCurve tombstone below). Instead each band's format string EMBEDS a
    -- |cffRRGGBB escape; the C-side DurationTextBinding evaluates the SECRET remaining
    -- time against the breakpoints and renders the pre-coloured string — no aura read,
    -- no addon ticker, secret-safe (the DF_AuraLab-proven formatter trick). Bands come
    -- from the account-wide colour-by-time breakpoints (GetDurationColorBreakpoints),
    -- discretised on ABSOLUTE remaining time.
    -- (The legacy path coloured by PERCENT of total duration; a static formatter can't
    -- know the total, so absolute-seconds bands are the 12.1 equivalent.)
    if hideAboveT or colorByTime or alertT then
        if not (C_StringUtil and C_StringUtil.CreateNumericRuleFormatter and Enum and Enum.NumericRuleFormatRounding) then return nil end
        -- %d throughout, matching the plain path: %.0f rounds to NEAREST, so 152s
        -- rendered "3m" and 3599s rendered "60m" one tick before flipping to "1h".
        -- (Rounding itself rides the breakpoint/component fields, not the directive.)
        local secFmt = (format == "SHORT" and "%ds") or (format == "FULL" and "%d Seconds")
                        or (format == "TIMER" and "%d") or "%d"
        local minFmt = (format == "FULL") and "%d Minutes" or "%dm"
        local hrFmt  = (format == "FULL") and "%d Hours"   or "%dh"
        local bps = colorByTime and GetDurationColorBreakpoints() or nil
        -- Blank-band start: hide-above unchanged, EXCEPT the alert region [0, alertT)
        -- always renders — an explicit alert outranks blanking, so when the user sets
        -- the alert threshold above the hide threshold the blank starts at alertT.
        local blankAt = hideAboveT
        if blankAt and alertT and alertT > blankAt then blankAt = alertT end
        local ok, f = pcall(function()
            local down = Enum.NumericRuleFormatRounding.Down
            -- ⚠ Needed by bandShape below. Without it `up` would resolve to a nil GLOBAL
            -- and the field would silently fall back to the default rounding — legal Lua
            -- that parses clean and quietly renders the wrong number.
            local up   = Enum.NumericRuleFormatRounding.Up
            local fmt = C_StringUtil.CreateNumericRuleFormatter()
            -- GLYPH alert: fixed 16px atlas escape prepended to every band that starts
            -- inside the alert region. Fixed size: the formatter is CACHED + bind-frozen
            -- while font size changes ride the LIGHTWEIGHT text update, so a font-derived
            -- size would go stale on a scale drag.
            local glyphPfx = (alertMode == "GLYPH") and (DF:GetExpiryAlertGlyphEscape(alertGlyphKey, 16) .. " ") or nil
            local cuts = {}    -- thresholds already holding a band
            local bands = {}   -- buffered: emitted ASCENDING below (the resume band
                               -- can be composed out of order; the pre-alert code
                               -- always emitted ascending, so keep that guarantee)
            -- Highest threshold <= remaining seconds wins.
            -- ☠ Seconds-shaped bands (no components) round UP — a countdown's digit
            -- means "at most this many seconds remain", so ceil gives each digit
            -- exactly one second and the text ends "3, 2, 1, gone". The old floor +
            -- min=1 pair clamped the sub-1s floor of 0 back to 1, so "1" rendered
            -- for TWO seconds (field report). Component bands keep floor at the
            -- breakpoint: their quotient rounding lives on the component itself.
            local function add(threshold, fstr, hex, components)
                if colorByTime and hex then fstr = "|cff" .. hex .. fstr .. "|r" end
                if glyphPfx and threshold < alertT then fstr = glyphPfx .. fstr end
                cuts[threshold] = true
                bands[#bands + 1] = { threshold = threshold, step = 1,
                                      rounding = components and down or up,
                                      min = 1, format = fstr, components = components }
            end
            if alertMode == "TEXT" then
                -- The whole sub-threshold region shows the custom text (countdown
                -- replaced). Red unless the user's own |c escape already colours it.
                -- Empty text = literal: a blank sub-threshold band.
                local txt = SanitizeAlertText(alertText)
                if txt ~= "" and not txt:find("|c", 1, true) then txt = "|cffff0000" .. txt .. "|r" end
                cuts[0] = true
                bands[#bands + 1] = { threshold = 0, step = 1, rounding = down, min = 1, format = txt }
            end
            -- Cut points = the configured colour thresholds (when colouring) UNION the format
            -- transitions (60s -> minutes, 3600s -> hours) UNION the base band at 0 UNION the
            -- alert resume threshold. Each band takes the colour of the highest breakpoint <=
            -- it and the number format of its range, so a colour band spanning a format
            -- boundary is split (same colour, m/h format). The blank band (hide-above, pushed
            -- up to alertT by an overlapping alert) drops every cut at/above its start — they
            -- would shadow it. TEXT alert: no cuts inside [0, alertT) — the custom text band
            -- (already buffered above) owns that whole region outright.
            local wanted = { [0] = true }
            if colorByTime then for _, bp in ipairs(bps) do wanted[bp.threshold] = true end end
            if not blankAt then wanted[60] = true; wanted[3600] = true end
            -- Resume band AT the alert threshold: above it the normal (un-alerted) format
            -- takes over. At 60+ the minute band IS the resume band.
            if alertT and alertT < 60 then wanted[alertT] = true end
            local sorted = {}
            for t in pairs(wanted) do
                if not (blankAt and t >= blankAt)
                    and not (alertMode == "TEXT" and t < alertT)
                    and not cuts[t] then
                    sorted[#sorted + 1] = t
                end
            end
            table.sort(sorted)   -- ascending
            -- ☠ EVERY FORMAT NEEDS A SHAPE HERE, not just the ones that had one. This
            -- branch owns hide-above and colour-by-time, so a format missing from it does
            -- not fail loudly — it silently renders as NUMBER the moment either is
            -- switched on, which reads as "the format setting stopped working".
            -- ⚠ The thresholds are PROMOTE_MIN / PROMOTE_HOUR, not 60 / 3600, so a band
            -- straddling 61-90s still prints seconds exactly as the plain path does.
            -- Using the round numbers here was how the two builders disagreed.
            local function bandShape(t)
                if format == "TIMER" then
                    if t >= PROMOTE_HOUR then return "%dh", { { div = 3600 } } end
                    if t >= PROMOTE_MIN  then return "%d:%02d", { { div = 60 }, { mod = 60 } } end
                    return secFmt, nil
                end
                -- Quotient rounds UP here too, matching the plain path and the game (see
                -- the NUMBER branch). TIMER above is deliberately excluded: its minute
                -- component is the left half of "2:32" and must truncate, or 2m32s would
                -- render "3:32".
                if t >= PROMOTE_HOUR then return hrFmt,  { { div = 3600, rounding = up } } end
                if t >= PROMOTE_MIN  then return minFmt, { { div = 60,   rounding = up } } end
                return secFmt, nil
            end
            for _, t in ipairs(sorted) do
                local hex = colorByTime and colorHexAt(bps, t) or nil
                local f, comps = bandShape(t)
                add(t, f, hex, comps)
            end
            if blankAt then
                bands[#bands + 1] = { threshold = blankAt, step = 1, rounding = down, format = "" }
            end
            table.sort(bands, function(a, b) return a.threshold < b.threshold end)
            for i = 1, #bands do fmt:AddBreakpoint(bands[i]) end
            return fmt
        end)
        return ok and f or nil
    end
    -- TIMER — "5:32". The only format needing a SECOND component: `div` yields the
    -- minutes, `mod` the leftover seconds.
    -- ☠ ABOVE AN HOUR IT STOPS BEING A CLOCK. An h:mm reading of "1:02" is
    -- indistinguishable from 1m02s, which is worse than useless on a frame showing both,
    -- so past the hour it hands off to "1h" — the same shape the SecondsFormatter path
    -- uses.
    if format == "TIMER" then
        if not (C_StringUtil and C_StringUtil.CreateNumericRuleFormatter and Enum and Enum.NumericRuleFormatRounding) then return nil end
        local ok, f = pcall(function()
            local down = Enum.NumericRuleFormatRounding.Down
            local up   = Enum.NumericRuleFormatRounding.Up
            local fmt = C_StringUtil.CreateNumericRuleFormatter()
            -- Seconds band CEILS (see the NUMBER branch): the countdown must end
            -- "3, 2, 1, gone", and floor + min=1 held the "1" for two seconds.
            fmt:AddBreakpoint({ threshold = 0,    step = 1, rounding = up, min = 1, format = "%d" })
            fmt:AddBreakpoint({ threshold = PROMOTE_MIN, step = 1, rounding = down, format = "%d:%02d",
                                components = { { div = 60 }, { mod = 60 } } })
            fmt:AddBreakpoint({ threshold = PROMOTE_HOUR, step = 1, rounding = down, format = "%dh",
                                components = { { div = 3600 } } })
            return fmt
        end)
        return ok and f or nil
    end
    -- NUMBER — "45" -> "2m" -> "1h". Blizzard's DefaultAuraDurationFormatter WITHOUT the
    -- unit letter, which is the only reason it cannot simply BE that formatter: the
    -- SecondsFormatterAbbreviation enum has no suffix-less mode (None spells the word
    -- out, OneLetter gives "45s"), so a rule formatter is the only way to get a bare
    -- number. Everything else about it now matches Blizzard — see PROMOTE_MIN.
    if format == "NUMBER" then
        if not (C_StringUtil and C_StringUtil.CreateNumericRuleFormatter and Enum and Enum.NumericRuleFormatRounding) then return nil end
        local ok, f = pcall(function()
            local down = Enum.NumericRuleFormatRounding.Down
            local up   = Enum.NumericRuleFormatRounding.Up
            local fmt = C_StringUtil.CreateNumericRuleFormatter()
            -- ☠ Seconds band CEILS, deliberately (field report: "3, 2, 1, 1, gone").
            -- A countdown digit means "at most this many seconds remain": ceil shows
            -- each digit for exactly one second and the text vanishes AT expiry. The
            -- old floor ("45.6 is 45, like the game") + min=1 clamp made the sub-1s
            -- floor of 0 render as a SECOND "1" — the lingering last second. min=1
            -- stays as a guard against an exact-0.0 sample flashing "0".
            fmt:AddBreakpoint({ threshold = 0, step = 1, rounding = up, min = 1, format = "%d" })
            -- ☠ THE QUOTIENT ROUNDS UP, and that is Blizzard's behaviour, not a preference.
            -- Their formatter sets SetCanRoundUpLastUnit(true), so 2m32s reads "3m" and
            -- 1h03m reads "63m" -- odd-looking, but it is what the game's own frames show,
            -- and Units (a real SecondsFormatter) already did it. Standard truncated, so
            -- the two disagreed at every duration with a fractional minute: "2m" against
            -- "3m" on the same buff, which is the inconsistency this closes.
            -- ⚠ Rounding on the COMPONENT is the only place that can affect the quotient --
            -- breakpoint-level rounding applies to the input SECONDS, before the divide.
            -- Whether the validator honours it is unproven (the one shipping 12.1 addon
            -- using this API puts step/rounding only at breakpoint level), so it has a
            -- visible tell: if the Duration Format example still reads "2m · 62m" against
            -- Units' "3m · 63m", it was ignored and this needs another approach.
            fmt:AddBreakpoint({ threshold = PROMOTE_MIN,  step = 1, rounding = down, min = 1, format = "%dm",
                                components = { { div = 60, rounding = up } } })
            fmt:AddBreakpoint({ threshold = PROMOTE_HOUR, step = 1, rounding = down, min = 1, format = "%dh",
                                components = { { div = 3600, rounding = up } } })
            return fmt
        end)
        return ok and f or nil
    end
    -- SHORT / FULL: Blizzard's SecondsFormatter, differing only in the abbreviation.
    if not (C_StringUtil and C_StringUtil.CreateSecondsFormatter and C_CurveUtil and Enum) then return nil end
    local abbrev = (format == "FULL") and Enum.SecondsFormatterAbbreviation.None
                    or Enum.SecondsFormatterAbbreviation.OneLetter
    local ok, f = pcall(function()
        local fmt = C_StringUtil.CreateSecondsFormatter()
        local mult = 1.5
        local curve = C_CurveUtil.CreateCurve()
        curve:AddPoint(1 + mult * SECONDS_PER_MIN,  Enum.SecondsFormatterInterval.Minutes)
        curve:AddPoint(1 + mult * SECONDS_PER_HOUR, Enum.SecondsFormatterInterval.Hours)
        curve:AddPoint(1 + mult * SECONDS_PER_DAY,  Enum.SecondsFormatterInterval.Days)
        fmt:SetDefaultAbbreviation(abbrev)
        -- ☠ Rounding is RoundUp, a DELIBERATE break from Blizzard's aura formatter
        -- (theirs sets Truncate; an earlier cut copied that for parity, so 44.6s read
        -- "44s" like the game). Reversed with the countdown fix: every DF seconds
        -- display now ceils — a digit means "at most this many seconds remain", each
        -- digit holds exactly one second and the text ends "3s, 2s, 1s, gone" instead
        -- of Truncate's lingering last digit. This also keeps SHORT/FULL agreeing
        -- with NUMBER at every instant (mixed formats on one frame never differ by 1).
        -- Guarded: the setters are newer than the type.
        if fmt.SetRounding and Enum.SecondsFormatterRounding then
            fmt:SetRounding(Enum.SecondsFormatterRounding.RoundUp)
        end
        if fmt.SetCanRoundUpLastUnit then fmt:SetCanRoundUpLastUnit(true) end
        fmt:SetMinInterval(Enum.SecondsFormatterInterval.Seconds)
        fmt:SetMaxIntervalCurve(curve)
        fmt:SetDesiredUnitCount(1)
        -- SHORT: strip the space between number and unit ("45 s" -> "45s"; the default
        -- Preserve mode is why Short looked MORE spaced out than Number). Locale-aware:
        -- deDE/ruRU keep their space by design. FULL keeps the space ("45 Seconds").
        if format == "SHORT" and fmt.SetStripIntervalWhitespace
            and Enum.SecondsFormatterIntervalWhitespace then
            fmt:SetStripIntervalWhitespace(Enum.SecondsFormatterIntervalWhitespace.Strip)
        end
        return fmt
    end)
    return ok and f or nil
end

local durationFormatterCache = {}
local durationBreakpointsSigCache   -- memoized DF:GetDurationBreakpointsSig() string
-- Drop cached coloured formatters after a Colours-page breakpoint edit. The new formatters
-- rebind on the InvalidateAuraLayout re-drive the edit already triggers. (Uncoloured entries
-- are unaffected but wiping all is simplest and cheap — they rebuild on next demand.)
-- Anything that mutates durationColorByTimeBreakpoints MUST call this, or the memoized
-- signature below keeps the old formatter/row signatures alive.
function DF:InvalidateDurationFormatters()
    wipe(durationFormatterCache)
    durationBreakpointsSigCache = nil
    -- The resolved ladders themselves are cached now (see GetDurationColorBreakpoints);
    -- without this the memoized signature would rebuild from stale stops and every
    -- consumer would keep painting the old ramp.
    wipe(durationBreakpointsCache)
    -- Colour curves are built from the same stops (DF:GetDurationColorSpec) — a stop edit
    -- must drop them too or the cached curve keeps painting the old ramp.
    if DF._wipeDurationCurves then DF:_wipeDurationCurves() end
end
local function GetDurationFormatter(format, hideAboveT, colorByTime, alertMode, alertThreshold, alertText, alertGlyphKey)
    format = format or "NUMBER"
    local key = format .. "|" .. tostring(hideAboveT or "") .. (colorByTime and "|C" or "")
    if colorByTime then key = key .. "|" .. DF:GetDurationBreakpointsSig() end
    local alertAtlas
    if alertMode == "TEXT" or alertMode == "GLYPH" then
        if alertMode == "GLYPH" then alertAtlas = DF:GetExpiryAlertAtlas(alertGlyphKey) end
        -- Distinct alert configs -> distinct cached formatters (text/atlas are part
        -- of the band strings, so they must key the cache too).
        key = key .. "|X" .. alertMode .. ":" .. tostring(tonumber(alertThreshold) or 5) .. ":"
                  .. (alertAtlas or tostring(alertText or ""))
    end
    if durationFormatterCache[key] == nil then
        durationFormatterCache[key] = BuildDurationFormatter(format, hideAboveT, colorByTime, alertMode, alertThreshold, alertText, alertAtlas) or false
    end
    return durationFormatterCache[key] or nil
end

-- ★ WHAT EACH FORMAT PRINTS — shown under the Duration Format dropdown.
--
-- Three samples, straddling BOTH promote points (45s · 2m32s · 1h02m), because a single
-- value cannot show a roll-up and the roll-up is the part people get wrong: "Standard
-- (45)" would have explained nothing about the report that started this.
--
-- ☠ HAND-MAINTAINED, AND DELIBERATELY IN THIS FILE. NumericRuleFormatter exposes no
-- Format method — only Add/Set/GetBreakpoints — so NUMBER, TIMER and PERCENT can only be
-- evaluated by the C-side duration binding, never from Lua. Their strings therefore
-- cannot be generated and can only be kept true by hand, so they live against the
-- breakpoints they describe rather than in the options pages. Change a breakpoint above,
-- change these.
-- These three are safe to hardcode in English: their unit suffixes come from DF's own
-- format strings ("%dm"/"%dh"), which are not locale-aware in any locale.
local DURATION_FORMAT_EXAMPLES = {
    NUMBER          = "45 · 2m · 62m",
    TIMER           = "45 · 2:32 · 62:05",
    PERCENT         = "75%",
    SECONDS_PERCENT = "45s (75%)",
    -- Fallbacks only — SHORT/FULL are generated live below, and FULL takes a single
    -- sample so its spelled-out unit fits beside the caption on the narrow bar card.
    SHORT           = "45s · 3m · 63m",
    FULL            = "45 Seconds",
}

-- ⚠ SHORT and FULL are NOT hardcoded. They render through a SecondsFormatter, whose
-- output IS locale-aware (deDE keeps its space, FULL spells the unit out in the client
-- language), so an English constant would be wrong for most users. SecondsFormatter has
-- a Format method — the rule formatters do not — so theirs comes from the REAL formatter
-- and can neither drift from the code nor be wrong in a locale.
local EXAMPLE_SAMPLES = { 45, 152, 3725 }
-- ⚠ FULL SPELLS THE UNIT OUT, and it is offered ONLY on the Aura Designer bar card —
-- the narrowest surface carrying this control. Three samples clipped there ("45 Seconds ·
-- 3 Minutes · 6…"); two measure close enough to the caption that they would probably clip
-- too, so it gets one. That is not a real loss: Full's only difference from Units is that
-- it spells the unit out, which one sample shows, and Units sits directly above it in the
-- same dropdown already demonstrating the roll-up.
local EXAMPLE_SAMPLES_VERBOSE = { 45 }

function DF:GetDurationFormatExample(format)
    format = format or "NUMBER"
    if format == "SHORT" or format == "FULL" then
        local f = GetDurationFormatter(format, nil, false)
        if f and f.Format then
            local samples = (format == "FULL") and EXAMPLE_SAMPLES_VERBOSE or EXAMPLE_SAMPLES
            local parts, ok = {}, true
            for i = 1, #samples do
                local got, s = pcall(f.Format, f, samples[i])
                if not (got and type(s) == "string" and s ~= "") then ok = false break end
                parts[i] = s
            end
            if ok then return table.concat(parts, " · ") end
        end
    end
    return DURATION_FORMAT_EXAMPLES[format]
end

-- The account-wide colour-by-time breakpoints signature. Folded into the STRUCTURAL
-- duration format keys (dur.formatKey here + the AD durationFmtKey) so a breakpoint edit
-- changes the row signature and forces a Rebuild — SetDurationText binds the formatter
-- ONCE per slot, so ApplyStyle alone can't swap in the recoloured formatter.
-- MEMOIZED: the AD struct sigs call this per indicator per UNIT_AURA inside syncPlacedPool,
-- a walk that is deliberately allocation-free — recomputing (GetGlobalDB scan + sort +
-- concat) there would churn garbage every aura event. The cache clears on
-- InvalidateDurationFormatters, which every breakpoint edit already fires.
function DF:GetDurationBreakpointsSig(scale)
    scale = scale or "TEXT_SECONDS"
    if scale ~= "TEXT_SECONDS" then return breakpointsSig(GetDurationColorBreakpoints(scale)) end
    if not durationBreakpointsSigCache then
        durationBreakpointsSigCache = breakpointsSig(GetDurationColorBreakpoints("TEXT_SECONDS"))
    end
    return durationBreakpointsSigCache
end

-- ============================================================
-- COLOUR-BY-TIME MODES (12.1 colour curve, build 68914+)
-- ============================================================
-- 68914 restored options.textColor on SetDurationText — it now forwards
-- SetTextColorCurve(curve, PROPERTY); the 68569 wrapper dropped the property arg, which
-- is the whole reason the curve was dead and colour shipped as |c escapes baked into the
-- formatter's bands. With the curve reachable, duration TEXT gets two independent dials:
--
--   INTERPOLATION  Linear = blends between stops · Step = snaps to the stop at or below
--   SCALE          seconds remaining · percent of total remaining
--
-- Probe-verified on 68914 (/al smoothcolor, readback in the lab log):
--   * Linear interpolates linearly in RGB and CLAMPS at both ends (below the first stop
--     and above the last) — it never falls to zero/black outside the authored range.
--   * Step FLOORS: x=2.5 yields the x=0 colour, x=7.5 the x=5 colour. That is exactly
--     DF's own "highest threshold <= remaining wins" rule, so STEP_SECONDS reproduces the
--     legacy bucket look with no compensation (no doubled points at band ends).
--   * RemainingPercent is expressed 0-100 (probe row G), matching the stops as stored.
--   * The curve writes the FONTSTRING's vertex colour, which inline |T textures IGNORE
--     (they keep their own baked vertex args). The expiry border/tint reveal is a |T
--     escape, so it can never blend — it stays stepped, and seconds-only because a static
--     formatter cannot know an aura's total duration. That asymmetry is a hard engine
--     ceiling, not a policy choice.
--   * |c escapes still beat the curve, so the legacy bucket path and a curve must never
--     both be armed on one fontstring (see the mutual exclusion in the row builders).
local DURATION_COLOR_MODES = {
    OFF            = { },
    SMOOTH_PERCENT = { scale = "TEXT_PERCENT", interp = "Linear" },
    SMOOTH_SECONDS = { scale = "TEXT_SECONDS", interp = "Linear" },
    STEP_PERCENT   = { scale = "TEXT_PERCENT", interp = "Step"   },
    STEP_SECONDS   = { scale = "TEXT_SECONDS", interp = "Step"   },
}
-- Curves need C_CurveUtil + the property enum; without them (pre-68914) every non-OFF
-- mode degrades to the legacy seconds BUCKETS, which is the only colour the old
-- SetDurationText could express.
local function curvesAvailable()
    return (C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor
        and Enum and Enum.DurationTextBindingProperty and Enum.LuaCurveType) and true or false
end

-- A consumer's stored value is a plain ON/OFF; the MODE it resolves to is composed from
-- the account-wide dials, so every text consumer reads the ramp the same way and the
-- Colours page is the single place that decides how. (A stored mode STRING is still
-- honoured: an in-development profile may hold one, and "OFF" must keep meaning off.)
function DF:ResolveDurationColorMode(raw)
    if raw == false or raw == nil then return "OFF" end
    -- A stored MODE STRING means only "on". It is never honoured as a mode: the dials are
    -- account-wide by design, and a per-consumer mode would silently opt that consumer out
    -- of them. Legacy profiles holding a mode string self-heal as plain ON, with no write
    -- to stored data.
    if type(raw) == "string" and (raw == "OFF" or not DURATION_COLOR_MODES[raw]) then
        return "OFF"
    end
    local scale = (DF:GetDurationTextColorScale() == "SECONDS") and "SECONDS" or "PERCENT"
    return (DF:IsDurationTextColorSmooth() and "SMOOTH_" or "STEP_") .. scale
end

-- Colour spec for a mode: { curve, property } to hand to SetDurationText's textColor, or
-- `buckets = true` for the legacy |c-escape formatter path. Cached per mode (the curve is
-- a userdata we must keep alive anyway) and invalidated with the formatters, so a
-- Colours-page stop edit rebuilds it.
local durationCurveCache = {}
local function hexToColor(hex)
    return CreateColor((tonumber(hex:sub(1, 2), 16) or 255) / 255,
                       (tonumber(hex:sub(3, 4), 16) or 255) / 255,
                       (tonumber(hex:sub(5, 6), 16) or 255) / 255, 1)
end
function DF:GetDurationColorSpec(rawOrMode)
    local mode = DF:ResolveDurationColorMode(rawOrMode)
    if mode == "OFF" then return nil end
    local cached = durationCurveCache[mode]
    if cached ~= nil then return cached or nil end
    local def = DURATION_COLOR_MODES[mode]
    -- Pre-68914: no curve -> the legacy seconds buckets are the only expressible colour.
    if not curvesAvailable() then
        durationCurveCache[mode] = { buckets = true }
        return durationCurveCache[mode]
    end
    local ok, spec = pcall(function()
        local curve = C_CurveUtil.CreateColorCurve()
        curve:SetType(Enum.LuaCurveType[def.interp])
        -- Stops are stored DESCENDING; the curve wants ascending x. Threshold 0 is always
        -- present (GetDurationColorBreakpoints guarantees the base band), so the curve
        -- always spans from 0 and both Linear and Step clamp below it.
        local bps = GetDurationColorBreakpoints(def.scale)
        for i = #bps, 1, -1 do
            curve:AddPoint(bps[i].threshold, hexToColor(bps[i].hex))
        end
        return {
            curve    = curve,
            -- ★ Compare the FULL scale key. A bare `== "PERCENT"` never matches the renamed
            -- TEXT_*/BORDER_* scales and silently binds RemainingDuration (seconds) for EVERY
            -- mode — percent stops evaluated against remaining seconds, red-for-life on short
            -- auras. Percent IS 0-100, matching the stops as stored.
            property = (def.scale == "TEXT_PERCENT") and Enum.DurationTextBindingProperty.RemainingPercent
                                                      or Enum.DurationTextBindingProperty.RemainingDuration,
        }
    end)
    durationCurveCache[mode] = (ok and spec) or { buckets = true }
    return durationCurveCache[mode]
end

-- Structural signature contribution for a colour mode. The curve binds ONCE per slot
-- (SetDurationText), so a mode change or a stop edit must move the row/indicator struct
-- sig and force a Rebuild — exactly like the formatter's own breakpoints sig.
function DF:GetDurationColorSig(rawOrMode)
    local mode = DF:ResolveDurationColorMode(rawOrMode)
    if mode == "OFF" then return "" end
    local def = DURATION_COLOR_MODES[mode]
    return ":C" .. mode .. ":" .. DF:GetDurationBreakpointsSig(def.scale)
end

-- True when this mode paints via the legacy |c-escape BUCKET formatter rather than a
-- curve — the formatter must then bake colour into its bands (and the two must never
-- both be armed, since escapes beat the curve).
function DF:DurationColorUsesBuckets(rawOrMode)
    local spec = DF:GetDurationColorSpec(rawOrMode)
    return (spec and spec.buckets) and true or false
end

-- Declared as a method so InvalidateDurationFormatters (defined ABOVE the cache) can
-- reach the upvalue without forward-declaring it.
function DF:_wipeDurationCurves()
    wipe(durationCurveCache)
end

-- /df debug cbt — colour-by-time ground truth. Reports what the engine ACTUALLY resolved
-- rather than what the Colours page shows: whether the curve APIs are reachable at all
-- (if not, every mode silently degrades to the legacy seconds buckets = stepped seconds
-- no matter what the dials say), the account-wide dials, the mode a plain enabled
-- consumer composes, and whether that mode produced a real curve or the bucket fallback.
function DF:DebugDumpColorByTime(threshold)
    local o = DF:Out("Colour by Time")
    -- Strips ONE level of the call sites' hand-indent so o:Line supplies the base
    -- indent while their relative nesting survives.
    local function say(fmt, ...) o:Line((string.format(fmt, ...):gsub("^  ", ""))) end
    say("  curve APIs reachable: %s", tostring(curvesAvailable()))
    say("    C_CurveUtil.CreateColorCurve=%s CreateColor=%s DurationTextBindingProperty=%s LuaCurveType=%s",
        tostring(C_CurveUtil and C_CurveUtil.CreateColorCurve ~= nil), tostring(CreateColor ~= nil),
        tostring(Enum and Enum.DurationTextBindingProperty ~= nil), tostring(Enum and Enum.LuaCurveType ~= nil))
    local g = DF.GetGlobalDB and DF:GetGlobalDB()
    say("  stored dials: smooth=%s scale=%s", tostring(g and g.durationTextColorSmooth),
        tostring(g and g.durationTextColorScale))
    say("  resolved dials: smooth=%s scale=%s", tostring(DF:IsDurationTextColorSmooth()),
        tostring(DF:GetDurationTextColorScale()))
    local mode = DF:ResolveDurationColorMode(true)
    local spec = DF:GetDurationColorSpec(mode)
    say("  enabled consumer -> mode=%s  curve=%s  buckets=%s", tostring(mode),
        tostring(spec and spec.curve ~= nil), tostring(spec and spec.buckets == true))
    say("  sig=%s", tostring(DF:GetDurationColorSig(mode)))
    -- The TWO shared ramps. Duration text reads the one its scale names; each expiry
    -- reveal reads the one matching its OWN unit, so both can be live at once.
    for _, s in ipairs({ "TEXT_SECONDS", "TEXT_PERCENT" }) do
        local bps = GetDurationColorBreakpoints(s)
        local parts = {}
        for _, bp in ipairs(bps) do parts[#parts + 1] = bp.threshold .. "=" .. tostring(bp.hex) end
        say("  %s: %s", s, table.concat(parts, " "))
    end

    -- EXPIRY REVEALS, per indicator. Bands and the Alert Below threshold are ONE formatter
    -- sampled against ONE property, so each indicator's unit governs both — and only stops
    -- BELOW its threshold ever render, which is the usual "why is my top colour missing".
    o:Section("Expiry reveals", "unit, threshold and ramp are PER INDICATOR")
    local Engine = DF.AuraDesigner and DF.AuraDesigner.Engine
    local seen, found = {}, 0
    for _, adMode in ipairs({ "party", "raid" }) do
        local adDB = DF.GetModeAuraDesigner and DF:GetModeAuraDesigner(adMode)
        if adDB and not seen[adDB] then
            seen[adDB] = true
            local spec = Engine and Engine.ResolveSpec and Engine:ResolveSpec(adDB)
            local pools = {}
            if spec and adDB.auras and adDB.auras[spec] then pools[#pools + 1] = adDB.auras[spec] end
            if adDB.otherAuras then pools[#pools + 1] = adDB.otherAuras end
            for _, pool in ipairs(pools) do
                for auraName, auraCfg in pairs(pool) do
                    local inds = type(auraCfg) == "table" and auraCfg.indicators
                    if type(inds) == "table" then
                        for _, ind in ipairs(inds) do
                            if ind.expiryAlertEnabled and DF.Expiration then
                                found = found + 1
                                local unit  = DF.Expiration:Unit(ind)
                                local ipct  = (unit == "PERCENT")
                                local liveT = DF.Expiration:Threshold(ind)
                                say("  [%s] %s %s: %s  below %s%s  ramp=%s  -> a 12s aura reveals at %.1fs",
                                    adMode, tostring(auraName), tostring(ind.type or "?"),
                                    tostring(ind.expiryAlertMode or "BORDER"),
                                    tostring(liveT), ipct and "%" or "s",
                                    DF:GetDurationRampKey(unit),
                                    ipct and (12 * liveT / 100) or math.min(12, liveT))
                                -- Only a BYTIME reveal reads the ramp; a static one is one colour.
                                if ind.expiryAlertBorderColorMode == "BYTIME" then
                                    local parts, hidden = {}, {}
                                    for _, bp in ipairs(GetDurationColorBreakpoints(DF:GetDurationRampKey(unit))) do
                                        local at = tonumber(bp.threshold) or 0
                                        local into = (at < liveT) and parts or hidden
                                        into[#into + 1] = ("%s%s=%s"):format(tostring(at), ipct and "%" or "s", tostring(bp.hex))
                                    end
                                    say("      bands: %s", (#parts > 0) and table.concat(parts, "  ") or "none")
                                    if #hidden > 0 then
                                        -- Stops above the threshold are the usual
                                        -- "why is my top colour missing", so WARN.
                                        o:Line(("    above the threshold (never render): %s")
                                            :format(table.concat(hidden, "  ")), "WARN")
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    if found == 0 then say("  no alerted AD indicators found") end
end

-- Account-wide duration-text update rate (Wave 5a) -> the native binding's
-- `updateInterval` (minimum seconds between automatic text refreshes; 0 = every
-- game tick). Rides every duration spec: the AD folds it into durationFmtKey, which IS
-- structural (Rebuild), while rows re-bind it from ApplyStyle — it is deliberately NOT
-- in rowStructSig.
-- NORMAL — the default — returns NIL: the spec omits the key and the binding
-- keeps Blizzard's own default cadence. The C-side default is not documented
-- anywhere addon-readable, so the default option must not guess a number —
-- shipping is behavior-neutral by construction. MEMOIZED like the breakpoints
-- sig above (the builders/sigs run per drive); the Options dropdown fires the
-- invalidator on change.
local AURA_DURATION_UPDATE_INTERVALS = { SMOOTH = 0.1, PERFORMANCE = 1.0 }
local durationUpdateIntervalCache   -- resolved seconds, or false = NORMAL/native default
function DF:InvalidateAuraDurationUpdateInterval()
    durationUpdateIntervalCache = nil
end
function DF:GetAuraDurationUpdateInterval()
    local c = durationUpdateIntervalCache
    if c == nil then
        local g = DF.GetGlobalDB and DF:GetGlobalDB()
        c = (g and AURA_DURATION_UPDATE_INTERVALS[g.auraDurationUpdateInterval]) or false
        durationUpdateIntervalCache = c
    end
    return c or nil
end


-- Percent renderer for the percent-family duration formats ("45%"): one band,
-- rounding down, min 1 so a dying aura reads "1%" until it drops (mirrors the
-- seconds bands' min). ONLY meaningful sampled against RemainingPercent via
-- SetTextFormat — a plain SetFormatter would feed it seconds. No colour or
-- threshold inputs -> memoised for the session; a Colours-page edit never
-- touches it (the colour curve tints the whole fontstring on top).
local percentFormatterMemo
local function GetPercentFormatter()
    if percentFormatterMemo ~= nil then return percentFormatterMemo or nil end
    percentFormatterMemo = false
    if C_StringUtil and C_StringUtil.CreateNumericRuleFormatter and Enum and Enum.NumericRuleFormatRounding then
        local ok, f = pcall(function()
            local fmt = C_StringUtil.CreateNumericRuleFormatter()
            fmt:AddBreakpoint({ threshold = 0, step = 1, rounding = Enum.NumericRuleFormatRounding.Down,
                                min = 1, format = "%.0f%%" })
            return fmt
        end)
        if ok and f then percentFormatterMemo = f end
    end
    return percentFormatterMemo or nil
end

-- Resolve a Duration Format VALUE into the spec's (formatter, textFormat) pair —
-- the ONE resolver every duration-text surface uses (buff/debuff/defensive rows +
-- the AD factory), so a new format lands everywhere at once.
--   NUMBER/SHORT/FULL      -> plain seconds-sampled formatter (textFormat nil).
--   PERCENT                -> "45%": one SetTextFormat component sampling
--                             RemainingPercent (68914 multi-component API).
--   SECONDS_PERCENT        -> "12s (45%)": SHORT seconds + percent, two
--                             components each sampling its OWN property.
-- hideAboveT deliberately does NOT apply to the percent family: its threshold is
-- seconds banded into a seconds-sampled formatter — a percent component can't
-- blank on a seconds cut, and blanking only the seconds half would leave a
-- floating "(45%)". The GUI greys Hide Above when a percent format is picked.
-- colorByTime (the pre-68914 |c bucket fallback) only ever reaches the plain
-- formats: a client old enough to bucket lacks SetTextFormat, so the percent
-- family falls back to plain NUMBER there rather than render wrong bands.
function DF:GetDurationFormatFields(format, hideAboveT, colorByTime)
    if format == "PERCENT" or format == "SECONDS_PERCENT" then
        local pct = GetPercentFormatter()
        local prop = Enum and Enum.DurationTextBindingProperty
        if pct and prop then
            if format == "PERCENT" then
                return nil, { formatString = "{}", components = {
                    { property = prop.RemainingPercent, formatter = pct },
                } }
            end
            local secs = GetDurationFormatter("SHORT", nil, colorByTime)
            if secs then
                return nil, { formatString = "{} ({})", components = {
                    { property = prop.RemainingDuration, formatter = secs },
                    { property = prop.RemainingPercent,  formatter = pct },
                } }
            end
        end
        return GetDurationFormatter("NUMBER", hideAboveT, colorByTime), nil
    end
    return GetDurationFormatter(format, hideAboveT, colorByTime), nil
end

-- Percent-family membership — the GUI greys Hide Above off this (see
-- GetDurationFormatFields for why the two can't compose).
function DF:IsPercentDurationFormat(format)
    return format == "PERCENT" or format == "SECONDS_PERCENT"
end

-- Expiry Alert ELEMENT formatter (AD placed indicators): the alert-element variant
-- of BuildDurationFormatter — payload below the threshold, EMPTY above; no countdown,
-- no colour-by-time (the indicator's duration text keeps its own formatter). Cached in
-- the shared duration cache under a distinct "XEL|" key prefix (duration-text keys
-- always start with the format name, so the two variants can never collide). `size`
-- keys the cache too: the GLYPH |A escape bakes it into the band string, and the
-- factory treats every alert change as STRUCTURAL (Rebuild re-binds the formatter).
function DF:GetExpiryAlertElementFormatter(mode, threshold, text, glyphKey, size)
    if mode ~= "TEXT" and mode ~= "GLYPH" then return nil end
    local alertAtlas
    if mode == "GLYPH" then alertAtlas = DF:GetExpiryAlertAtlas(glyphKey) end
    local key = "XEL|" .. mode .. ":" .. tostring(tonumber(threshold) or 5)
        .. ":" .. tostring(math.floor(tonumber(size) or 14))
        .. ":" .. (alertAtlas or tostring(text or ""))
    if durationFormatterCache[key] == nil then
        durationFormatterCache[key] = BuildDurationFormatter(nil, nil, nil,
            mode, threshold, text, alertAtlas, true, size, glyphKey) or false
    end
    return durationFormatterCache[key] or nil
end

-- Expiry BORDER element formatter (AD placed indicators): the |T frame TGA revealed below
-- the alert threshold, empty above. Two colour modes, both secret-safe (Blizzard picks the
-- band from the SECRET remaining time):
--   STATIC  -> one band, |T tinted to `staticColor`.
--   BYTIME  -> one band per BORDER-ramp step below the threshold, each |T tinted to that
--              breakpoint's colour. Breakpoints sig keys the cache (and the factory struct
--              key) so a Colours-page edit rebuilds the bind-frozen formatter.
-- The reveal reads the SAME account-wide ramp as the duration text, picked by `unit`
-- ("SECONDS" | "PERCENT" — the indicator's own expiryAlertThresholdUnit). One set of
-- colours for "time is running out"; the reveal simply cannot BLEND between them (the |T
-- escapes ignore the fontstring vertex colour a colour curve writes), so it steps where
-- text may blend.
-- UNIT: these bands and the reveal threshold are ONE formatter sampled against ONE
-- property, so `unit` governs both — which ramp is read AND the unit `threshold` arrives
-- in. On PERCENT the caller must bind this formatter to RemainingPercent
-- (Features/Expiration.lua feeds it through textFormat); binding it the default way
-- would judge percent bands against remaining seconds.
-- Cached under an "XBEL|" prefix (duration-text keys start with the format name, never "X").
function DF:GetExpiryBorderElementFormatter(threshold, width, height, colorMode, staticColor, thickness, unit)
    if not (C_StringUtil and C_StringUtil.CreateNumericRuleFormatter and Enum and Enum.NumericRuleFormatRounding) then return nil end
    local alertT = tonumber(threshold) or 5
    if alertT < 1 then alertT = 1 end
    local w = math.max(1, math.floor(tonumber(width) or 18))
    local h = math.max(1, math.floor(tonumber(height) or tonumber(width) or 18))
    local tex = borderTexture(thickness)
    local byTime = (colorMode == "BYTIME")
    local scaleKey = DF:GetDurationRampKey(unit)   -- picks the ramp AND the sampled property
    local key = "XBEL|" .. tostring(alertT) .. ":" .. tostring(w) .. "x" .. tostring(h) .. ":" .. tostring(thickness or "MEDIUM") .. ":" .. scaleKey .. ":"
        .. (byTime and ("T:" .. DF:GetDurationBreakpointsSig(scaleKey)) or ("S:" .. colorToHex(staticColor or { r = 1, g = 0.2, b = 0.2 })))
    if durationFormatterCache[key] == nil then
        local ok, f = pcall(function()
            local down = Enum.NumericRuleFormatRounding.Down
            local fmt = C_StringUtil.CreateNumericRuleFormatter()
            if byTime then
                -- One coloured band per stop, in the ramp's own unit (seconds remaining or
                -- percent of duration — whichever `unit` selected), each holding its colour
                -- up to the next-higher band. Mirrors colorHexAt, and IS the duration-text
                -- ramp: same list, same numbers, same meaning.
                -- A stop AT OR ABOVE the reveal threshold simply never renders — the reveal
                -- does not exist up there. That is the same "a stop past the aura's duration
                -- never shows" the text ramp has always had, so the two behave alike.
                for _, bp in ipairs(GetDurationColorBreakpoints(scaleKey)) do
                    if (tonumber(bp.threshold) or 0) < alertT then
                        fmt:AddBreakpoint({ threshold = bp.threshold, step = 1, rounding = down, min = 1,
                            format = borderEscapeHex(w, h, bp.hex, tex) })
                    end
                end
            else
                fmt:AddBreakpoint({ threshold = 0, step = 1, rounding = down, min = 1,
                    format = borderEscapeHex(w, h, colorToHex(staticColor or { r = 1, g = 0.2, b = 0.2 }), tex) })
            end
            fmt:AddBreakpoint({ threshold = alertT, step = 1, rounding = down, format = "" })   -- empty above threshold
            return fmt
        end)
        durationFormatterCache[key] = (ok and f) or false
    end
    return durationFormatterCache[key] or nil
end

-- ⚠ STACKS FORMATTERS ARE FORBIDDEN on container rows — do not re-add one. Blizzard's
-- ApplyApplicationCount calls formatter:FormatNumber(applications) in LUA with the
-- stack count, which is SECRET in combat; formatter userdata cannot hold secrets, so
-- the call throws inside the container's dirty pass → the dirty-flag latch bricks the
-- container for the session. Bind-time validation can't catch it (AssertValidFormatter
-- test-drives with a non-secret value). The native no-formatter path (shows counts > 1,
-- rendered secure-side via secretwrap) is the only secret-safe option — `stackMinimum`
-- other than 2 is therefore not expressible on 12.1 container rows. Duration-text
-- formatters are NOT affected (C-side DurationTextBinding handles secrets).

-- (Removed: GetDurationColorCurve. On 68569 the smooth duration-text colour curve was
-- NOT addon-reachable — SetDurationText{textColorCurve} dropped the required `property`
-- arg and the button's DurationTextBinding is PRIVATE — so colour shipped as |cRRGGBB
-- escapes baked into the duration formatter's bands (C-side, secret-safe:
-- BuildDurationFormatter above). 68914 restored the curve; see COLOUR-BY-TIME MODES.
-- Poking Blizzard-owned binding state on a live button remains the touch class behind
-- the combat dirty-latch freeze.)

-- Stable signature of an excludeSpellIDs map (sorted IDs) — exclude-set changes
-- (AD-dedup, missing-buff hide) are TUNING (Wave 1: SetAuraGroupCandidateFilters is a
-- live mutator), so the row TUNING signature must move when the set does — the row
-- re-applies the maps in place via ApplyTuning instead of a teardown+recreate.
local function excludeSig(cf)
    local m = cf and cf.excludeSpellIDs
    if not m then return "" end
    local ids = {}
    for id in pairs(m) do ids[#ids + 1] = id end
    table.sort(ids)
    return table.concat(ids, ",")
end

-- Include-map counterpart (filter-registry selection resolved to includeSpellIDs) —
-- same tuning rule: the row TUNING signature must move when the set does. Presence-marked
-- ("I:" prefix) so an EMPTY-but-present include map (include-nothing, e.g. the only
-- selected custom filter has zero spells) still differs from no map at all — the
-- all -> include-nothing transition must re-apply.
local function includeSig(cf)
    local m = cf and cf.includeSpellIDs
    if not m then return "" end
    local ids = {}
    for id in pairs(m) do ids[#ids + 1] = id end
    table.sort(ids)
    return "I:" .. table.concat(ids, ",")
end

-- Sort Order dropdown ("DEFAULT"/"TIME"/"NAME") + Mine First / Reverse checkboxes
-- -> config.sort (AuraContainerSortMethod/SortDirection member NAMES). Rides the
-- TUNING sig (rows: rowTuningSig serializes method + direction; AD groups fold
-- the raw fields into their tuning sig), so changes apply in place via
-- ApplyTuning. nil = no sort declared = Blizzard's inbound default (mine-first
-- slot order) — today's DEFAULT behaviour, kept byte-identical.
-- SHARED (Wave 2): exposed on DF so the AD group families (filter / other-buff /
-- debuff groups, AuraDesigner/Factory.lua) map their per-group sort fields
-- through the SAME function as the rows — callers feed their own storage.
-- Sort orders whose native method has NO mine-first variant, so "My Auras First" is
-- inert while one is selected and the GUI greys it (same treatment DEFAULT already gets).
-- APPLIED is the only one: Blizzard ships AuraInstanceIDOnly with no plain AuraInstanceID.
local SORT_ORDERS_WITHOUT_MINE_FIRST = { DEFAULT = true, APPLIED = true }
function DF:SortOrderSupportsMineFirst(order)
    return not SORT_ORDERS_WITHOUT_MINE_FIRST[order or "DEFAULT"]
end

function DF:BuildAuraSort(order, mineFirst, reverse)
    local method
    if order == "TIME" then
        method = mineFirst and "Expiration" or "ExpirationOnly"
    elseif order == "NAME" then
        method = mineFirst and "Name" or "NameOnly"
    elseif order == "APPLIED" then
        -- Chronological, never-reshuffling order: auraInstanceIDs are handed out in
        -- application order and the comparator is a plain `a.auraInstanceID <
        -- b.auraInstanceID` (Blizzard_FrameXMLUtil/AuraUtil.lua), so an aura keeps its
        -- place when it refreshes instead of jumping as its remaining time changes.
        -- Mine-first cannot ride this one — there is no non-"Only" variant of it.
        method = "AuraInstanceIDOnly"
    elseif reverse then
        -- DEFAULT + Reverse: the direction needs an explicit method to ride on.
        method = "Default"
    end
    if not method then return nil end
    return { method = method, direction = reverse and "Reverse" or nil }
end

-- Colour-mode ramps. A StatusBar CROPS its fill texture to the filled fraction, so a
-- baked colour RAMP as the texture makes the visible tip colour walk the ramp as the
-- native fill drains: colour-by-remaining with ZERO reads, which is the only way to do
-- it in 12.1 (remaining time is secret). Two hard constraints, both probe-confirmed:
--   * it keys off FRACTION remaining, never seconds — so it CANNOT mirror the
--     seconds-based durationColorByTimeBreakpoints thresholds, only their palette;
--   * the ramps are baked images and deliberately NOT driven by the colour pickers.
--     The fill crop clips only the statusbar's own texture (children are untouched),
--     and GetValue() returns a SECRET number, so neither a segmented ramp nor a
--     self-tinted one is possible. Don't re-litigate this without a new probe.
-- One orientation per curve. The ramp is painted for the DRAIN case: red at the left
-- end, green at the right, so the tip walks green -> red as the bar empties. That is
-- the only case there is - the bar always drains (see `direction` below), and Reverse
-- Fill needs NO mirrored art: the StatusBar flips the
-- texture along with the fill, so the ramp's relationship to the tip already survives.
-- VERTICAL bars need no second file either: SetRotatesTexture turns the same art.
-- Because they key off fraction, the two DF ramps are baked from the PERCENT scale's
-- DEFAULTS (DEFAULT_PERCENT_BREAKPOINTS above): f75555 at 0%, ff9838 at 25%, ffd23d at
-- 50%, 5fe05f at 75%, flat green above. The smooth ramp blends between those stops; the
-- stepped one floors to them, so the bar shows the same four hard bands the stepped
-- duration text does. Both are generated by Tools/generate_curves.py — re-run it if the
-- percent defaults ever move. The art carries the DEFAULTS, not the user's edited stops,
-- since a baked image cannot follow the pickers. Stored keys are frozen: DF means the
-- smooth ramp.
-- The files are named *_Curve on purpose. Bare DF_* names belong to the LibSharedMedia
-- STATUSBAR textures registered in Config.lua — DF_Smooth is one of them, a bar texture
-- a user can pick — so a ramp must never be given one of those file names.
local CURVE_TEXTURES = {
    DF       = "Interface\\AddOns\\DandersFrames\\Media\\DF_Curve_Smooth",
    DFSTOPS  = "Interface\\AddOns\\DandersFrames\\Media\\DF_Curve_Stops",
    CLASSIC  = "Interface\\AddOns\\DandersFrames\\Media\\Classic_Curve",
}

-- The Color Mode dropdown's option set, SHARED by every consumer: the buff / debuff /
-- defensive Bar Style groups (Options/Options.lua) and both Aura Designer cards (group
-- + placed indicator). Inlining it per call site is how the four copies drifted — three
-- carried no _order, so CreateDropdown fell back to sorting by LABEL and listed them in
-- a different order than the one copy that did. Keep STATIC first (it is the default);
-- the ramps follow in the order they escalate.
local COLOR_MODE_ORDER = { "STATIC", "DF", "DFSTOPS", "CLASSIC" }
function DF:GetDurationBarColorModes()
    local L = DF.L
    return {
        STATIC  = L["Static"],
        DF      = L["DF Smooth"],
        DFSTOPS = L["DF Stops"],
        CLASSIC = L["Classic"],
        _order  = COLOR_MODE_ORDER,
    }
end

-- Shared predicate: does this colour mode swap the fill texture for a ramp? The GUI
-- uses it to dim Texture / Bar Color, both of which a curve mode overrides. One source
-- of truth: add a ramp to CURVE_TEXTURES above and every consumer follows.
function DF:IsDurationBarCurveMode(mode) return CURVE_TEXTURES[mode] ~= nil end
-- The ramp texture for a curve colour mode (nil for STATIC / unknown). Lets a consumer
-- outside this file (the AD bar factory) opt a StatusBar's fill into the same green->red
-- ramp the duration-bar strips use.
function DF:GetDurationBarCurveTexture(mode) return CURVE_TEXTURES[mode] end

-- Duration bar (Wave 3, #205): prefixed key block -> the engine's style.bar
-- STRIP spec (fill = false; the fill shape is AD-only). Returns nil when the
-- Enabled key is off/absent, so disabled configs stay byte-identical to
-- pre-Wave-3 output (no style.bar key at all). The tonumber clamps are
-- load-bearing: they guarantee styling (styleBarShared / strip geometry) and
-- the layout reservation (stripReservation) see the SAME number for height/gap
-- even if a profile carries garbage — both engine defaults are 4/1.
-- SHARED: rows pass (db, "buffDurationBar"/"debuffDurationBar"/
-- "defensiveDurationBar"); the AD group families pass (group.style,
-- "durationBar") — one builder, callers feed their own storage.
function DF:BuildDurationBarSpec(store, keyPrefix)
    if not store or store[keyPrefix .. "Enabled"] ~= true then return nil end
    local curve = CURVE_TEXTURES[store[keyPrefix .. "ColorMode"]]
    return {
        show        = true,
        fill        = false,   -- strip shape (out-of-rect; the engine reserves wrap space)
        position    = (store[keyPrefix .. "Position"] == "TOP") and "TOP" or "BOTTOM",
        height      = tonumber(store[keyPrefix .. "Height"]) or 4,
        gap         = tonumber(store[keyPrefix .. "Gap"]) or 1,
        -- Curve mode overrides the configured texture; `curve` tells styleBarShared to
        -- force a white tint, since any colour would multiply the ramp and muddy it.
        texture     = curve or store[keyPrefix .. "Texture"],
        curve       = curve and true or nil,
        color       = store[keyPrefix .. "Color"],
        bgColor     = store[keyPrefix .. "BGColor"],
        reverseFill = store[keyPrefix .. "ReverseFill"] and true or false,
        -- Enum.StatusBarTimerDirection MEMBER NAME, and deliberately NOT a setting.
        -- RemainingTime = the bar DRAINS; ElapsedTime (Blizzard's default, hence the
        -- explicit pass) fills from empty as the aura runs, which contradicts what a
        -- "duration bar" means and runs the colour curve backwards. Nobody wants that,
        -- so we don't expose it. Reverse Fill still flips which END it drains toward.
        direction   = "RemainingTime",
    }
end

-- Tooltips page -> native aura-button tooltip placement. The button's
-- SetTooltipAnchorPoint/SetHideTooltipInCombat are plain mixin state read at hover
-- time (SetOwner anchor + the ShouldShowTooltip combat gate), so this spec rides
-- style.* and hot-applies through the cosmetic ApplyStyle pass — no rebuild.
-- key = "Buff"/"Debuff"/"Defensive" (the Tooltips page's per-row blocks).
-- The tooltip is Blizzard's forbidden AuraButtonTooltip, so the only lever is an
-- owner-relative or cursor anchor name: there is no "game default" placement.
--   CURSOR  -> cursor-follow anchor, side picked from AnchorPos (offsets unused,
--              matching the page greying them out)
--   FRAME   -> "ANCHOR_"..AnchorPos on the hovered icon + the X/Y offsets.
--              CENTER has no native anchor name -> ANCHOR_BOTTOMLEFT 0,0
--              (SetTooltipAnchorPoint asserts on anything off its list).
--   DEFAULT -> FRAME. A stored value the page no longer offers; it shows as the icon.
local NATIVE_TOOLTIP_POINTS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}
local function buildTooltipSpec(db, key)
    local mode = db["tooltip" .. key .. "Anchor"]
    local pos  = db["tooltip" .. key .. "AnchorPos"]
    local point, x, y = "ANCHOR_BOTTOMLEFT", 0, 0
    if mode == "CURSOR" then
        if pos == "LEFT" or pos == "TOPLEFT" or pos == "BOTTOMLEFT" then
            point = "ANCHOR_CURSOR_RIGHT"
        elseif pos == "RIGHT" or pos == "TOPRIGHT" or pos == "BOTTOMRIGHT" then
            point = "ANCHOR_CURSOR_LEFT"
        else
            point = "ANCHOR_CURSOR"
        end
    elseif NATIVE_TOOLTIP_POINTS[pos] then
        point = "ANCHOR_" .. pos
        x = db["tooltip" .. key .. "X"] or 0
        y = db["tooltip" .. key .. "Y"] or 0
    end
    return {
        point = point, x = x, y = y,
        hideInCombat = db["tooltip" .. key .. "DisableInCombat"] == true,
    }
end

-- ☠ MY BUFFS DEDUP HIDES ONLY YOUR OWN CASTS. The Aura Designer shows those ids for
-- your casts alone, so another player's cast must stay on the buff bar or it shows
-- nowhere. "Mine" is only expressible as the PLAYER filter token, and a token is per
-- group, so with Only Mine off the row splits into a PLAYER group (ids hidden) and a
-- !PLAYER group (ids kept). The two are disjoint, so nothing doubles.
-- ⚠ Each group takes the full Max (the engine has no row-wide cap), so the split row
-- can show up to twice Max Buffs, and your casts sort ahead of others'. The debuff row
-- lives with the same limit (DF:GetDebuffRowGroupCount) and the Max Buffs note says
-- so; hiding buffs to keep the number exact is the worse failure.
-- Returns the (possibly replaced) filter list and config-level candidate filters.
local function SplitBuffRowForOwnCasts(filter, candidateFilters, mineOnly)
    if not (mineOnly and next(mineOnly)) then return filter, candidateFilters end
    if not (type(filter) == "table" and #filter == 1 and type(filter[1]) == "string") then
        return filter, candidateFilters
    end
    local function withoutMine(cf)
        local out = {}
        if cf then for k, v in pairs(cf) do out[k] = v end end
        if out.includeSpellIDs then
            local inc = {}
            for id in pairs(out.includeSpellIDs) do
                if not mineOnly[id] then inc[id] = true end
            end
            out.includeSpellIDs = inc
        else
            local excl = {}
            if out.excludeSpellIDs then
                for id in pairs(out.excludeSpellIDs) do excl[id] = true end
            end
            for id in pairs(mineOnly) do excl[id] = true end
            out.excludeSpellIDs = excl
        end
        return out
    end
    local f = filter[1]
    for component in f:gmatch("[^|]+") do
        if component == "PLAYER" then
            -- Only Mine already: the whole row is your casts.
            return filter, withoutMine(candidateFilters)
        end
    end
    -- noVisLatch: for a unit outside your world the engine cannot tell who cast an aura, so
    -- these two records fail open -- each aura shows once without the own-cast split, or a
    -- tracked buff shows on the bar as well as in the Aura Designer. Both beat the latch's
    -- answer, which blanks the whole row (every other player's buffs too).
    local mineCF = withoutMine(candidateFilters)
    -- Every included spell is a My Buffs id: the own-casts half has nothing left to show,
    -- and an empty include list is ambiguous to the engine (it may read as "no selection").
    if mineCF.includeSpellIDs and next(mineCF.includeSpellIDs) == nil then
        return {
            { filter = f .. "|!PLAYER", key = "others", candidateFilters = candidateFilters, noVisLatch = true },
        }, candidateFilters
    end
    return {
        { filter = f .. "|PLAYER",  key = "mine",   candidateFilters = mineCF, noVisLatch = true },
        { filter = f .. "|!PLAYER", key = "others", candidateFilters = candidateFilters, noVisLatch = true },
    }, candidateFilters
end

-- ============================================================
-- PURGEABLE BUFFS (a frame's own hook: frame.dfBuffPurgeable, see rowPurge below)
-- Which enemy buff the player can purge or spellsteal is NOT readable by addon code
-- (isStealable is secret, or matches nothing in instanced PvP). The ENGINE knows:
-- RAID_PLAYER_DISPELLABLE on HELPFUL is "a buff with a dispel type the player can
-- remove" -- the purge set on an enemy. So the row is split into two groups by that
-- token: the purgeable group FIRST (so those buffs lead the row), wearing a record
-- style that rings each icon (`highlight`, Frames/AuraContainer.lua applyRecordStyle,
-- drawn from the `buffPurgeable` DF.Border keys), then the rest with the token negated.
-- Nothing here reads an aura.
--
-- ☠ FRIENDLY UNITS NEVER GLOW. The token's meaning on a friendly unit's buffs is not
-- documented, so on a unit the player cannot attack the purgeable group gets the dead
-- candidate map (nothing passes) and the rest group takes the plain filter: every buff
-- in one plain group. The SPLIT stays (same record keys), so a target that turns from
-- hostile to friendly is a TUNING change, which applies in place and in combat; only
-- switching the feature itself rebuilds the row.
--
-- ⚠ Blizzard caps each GROUP at the row's Max (GetDebuffRowGroupCount), so the drive
-- shares Max between the groups (DF:BuffPurgeCaps) to keep the row at Max in all.
--
-- `hostile`: true = split by the token; false = split held dark (friendly / unknown).
-- Accepts the plain string list (BuildDirectBuffFilters) or the record list of
-- SplitBuffRowForOwnCasts; anything else comes back unchanged.
local PURGE_DEAD_CF = { maxDuration = 0 }
local function SplitBuffRowForPurge(filter, hostile, db)
    if type(filter) == "string" then filter = { filter } end
    if type(filter) ~= "table" or #filter == 0 then return filter end
    local token = AuraFilters.RaidPlayerDispellable or "RAID_PLAYER_DISPELLABLE"
    local recs = {}
    for i, e in ipairs(filter) do
        if type(e) == "string" then
            recs[i] = { f = e, key = "row" .. i }
        elseif type(e) == "table" and type(e.filter) == "string" then
            recs[i] = { f = e.filter, key = tostring(e.key or i), cf = e.candidateFilters, noVisLatch = e.noVisLatch }
        else
            return filter
        end
    end
    -- ONE style table for every purgeable record (the test preview tells "one styled
    -- treatment" from "a layout group" by identity -- AuraContainer's test shapes).
    local style = { highlight = { db = db, prefix = "buffPurgeable" } }
    local out = {}
    for _, r in ipairs(recs) do
        -- ⚠ Not `hostile and r.cf or DEAD`: a record with no candidate filters of its
        -- own (nil: the row's apply) would fall through to the dead map.
        local cf = PURGE_DEAD_CF
        if hostile then cf = r.cf end
        out[#out + 1] = { filter = r.f .. "|" .. token, key = r.key .. "_purge",
                          candidateFilters = cf, noVisLatch = r.noVisLatch, style = style }
    end
    for _, r in ipairs(recs) do
        out[#out + 1] = { filter = hostile and (r.f .. "|!" .. token) or r.f, key = r.key .. "_rest",
                          candidateFilters = r.cf, noVisLatch = r.noVisLatch }
    end
    return out
end
DF.SplitBuffRowForPurge = SplitBuffRowForPurge

-- Map a prefixed aura-row setting block (buff*/debuff*) -> DF.AuraContainer config.
-- prefix = "buff" (debuff reuses this later). opts.filterList is the PRE-BUILT native
-- filter list (buffs: BuildDirectBuffFilters); opts.unit is the initial unit token.
-- Scale note: layoutRow SetScale(layout.scale)'s each button, so fonts / border / spacing
-- all inherit the row scale — pass BASE (unscaled) sizes here, exactly as the db stores them.
function DF:BuildAuraRowConfig(db, prefix, opts)
    opts = opts or {}
    prefix = prefix or "buff"
    local function g(suffix) return db[prefix .. suffix] end
    local filter = opts.filterList
    if filter == nil then filter = (prefix == "debuff") and "HARMFUL" or "HELPFUL" end

    local iconSize = g("Size") or 20
    -- The row's offsets live in its scaled space (see the layout below).
    local rowScale = tonumber(g("Scale")) or 1
    if rowScale <= 0 then rowScale = 1 end
    local dur
    if g("ShowDuration") ~= false then
        local durFormat = g("DurationFormat") or "NUMBER"
        -- Colour-by-time: the stored value is a plain ON/OFF — ResolveDurationColorMode
        -- composes the MODE from the account-wide dials (a stored mode string counts as ON).
        -- On 68914+ every mode paints through the native colour CURVE; only the pre-68914
        -- fallback bakes |c escapes into the formatter's bands, and the two are mutually
        -- exclusive because escapes beat the curve.
        local colorMode = DF:ResolveDurationColorMode(g("DurationColorByTime"))
        local colorSpec = DF:GetDurationColorSpec(colorMode)
        local colorByTime = DF:DurationColorUsesBuckets(colorMode)
        local hideAboveT = (g("DurationHideAboveEnabled") and g("DurationHideAboveThreshold")) or nil
        -- Hide Above can't compose with the percent-family formats (seconds-banded
        -- vs percent-sampled — see GetDurationFormatFields); zeroed here so the
        -- formatKey below stays truthful too. The GUI greys the controls to match.
        if DF:IsPercentDurationFormat(durFormat) then hideAboveT = nil end
        -- Text styling (font/scale/outline/anchor/offsets/justify/colour) is a shared
        -- DF.TextStyle spec; the factory applies it via TextStyle:Apply. The justify box
        -- is the icon rect. Feature fields (show/formatter/formatKey) ride on top.
        dur = DF.TextStyle:BuildSpec(db, prefix .. "Duration", {
            baseSize = 10, defaultAnchor = "CENTER", boxW = iconSize, boxH = iconSize,
        })
        dur.show = true
        dur.stableCenter = true   -- centred countdown: stable box, no shift, no wobble
        dur.formatter, dur.textFormat = DF:GetDurationFormatFields(durFormat, hideAboveT, colorByTime)
        -- Either colour path (curve or legacy buckets) owns the text colour outright, so
        -- the static colour must not stomp it. formatKey carries the mode + its scale's
        -- stops, so a change moves the duration spec identity and re-binds both the
        -- formatter and the curve from ApplyStyle (it is not in rowStructSig).
        if colorSpec then dur.color = nil end
        dur.colorCurve, dur.colorProperty = (colorSpec and colorSpec.curve), (colorSpec and colorSpec.property)
        dur.formatKey = durFormat .. DF:GetDurationColorSig(colorMode) .. (hideAboveT and (":H" .. tostring(hideAboveT)) or "")
        -- Hide duration text on permanent auras (Wave 4, default ON): zeroText = ""
        -- flows to the native binding's zeroDurationText — Blizzard renders NO text
        -- on zero-duration/unconfigured durations. Absent key (pre-migration db)
        -- = ON; explicit false = the pre-Wave-4 spec shape (no zeroText at all).
        -- Re-binds from ApplyStyle on a spec-identity change; not in rowStructSig.
        if g("DurationHideOnPermanent") ~= false then dur.zeroText = "" end
        -- Duration-text update rate (Wave 5a, account-wide): nil at the NORMAL
        -- default (key absent -> the binding keeps Blizzard's default cadence,
        -- byte-identical to the pre-setting spec). Re-binds from ApplyStyle, not rowStructSig.
        dur.updateInterval = DF:GetAuraDurationUpdateInterval()
    end

    -- Buff rows get native spell-ID exclude maps (AD-dedup + missing-buff hide below).
    -- Debuff rows get NO spell-ID filters — harmful spell-ID maps are inert on
    -- friendly frames (the assist/attack gate).
    local candidateFilters
    if prefix == "buff" then
        -- ("Only My Buffs" needs no candidate filter here. The PLAYER token it rides can fail
        -- open, and the second lock -- isFromPlayerOrPlayerPet -- is applied for EVERY consumer
        -- at the one place a record's filter string and candidate filters meet:
        -- recordCandidateFilters in Frames/AuraContainer.lua. A copy here would be two
        -- mechanisms doing one job.)
        -- Native max-TOTAL-duration filter (candidateFilters.maxDuration, seconds).
        -- Blizzard-side semantics: auras with duration > max OR duration == 0 are
        -- filtered — i.e. permanent auras are IMPLICITLY always hidden while this
        -- is on (documented in the GUI tooltip). Tuning: re-applied in place
        -- (SetAuraGroupCandidateFilters is a live mutator — rides the tuning sig).
        if db.buffMaxDurationEnabled and (db.buffMaxDurationMinutes or 0) > 0 then
            candidateFilters = candidateFilters or {}
            candidateFilters.maxDuration = (db.buffMaxDurationMinutes or 0) * 60
        elseif db.buffHidePermanent then
            -- Hide Permanent Auras alone: a max-FINITE cap. maxDuration rejects
            -- duration == 0 and no finite duration exceeds 2^31-1, so this hides
            -- ONLY permanents. Skipped when Hide Long Buffs already set a finite
            -- cap above — that cap rejects permanents by itself. Same tuning ride.
            candidateFilters = candidateFilters or {}
            candidateFilters.maxDuration = 2147483647
        end
        -- Missing Buff "Hide From Buff Bar": union every raid-buff ID (all ranks/
        -- variants) into the exclude map. Legacy did this with an icon-texture match
        -- in the scan, OUT of combat only (reads); the native filter holds in combat
        -- too — a strict upgrade. Tuning (rides excludeSig in the row tuning signature).
        -- ☠ GATED ON THE MISSING BUFF ICON BEING ON. The hide only makes sense when the
        -- icon is where those buffs appear instead. Unit frames inherit
        -- missingBuffHideFromBar = true from the party defaults but switch the icon off
        -- and have no Missing Buffs page, so ungated it hid every raid buff (Fortitude,
        -- Arcane Intellect...) from their buff bar even with All Buffs on, with no way
        -- to undo it. Same on group frames with the icon off: the toggle greys out.
        if db.missingBuffHideFromBar and db.missingBuffIconEnabled and DF.RaidBuffs then
            candidateFilters = candidateFilters or {}
            local map = candidateFilters.excludeSpellIDs or {}
            candidateFilters.excludeSpellIDs = map
            for i = 1, #DF.RaidBuffs do
                local info = DF.RaidBuffs[i]
                -- Forever's extras (Spirit, Thorns, Salvation, blessings) leave the bar
                -- only while their own check is on: an untracked buff stays visible.
                if not info.opt or db[info[2]] then
                    local ids = info[1]
                    if type(ids) == "table" then
                        for j = 1, #ids do map[ids[j]] = true end
                    else
                        map[ids] = true
                    end
                end
            end
        end
        -- Aura Designer dedup (derived, read-free). When the legacy "Hide Duplicate Buffs"
        -- toggle is on AND the native factory owns AD for this frame, hide every aura
        -- tracked by ANY Aura Designer indicator from the buff bar so it doesn't render
        -- twice. The set is RECOMPUTED from the AD config every time the row rebuilds
        -- (GetADTrackedSpellIDs) — no stored write, no refcount — so it is
        -- automatically correct across indicator add/remove, aura delete, profile
        -- switch and spec change. UNIONED into (never replacing) the exclude
        -- map above, and folded into the row tuning signature via excludeSig, so a
        -- change in the tracked set re-applies the buff row's candidate filters in
        -- place (see rowTuningSig / ApplyTuning).
        -- My Buffs ids (shown only for YOUR casts) come back separately and are applied
        -- at the end of this block, to the PLAYER half only.
        local adMineOnly
        if db.buffDeduplicateDefensives and opts.frame and DF.GetADTrackedSpellIDs then
            local adIDs, mineOnly = DF:GetADTrackedSpellIDs(opts.frame, db)
            adMineOnly = mineOnly
            if adIDs then
                candidateFilters = candidateFilters or {}
                local map = candidateFilters.excludeSpellIDs or {}
                candidateFilters.excludeSpellIDs = map
                for id in pairs(adIDs) do map[id] = true end
            end
        end
        -- Defensive Bar dedup, HALF TWO — the EXACT case. The defensive row runs
        -- the SAME FilterRegistry resolution (DriveDefensiveFactory), so in
        -- include-mode its contents already ARE a spell-ID map: union it and the
        -- two bars agree exactly, with no category approximation. HALF ONE (the
        -- "all" fallback, negated category) is in BuildDirectBuffFilters.
        --
        -- Exclude-mode is deliberately uncovered: the bar then shows "everything
        -- helpful EXCEPT this map", an unbounded set with no expressible
        -- complement here. Approximating it with !BIG_DEFENSIVE would hide the
        -- whole Blizzard category from the buff bar while the defensive bar was
        -- only showing part of it — buffs would vanish from both.
        --
        -- Gated on the bar being ON for the same reason.
        if db.buffDeduplicateDefensives and db.defensiveIconEnabled and DF.FilterRegistry then
            local dres = DF.FilterRegistry:ResolveSelection(db.defensiveFilterSelection, false)
            if dres.kind == "include" and dres.map then
                candidateFilters = candidateFilters or {}
                local map = candidateFilters.excludeSpellIDs or {}
                candidateFilters.excludeSpellIDs = map
                for id in pairs(dres.map) do map[id] = true end
            end
        end
        -- FILTER REGISTRY: fold the category selection into this group's spec.
        -- include-mode (categories selected) subtracts the exclude union above so
        -- AD-dedup / missing-buff still win inside one map; exclude-mode
        -- (Uncategorised on) unions the known-but-unselected set into it. "all"
        -- (Show All / empty selection) leaves the exclude union untouched — the
        -- pre-registry behavior, byte-for-byte.
        local res = DF.FilterRegistry:ResolveSelection(db.buffFilterSelection, db.directBuffShowAll)
        if res.kind == "include" and UseForeverRaidBuffFallback(db) then
            -- Forever, nothing to include: the RAID token in the filter string
            -- (BuildDirectBuffFilters) does the choosing; an empty include map
            -- here would hide every buff.
        elseif res.kind == "include" then
            local inc = {}
            local excl = candidateFilters and candidateFilters.excludeSpellIDs
            for id in pairs(res.map) do
                if not (excl and excl[id]) then inc[id] = true end
            end
            candidateFilters = candidateFilters or {}
            candidateFilters.includeSpellIDs = inc
            candidateFilters.excludeSpellIDs = nil  -- redundant after subtraction
        elseif res.kind == "exclude" then
            candidateFilters = candidateFilters or {}
            local excl = candidateFilters.excludeSpellIDs or {}
            for id in pairs(res.map) do excl[id] = true end
            candidateFilters.excludeSpellIDs = excl
        end

        -- My Buffs ids hide only your own casts -- see SplitBuffRowForOwnCasts.
        if adMineOnly then
            filter, candidateFilters = SplitBuffRowForOwnCasts(filter, candidateFilters, adMineOnly)
        end
        -- Purgeable buffs lead the row, ringed (SplitBuffRowForPurge): only a frame
        -- whose hook answers (opts.purge true / false; nil = the plain row).
        if opts.purge ~= nil then
            filter = SplitBuffRowForPurge(filter, opts.purge, db)
        end
    end

    -- Native sort: the legacy Sort Order dropdown (directBuffSortOrder) mapped onto
    -- AuraContainerSortMethod member NAMES, refined by the Wave-2 checkboxes.
    -- Mine First picks the composite comparators (Expiration/Name = own auras
    -- first, then the dimension); off keeps the *Only pure single-dimension
    -- sorts (the pre-Wave-2 behaviour, byte-identical with both boxes off).
    -- DEFAULT ignores Mine First (Blizzard's slot order is already mine-first;
    -- the GUI greys the box) and passes nothing — unless Reverse is on, which
    -- needs an explicit method ("Default") to hang the direction on. Reverse
    -- maps to sort.direction = "Reverse"; omitted = the engine's "Normal".
    -- The backend resolves member names against the securecopy'd global enums.
    local sort
    if prefix == "buff" then
        sort = DF:BuildAuraSort(db.directBuffSortOrder, db.directBuffSortMineFirst, db.directBuffSortReverse)
    elseif prefix == "debuff" then
        sort = DF:BuildAuraSort(db.directDebuffSortOrder, db.directDebuffSortMineFirst, db.directDebuffSortReverse)
    end

    -- Debuff rows: NATIVE dispel border when Color-by-Dispel-Type is on. The colour is
    -- applied PRIVATE-side (the dispel type is secret) — the slot bind in
    -- Frames/AuraContainer.lua passes customDispelColorMap + customDispelColorCurve built
    -- from the shared account palette (DF.db.dispelColors, Colors page) for the "Color"
    -- style, so DF's per-type colours ARE expressible; clients without the curve API fall
    -- back to the map, and Atlas keeps Blizzard's palette. Shows only on
    -- dispellable debuffs; the static DF.Border below renders always, so
    -- non-dispellable keeps the base border.
    -- The spec also hosts the NATIVE dispel-type SYMBOL (colourblind letter,
    -- SetDispelTypeText) — DECOUPLED from the colour ring so either ships alone. Both
    -- are engine-written (zero aura reads); the symbol carries our own letter map, so
    -- it does not depend on the colorblindMode CVar.
    local dispel
    if prefix == "debuff" then
        -- ☠ THE COLOUR RING IS A BORDER, SO IT OBEYS THE BORDER TOGGLE. This read the
        -- by-type flag on its own, so a user with Show Border OFF still got a coloured
        -- ring on every dispellable debuff — green on poison, brown on bleed — with no
        -- visible setting to turn it off, because the by-type checkbox lives INSIDE the
        -- Border section and is out of reach while that section is off. The only escape
        -- was to re-enable the border, untick by-type, and disable the border again
        -- (undëe, live 5.3.1).
        -- ⚠ THE SYMBOL IS DELIBERATELY NOT GATED. The colourblind dispel letter is text,
        -- not border art, and shipped decoupled on purpose — someone running without
        -- borders should still get it. Only the RING answers to debuffShowBorder.
        local colorByType = db.debuffBorderColorByType and db.debuffShowBorder ~= false
        local showSymbol = db.debuffDispelSymbolEnabled == true
        if colorByType or showSymbol then
            dispel = { showWhenHarmful = true }
            if colorByType then
                -- thickness: match the icon's own DF border so the dispel ring reads as
                -- "the border took the dispel colour" (flat square line at the same
                -- weight; inset 0 lands exactly on it, negative insets halo outward).
                local ringSize = db.debuffBorderSize or 2
                if db.pixelPerfect and DF.PixelPerfect then ringSize = DF:PixelPerfect(ringSize) end
                dispel.nativeBorder = true
                dispel.style = "Color"
                -- Setting is outward-positive (same as the icon Border Inset); the
                -- ring renderer is inward-positive, hence the flip.
                dispel.inset = 0 - (tonumber(db.debuffDispelRingInset) or 0)
                dispel.thickness = ringSize
            end
            if showSymbol then
                dispel.nativeSymbol = true
                -- Symbol styling is a shared TextStyle spec (the FontString is OURS;
                -- the engine only writes its text) — restyles in place via ApplyStyle.
                dispel.symbol = DF.TextStyle:BuildSpec(db, "debuffDispelSymbol", {
                    baseSize = 10, defaultAnchor = "CENTER", boxW = iconSize, boxH = iconSize,
                })
            end
        end
    end

    return {
        sort     = sort,
        unit     = opts.unit,
        mode     = "row",
        filter   = filter,
        max      = g("Max") or 5,
        -- ☠ EXPLICIT 32, not ApplyZOrder's `or 40` default. The buff/debuff rows and the
        -- AURA DESIGNER indicators were both landing on 40 — identical anchor, container
        -- and button levels — so which drew on top was decided by creation order, i.e. by
        -- nothing. An AD indicator placed over the aura row is meant to annotate it and
        -- must win; at equal levels it sometimes did not.
        -- 32 puts the rows in their own band: above the status icons at 30 (single frames,
        -- no children of their own) and clear below the AD band at 40. The rows have no
        -- user-facing level slider, so this moves nothing a user configured — which is why
        -- the fix goes here rather than shifting the AD default and forcing a migration.
        -- Span: 32..39 (container +1, button +2, border +4, holders +3..+7).
        frameLevelOffset = 32,
        -- Test-mode preview cap: the test panel's Buffs/Debuffs count sliders
        -- (hot-applied via Handle:SetTestMax from the test drive seam).
        testMax  = (prefix == "buff" and (db.testBuffCount or 2))
                or (prefix == "debuff" and (db.testDebuffCount or 2))
                or nil,
        -- Which window of the sample pool the preview draws (AuraContainer testPoolOffset);
        -- nil = the unit token's number, as before.
        testSeed = opts.testSeed,
        enabled  = true,
        candidateFilters = candidateFilters,
        -- Native hover tooltips: governed by the Tooltips page's per-row Enable.
        -- (The old Integrations "click-through" toggle also suppressed them, but
        -- that's gone on 12.1 — the container icons are always click-through by
        -- design — so tooltips key off the Tooltips page alone now.)
        tooltips = db["tooltip" .. (prefix == "debuff" and "Debuff" or "Buff") .. "Enabled"] ~= false,
        layout = {
            size     = g("Size") or 20,
            scale    = g("Scale") or 1,
            spacingX = g("PaddingX") or 2,
            spacingY = g("PaddingY") or 2,
            anchor   = g("Anchor") or "BOTTOMRIGHT",
            growth   = g("Growth") or "LEFT_UP",
            wrap     = g("Wrap") or 3,
            -- + the frame's extra row offset (opts.extraOffsetX/Y, see rowPlacement), in
            -- the frame's units, so it is turned into the row's scaled space here.
            offsetX  = (g("OffsetX") or 0) + (tonumber(opts.extraOffsetX) or 0) / rowScale,
            offsetY  = (g("OffsetY") or 0) + (tonumber(opts.extraOffsetY) or 0) / rowScale,
            -- The row's own corner on the anchor (nil = the anchor; see rowPlacement).
            rowPoint = opts.rowPoint,
        },
        style = {
            icon   = { show = true, zoom = true, inset = 0 },
            border = g("ShowBorder") and { db = db, prefix = prefix } or nil,
            cooldown = { show = not g("HideSwipe"), reverse = true, edge = false, numbers = false },
            duration = dur,
            dispel   = dispel,
            -- Tooltip placement + combat-hide (Tooltips page): live mixin state,
            -- restyles in place — deliberately in NEITHER row sig.
            tooltip  = buildTooltipSpec(db, (prefix == "debuff") and "Debuff" or "Buff"),
            -- Duration bar strip (nil when disabled — byte-neutral). Presence +
            -- geometry are structural (rowStructSig's s.bar entry, Wave 3.1);
            -- texture/colours restyle in place.
            bar      = DF:BuildDurationBarSpec(db, prefix .. "DurationBar"),
            -- Pandemic cue (PTR 8): the game's own refresh window, rendered on each
            -- button by AddPandemicRegion. Keys are prefixed (buffPandemic*) because the
            -- row's settings live in the FLAT profile table, unlike the Aura Designer's
            -- per-indicator records — the engine owns that split so neither surface knows
            -- the other's key shape. Presence + mode + flash are structural
            -- (rowStructSig); everything else rides the unconditional ApplyStyle below.
            --
            -- ☠ BUFF ROW ONLY, deliberately. The debuff row shows harmful auras on a
            -- FRIENDLY unit — things cast on your party by something else. You cannot
            -- refresh those, so they have no refresh window and GetRefreshExtendedDuration
            -- returns nil for every one of them. A Pandemic section on Debuffs would be a
            -- panel of live controls wired to a cue that can never light: the
            -- silent-capability-skip antipattern, with the impossibility coming from the
            -- game's rules rather than the client build. If DF ever
            -- grows an enemy-target DoT row, that surface is where this belongs.
            --
            -- ctx is DF.Border's build context: the unit for class/role colour sources,
            -- and iconMode so the border sizes like an icon ring rather than a frame edge.
            pandemic = (prefix == "buff") and DF.Pandemic
                and DF.Pandemic:BuildSpec(db, prefix, { unit = opts.unit, iconMode = true })
                or nil,
            -- Shared TextStyle spec (font/scale/outline/anchor/offsets/justify/colour).
            -- No formatter: forbidden on container rows (secret trap — see the
            -- stacks-formatter tombstone above). Native default = counts > 1.
            stacks = (function()
                local st = DF.TextStyle:BuildSpec(db, prefix .. "Stack", {
                    baseSize = 10, defaultAnchor = "BOTTOMRIGHT",
                    defaultOffsetX = 2, defaultOffsetY = -1,
                    boxW = iconSize, boxH = iconSize,
                })
                st.show = true
                return st
            end)(),
            -- CASTER NAME (12.1.5 SetCasterName). Same shared TextStyle shape as the
            -- stack count; the two extra fields are the ENGINE's own options, which it
            -- resolves from the aura's secret casterGUID — realm suffix and class
            -- colouring both happen Blizzard-side, so nothing here reads a caster.
            -- ⚠ Unlike stacks this is opt-in, so `show` is a real key rather than a
            -- hardcoded true. Anchored below the icon by default because it is the only
            -- aura text wide enough to collide with everything else on the button.
            casterName = (function()
                local ct = DF.TextStyle:BuildSpec(db, prefix .. "Caster", {
                    baseSize = 9, defaultAnchor = "BOTTOM",
                    defaultOffsetX = 0, defaultOffsetY = -12,
                    boxW = iconSize, boxH = iconSize,
                })
                ct.show       = db[prefix .. "CasterName"] and true or false
                ct.showRealm  = db[prefix .. "CasterRealm"] and true or false
                ct.classColor = db[prefix .. "CasterClassColor"] ~= false
                return ct
            end)(),
        },
    }
end

-- Canonical signature of one record's candidateFilters: boolean flags by name,
-- maxDuration, and sorted includeDispelTypes/excludeDispelTypes keys. Sorted
-- throughout so table-insertion order never moves the signature.
local function cfSig(cf)
    if not cf then return "" end
    local parts = {}
    for k, v in pairs(cf) do
        if type(v) == "boolean" then parts[#parts + 1] = k .. "=" .. tostring(v) end
    end
    table.sort(parts)
    if cf.maxDuration then parts[#parts + 1] = "max=" .. tostring(cf.maxDuration) end
    local function mapKeys(m)
        local keys = {}
        for k in pairs(m) do keys[#keys + 1] = tostring(k) end
        table.sort(keys)
        return table.concat(keys, ",")
    end
    if cf.includeDispelTypes then parts[#parts + 1] = "incDispel=" .. mapKeys(cf.includeDispelTypes) end
    if cf.excludeDispelTypes then parts[#parts + 1] = "excDispel=" .. mapKeys(cf.excludeDispelTypes) end
    if cf.excludeSpellIDs then parts[#parts + 1] = "excSpell=" .. mapKeys(cf.excludeSpellIDs) end
    return table.concat(parts, "&")
end

-- ☠ FILTER STRINGS ARE NOT STRUCTURAL. SetAuraGroupFilterString / SetAuraSlotFilterString
-- are live mutators that destroy nothing (proven in game with an A/B probe). What
-- AddAuraGroup really freezes is the record SET: the topology is add-only, so a record
-- appearing or disappearing needs a new container. Only the KEYS (and per-record style)
-- are structural; strings and candidateFilters are both live-tunable (filterTuningSig).
-- A record's per-button STYLE (important-debuff highlight). STRUCTURAL, not tuning:
-- it decides whether the group gets its own initializeFrame closure, whether the badge
-- regions exist at all, and the group's layout cell size — none of which ApplyStyle can
-- change in place. Serialized here so toggling the highlight actually rebuilds; without
-- this the setting writes to the DB and nothing on screen moves.
local function recStyleSig(s)
    if type(s) ~= "table" then return "" end
    local b = s.badge
    return "@" .. tostring(s.scale) .. (s.highlight and ("/hl=" .. tostring(s.highlight.prefix)) or "")
        .. "/" .. (b and (tostring(b.size) .. ","
        .. tostring(b.point) .. "," .. tostring(b.offsetX) .. "," .. tostring(b.offsetY) .. ","
        .. tostring(b.color and b.color.r) .. "," .. tostring(b.color and b.color.g) .. ","
        .. tostring(b.color and b.color.b) .. ","
        .. tostring(b.markColor and b.markColor.r) .. "," .. tostring(b.markColor and b.markColor.g) .. ","
        .. tostring(b.markColor and b.markColor.b)) or "-")
end

-- STRUCT half of a filter list: the KEY SET and the per-record style, NOT the filter
-- strings.
--
-- ☠ WHY THE KEY SET AND NOT THE STRING. AddAuraGroup/AddAuraSlot are
-- add-only — there is no remove — so a record APPEARING or DISAPPEARING genuinely needs
-- a new container. A record keeping its key while its filter string changes does not:
-- SetAuraGroup/SlotFilterString mutate that live and destroy nothing, and the engine
-- pushes it from applyGroupTuning. The string therefore moved to filterTuningSig.
-- Per-record style STAYS here: it is applied in initializeFrame, which a tuning pass
-- does not re-run (measured — a filter-string swap leaves initializeFrame counts flat).
--
-- Plain-string entries contribute "" rather than the string itself, so a bare
-- HELPFUL <-> HARMFUL swap is a tuning delta. The ";" separators still encode the
-- record COUNT, which is the part that has to stay structural.
local function filterStructSig(f)
    if type(f) ~= "table" then return "" end
    local parts = {}
    for i = 1, #f do
        local entry = f[i]
        if type(entry) == "table" then
            parts[i] = tostring(entry.key) .. recStyleSig(entry.style)
        else
            parts[i] = ""
        end
    end
    return table.concat(parts, ";")
end

-- TUNING half of a filter list: each record's FILTER STRING plus its candidateFilters
-- (boolean flags, maxDuration, dispel-type maps via cfSig; spell-ID maps via
-- include/excludeSig — records carry none today, but the serializer must not go blind
-- if they appear). Positional, so it stays aligned with filterStructSig's record order.
-- Grammar note: the four "&"-joined components stay disambiguable because the filter
-- string is "F:"-prefixed, cfSig parts always contain "=", includeSig is "I:"-prefixed,
-- and excludeSig is bare digits — any new token must keep its component recognisable
-- within that grammar.
-- See filterStructSig for why the filter string is safe here while the key set stays
-- structural.
local function filterTuningSig(f)
    if type(f) ~= "table" then return "" end
    local parts = {}
    for i = 1, #f do
        local entry = f[i]
        if type(entry) == "table" then
            local cf = entry.candidateFilters
            parts[i] = "F:" .. tostring(entry.filter)
                .. "&" .. cfSig(cf) .. "&" .. includeSig(cf) .. "&" .. excludeSig(cf)
        else
            parts[i] = "F:" .. tostring(entry)
        end
    end
    return table.concat(parts, ";")
end

-- Public split halves for the AD debuff-group containers (AuraDesigner/Factory.lua,
-- Wave 1) — the record shape is the same one the row folds into its own signatures,
-- so the groups reuse the exact serializers. Struct half = record KEYS + per-record
-- style (a selection edit that changes the record SET Rebuilds); tuning half = each
-- record's filter string + candidateFilters (applies in place via ApplyTuning).
function DF:DebuffFilterRecordsStructSig(records)
    return filterStructSig(records)
end

function DF:DebuffFilterRecordsTuningSig(records)
    return filterTuningSig(records)
end

-- Row signatures, SPLIT:
--   rowStructSig  — changes need a Rebuild (new container): the record KEY SET
--     (add-only topology — no RemoveAuraGroup) and per-record style, region-presence
--     toggles (ApplyStyle can't CREATE or REMOVE a region), tooltips and the native
--     dispel region. Duration format/zeroText/interval re-bind from ApplyStyle.
--   rowTuningSig  — changes with the struct sig stable apply IN PLACE via
--     h:ApplyTuning (OOC immediate, combat defers to regen): max, native sort,
--     every candidateFilters facet — config-wide include/exclude spell maps,
--     maxDuration, per-record flags/dispel maps — and each record's FILTER STRING.
--     That last one is what makes buff-row "Only Mine" (HELPFUL <-> HELPFUL|PLAYER)
--     and the dispel row's All/By-Me token swap free: same key, different string, no
--     container recreated.
-- Everything in neither sig is a plain in-place ApplyStyle (cosmetics).
-- Border animation on a row that opted in (config.adBorderAnim — the defensive row).
-- The effect is built once in the button's secure init and cannot be retuned on a live
-- button, so every animation key is STRUCTURAL: a change must hand over fresh buttons.
-- Empty when no animation is set, so rows without one keep their signature unchanged.
-- Same key set as the Aura Designer's rawBorderAnimStructTok.
local function rowBorderAnimTok(cfg)
    local b = cfg.adBorderAnim and cfg.style and cfg.style.border
    local d, p = b and b.db, b and b.prefix
    if not d or not p then return "" end
    p = p .. "BorderAnimation"
    local ty = d[p .. "Type"]
    if not ty or ty == "NONE" then return "" end
    local c = d[p .. "Color"]
    return "|an=" .. tostring(ty)
        .. "," .. tostring(d[p .. "Frequency"]) .. "," .. tostring(d[p .. "Particles"])
        .. "," .. tostring(d[p .. "Length"]) .. "," .. tostring(d[p .. "Thickness"])
        .. "," .. tostring(d[p .. "Scale"]) .. "," .. tostring(d[p .. "Inset"])
        .. "," .. tostring(d[p .. "OffsetX"]) .. "," .. tostring(d[p .. "OffsetY"])
        .. "," .. tostring(d[p .. "Mask"]) .. "," .. tostring(d[p .. "SidesAxis"])
        .. "," .. tostring(d[p .. "CornerLength"]) .. "," .. tostring(d[p .. "ProcStart"])
        .. "," .. tostring(d[p .. "BlendMode"])
        .. "," .. (type(c) == "table" and (tostring(c.r) .. "/" .. tostring(c.g) .. "/" .. tostring(c.b) .. "/" .. tostring(c.a)) or "-")
end

local function rowStructSig(cfg)
    local s = cfg.style
    return table.concat({
        filterStructSig(cfg.filter), tostring(cfg.tooltips),
        -- Duration text PRESENCE only. The region is create-once, so whether it exists
        -- stays structural.
        -- ☠ formatKey / zeroText / updateInterval are NOT structural: Blizzard's SetDurationText
        -- is reset-then-apply and explicitly re-callable (OnLoad_Intrinsic: "Retain the duration
        -- text binding across reconfiguration"), and bindNative re-binds on a spec-identity
        -- change from ApplyStyle on both handle kinds. A format edit is a restyle. formatKey
        -- folds in DF:GetAuraDurationUpdateInterval(), so keying the struct sig on it would let
        -- ONE account-wide setting recreate every container on every frame.
        tostring(s.duration ~= nil),
        -- No stacks formatter in the sig: bindNative deliberately passes {} to
        -- SetApplicationCount and never forwards a stacks formatter, because a Lua formatter
        -- running on a secret stack count throws inside the engine's dirty pass.
        tostring(s.border ~= nil), tostring(s.cooldown and s.cooldown.show ~= false),
        tostring(s.dispel ~= nil),          -- native dispel border (region is create-once -> Rebuild)
        -- Wave 5b: the dispel spec hosts TWO independent create-once regions (colour
        -- ring + colourblind symbol) — presence of EACH is structural on its own
        -- (ApplyStyle can't create/remove either; the symbol bind is also bind-once).
        tostring(s.dispel and s.dispel.nativeBorder), tostring(s.dispel and s.dispel.nativeSymbol),
        -- Duration bar: the region is create-once, so PRESENCE is structural. So is the
        -- fill<->strip flip, which changes which construction is built.
        -- ☠ position/height/gap were structural on the theory that the strip's layout
        -- reservation could not re-derive live. It already does, on the live path:
        -- ApplyStyle -> backend:applyLayout -> buildGroupLayout -> stripReservation ->
        -- SetAuraGroupLayout, with applyContainerLayout re-deriving the start-side inset
        -- from the same call (and _dfPadApplied existing precisely to clear a stale inset
        -- "if a live restyle flips the strip to the far side"). styleButton_regions
        -- re-anchors the strip every pass for the same reason. They are cosmetics.
        tostring(s.bar ~= nil), tostring(s.bar and tostring(s.bar.fill)),
        -- Pandemic: the holder frame, its contents (a DF.Border vs a tint texture), the
        -- AddPandemicRegion bind and the flash animation are ALL create-once, so mode and
        -- flash are structural. Read off the built spec rather than the db, so an
        -- unsupported client (no spec) sigs identically to the feature being off.
        tostring(s.pandemic and s.pandemic.mode),
        tostring(s.pandemic and s.pandemic.flash),
        -- ☠ CASTER NAME PRESENCE IS STRUCTURAL, and leaving it out is what made the
        -- setting look STUCK ON. The region is create-once and the fontstring is bound to
        -- the engine, which then owns its Text and Shown aspects and keeps writing to it.
        -- The SetShown sweep in styleButton_regions that would otherwise hide it is gated
        -- on `not slot.AddPandemicRegion` — i.e. PREVIEW SLOTS ONLY, because on a live
        -- button Blizzard owns visibility and removing a region is supposed to arrive as a
        -- Rebuild. With this absent from the signature no Rebuild ever fired, the old
        -- button kept its binding, and turning the setting off did nothing until /reload.
        -- ★ The general rule, already stated for pandemic above: any create-once region
        -- depends on "off = never created", and that is only true if its presence moves
        -- THIS signature.
        -- ⚠ Only PRESENCE. showRealm and classColor are engine OPTIONS carried by the
        -- bind, and SetCasterName replaces its display element rather than appending, so
        -- bindNative re-binds them in place on a restyle — they are cosmetics and must NOT
        -- be hashed here, or every toggle of them would hand over fresh buttons.
        tostring(s.casterName and s.casterName.show or false),
    }, "|") .. rowBorderAnimTok(cfg)
end

local function rowTuningSig(cfg)
    local cf = cfg.candidateFilters
    return table.concat({
        tostring(cfg.max),
        tostring(cfg.sort and cfg.sort.method),      -- live: SetAuraGroupSortMethod
        tostring(cfg.sort and cfg.sort.direction),
        includeSig(cf), excludeSig(cf), cfSig(cf),   -- config-wide candidateFilters (cfSig carries maxDuration)
        filterTuningSig(cfg.filter),                 -- per-record candidateFilters (debuff row)
    }, "|")
end

-- ☠ CONFIRM THE RETARGET ACTUALLY RE-PARSED, AND SAY SO WHEN IT DID NOT.
-- NativeBackend:setUnit does a partition bounce out of combat, which is SUPPOSED to
-- make the container drop the previous occupant's parse, and does not always land (a
-- shaman's own Earth Shield stayed on a frame after "party3 -> party2", out of combat).
-- A buff nobody re-casts generates no UNIT_AURA on the new unit, so a missed re-parse has
-- nothing to correct it and the icon sits there until a reload.
--
-- Handle:Refresh is the addon-callable re-parse and it RETURNS whether a genuine one
-- happened, so this is a fix and an instrument at once: it forces the parse, and a "did NOT
-- happen" line is the bounce having failed rather than an unexplained icon.
-- The drives call this out of combat only; in combat the bounce is unavailable and the
-- post-combat heal re-parses everything after regen.
-- ⚠ Cheap: the drives call this only on an ACTUAL unit change, never per pass.
-- ⚠ Handle:Refresh never throws (it pcalls internally) and answers false BOTH for a
-- failed bounce and for a backend that simply has not attached yet — a deferred
-- backend has nothing to re-parse and will parse fresh when it attaches, so warning
-- there would be a false alarm. The warn is gated on the backend being present: only
-- then is "false" a re-parse that should have happened and did not.
local function confirmRetarget(h, label, unit)
    if not (h and h.Refresh) then return end
    -- ★ CONFIRM THE BINDING, NOT JUST THE PARSE. This only ever checked whether a
    -- re-parse ran, which says nothing about WHICH UNIT it parsed. The container's
    -- GetUnit returns a plain readable string (AuraContainerSharedMixin.unitToken), so
    -- the one question that matters — is this row actually pointed at the player whose
    -- frame it sits on — is answerable, and was simply never asked.
    -- ⚠ Reported shape: a row or indicator showing a THIRD player's aura after roster
    -- churn, healed only by /reload. A mismatch here names it outright instead of
    -- leaving it to look like a filter fault.
    local c = h.backend and h.backend.container
    if c and c.GetUnit then
        local okU, bound = pcall(c.GetUnit, c)
        if okU and type(bound) == "string" and unit and bound ~= unit then
            if DF:DebugActive("AURAROW") then
                DF:DebugWarn("AURAROW", "%s: retarget MISMATCH - asked for %s, container is"
                    .. " bound to %s; this row is showing %s's auras",
                    label, tostring(unit), tostring(bound), tostring(bound))
            end
        end
    end
    local reparsed = h:Refresh()
    if reparsed then
        if DF:DebugActive("AURAROW") then
            DF:Debug("AURAROW", "%s: retarget re-parsed on %s", label, tostring(unit))
        end
    elseif h.backend then
        if DF:DebugActive("AURAROW") then
            DF:DebugWarn("AURAROW", "%s: retarget re-parse did NOT happen on %s - the row may "
                .. "still be showing the previous occupant", label, tostring(unit))
        end
    else
        if DF:DebugActive("AURAROW") then
            DF:Debug("AURAROW", "%s: retarget re-parse deferred on %s (backend not attached yet)",
                label, tostring(unit))
        end
    end
end

-- ★ A FRAME'S OWN ROW PLACEMENT (optional). A frame may carry
--     frame.dfAuraRowPlacement = function(frame, db, prefix, anchor, growth)
--                                -> dx, dy [, rowPoint]
-- dx/dy, in the frame's own units, are added to that row's configured offset (for a
-- frame that draws something of its own where a row would sit); rowPoint is the
-- row's own corner placed on the anchor (layout.rowPoint, AuraContainer
-- resolveGrowthLayout), for a frame whose rows hang outside it. Party, raid and
-- pinned frames never set it, so for them this is 0, 0, nil and their rows are
-- exactly as configured.
-- The answer can move without anything the row drives watch (DF.auraLayoutVersion), so
-- a drive that sees it move re-applies that row's layout as if the version had bumped.
local function rowPlacement(frame, db, prefix)
    local fn = frame and frame.dfAuraRowPlacement
    if type(fn) ~= "function" then return 0, 0, nil end
    local ok, dx, dy, point = pcall(fn, frame, db, prefix,
        db[prefix .. "Anchor"] or "BOTTOMRIGHT", db[prefix .. "Growth"] or "LEFT_UP")
    if not ok then return 0, 0, nil end
    return tonumber(dx) or 0, tonumber(dy) or 0, (type(point) == "string") and point or nil
end

-- ★ A FRAME'S PURGEABLE-BUFF SPLIT (optional). A frame may carry
--     frame.dfBuffPurgeable = function(frame, db) -> nil | true | false
-- nil: the plain row (party, raid and pinned frames never set it); true: the unit is
-- hostile, purgeable buffs lead the row and are ringed; false: the split is kept but
-- held dark (a friendly unit). See SplitBuffRowForPurge. Asked on every drive (a
-- target change re-drives the row), so a hostile <-> friendly flip re-applies the row.
local function rowPurge(frame, db)
    local fn = frame and frame.dfBuffPurgeable
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, frame, db)
    if not ok or v == nil then return nil end
    return v and true or false
end

-- ============================================================
-- PURGEABLE SPLIT: KEEP THE ROW'S MAX (Max buffs in all, not Max per group)
-- Blizzard caps each group, not the row (Handle:SetGroupMaxOverrides), so the split
-- row shares Max between its groups in display order: each group may use what the
-- groups before it left, and each but the last uses up as many as the unit has for
-- its filter. The single split: purgeable = Max, rest = Max - purgeable count. The
-- own-cast split (mine / others): the purgeable groups first, then the rest groups,
-- in that order, out of one budget.
--
-- THE COUNT, without reading an aura: C_UnitAuras.GetAuraSlots(unit, filter, cap)
-- returns a continuation token and then one slot per matching aura, so the NUMBER of
-- returns is a plain count however secret the slots are. Nothing it returns is read.
-- ⚠ It knows the filter STRING only, not a group's candidate filters (spell-ID maps,
-- Hide Long Buffs): a group with those can count high, and the row then shows FEWER
-- than Max -- never more.
-- No answer (no API, an error, no unit access): nil -> every group back to Max, the
-- uncapped row, and one warning per session. Never an error.
-- ============================================================
local function countRet(ok, _token, ...)
    if not ok then return nil end
    return select("#", ...)
end

function DF:CountAuraSlots(unit, filter, cap)
    local api = C_UnitAuras and C_UnitAuras.GetAuraSlots
    if type(api) ~= "function" or not unit or type(filter) ~= "string" then return nil end
    local n = countRet(pcall(api, unit, filter, cap))
    if type(n) ~= "number" then return nil end
    if cap and n > cap then n = cap end
    return n
end

local warnedPurgeCount = false
function DF:BuffPurgeCaps(records, unit, max, countFn)
    countFn = countFn or function(u, f, c) return DF:CountAuraSlots(u, f, c) end
    max = tonumber(max)
    if type(records) ~= "table" or #records == 0 or not max then return nil end
    local remaining, caps = max, {}
    for i, r in ipairs(records) do
        if type(r) ~= "table" or r.key == nil or type(r.filter) ~= "string" then return nil end
        caps[r.key] = remaining
        if i < #records and remaining > 0 then
            local n = countFn(unit, r.filter, remaining)
            if type(n) ~= "number" then
                if not warnedPurgeCount then
                    warnedPurgeCount = true
                    DF:DebugWarn("AURAROW", "purgeable split: no aura count for %s (%s); the row is uncapped",
                        tostring(unit), tostring(r.filter))
                end
                return nil
            end
            if n > remaining then n = remaining end
            if n < 0 then n = 0 end
            remaining = remaining - n
        end
    end
    return caps
end

-- Drive the factory buff row for one frame. Creates the container lazily, hides the legacy
-- icons (no double row), keeps it on the frame's unit, and applies setting changes. The
-- container self-updates from UNIT_AURA, so there is no per-tick render here.
function DF:DriveBuffFactory(frame, db)
    local h = frame.buffFactory
    local extraX, extraY, rowPoint = rowPlacement(frame, db, "buff")
    local purge = rowPurge(frame, db)
    if not h then
        h = DF.AuraContainer:Create(frame, DF:BuildAuraRowConfig(db, "buff", {
            unit = frame.unit,
            frame = frame,   -- for the derived Aura Designer buff-bar dedup union
            filterList = BuildDirectBuffFilters(db),
            testSeed = frame.dfTestAuraSeed,
            extraOffsetX = extraX, extraOffsetY = extraY, rowPoint = rowPoint,
            purge = purge,
        }))
        frame.buffFactory = h
        frame.dfBuffFactoryVersion = DF.auraLayoutVersion or 0
        frame.dfBuffRowExtraX, frame.dfBuffRowExtraY, frame.dfBuffRowPoint = extraX, extraY, rowPoint
        frame.dfBuffRowPurge = purge
        if h then
            frame.buffFactoryStructSig = rowStructSig(h.config)
            frame.buffFactoryTuningSig = rowTuningSig(h.config)
        end
    end

    if not h then return end

    -- Row-level opacity (legacy per-icon buffAlpha; container-frame children multiply it).
    -- BUILD-ONCE-LEAVE-IT: the standing container's frame tree is written ONLY on actual
    -- change, never per-event — the combat-proven DF_AuraLab pattern builds once and lets
    -- Blizzard drive; DriveBuffFactory runs per UNIT_AURA/range tick, so unconditional
    -- writes here would re-touch the live tree many times a second in combat.
    local rowAlpha = db.buffAlpha or 1
    if frame.dfBuffFactoryAlpha ~= rowAlpha then
        frame.dfBuffFactoryAlpha = rowAlpha
        h:GetFrame():SetAlpha(rowAlpha)
    end

    -- Keep the container on the frame's current unit; Handle:SetUnit applies in combat too.
    if h:GetUnit() ~= frame.unit then
        if DF:DebugActive("AURAROW") then
            DF:Debug("AURAROW", "buff: retarget %s -> %s%s",
                tostring(h:GetUnit()), tostring(frame.unit),
                InCombatLockdown() and " (in combat)" or "")
        end
        h:SetUnit(frame.unit)
        confirmRetarget(h, "buff", frame.unit)
    end
    -- Shown once, through SetIntentShown so the intent is recorded on the handle (the
    -- identity-gate sweep restores recorded intent); no per-event SetShown churn.
    if not frame.dfBuffFactoryShown then
        frame.dfBuffFactoryShown = true
        h:SetIntentShown(true)
    end

    -- Apply setting changes only when the layout version actually bumped -- in combat too:
    -- rebuilds and tuning are legal there, and the engine holds a restyle back by itself
    -- while auras are secret (AuraContainer.AurasRestricted).
    local ver = DF.auraLayoutVersion or 0
    -- A frame's row placement that moved (rowPlacement) counts as a bump for this row.
    local extraMoved = frame.dfAuraRowPlacement ~= nil
        and (frame.dfBuffRowExtraX ~= extraX or frame.dfBuffRowExtraY ~= extraY
             or frame.dfBuffRowPoint ~= rowPoint)
    -- ...and so does a purgeable split that moved (on / off, hostile / friendly).
    local purgeMoved = frame.dfBuffPurgeable ~= nil and frame.dfBuffRowPurge ~= purge
    if frame.dfBuffFactoryVersion ~= ver or extraMoved or purgeMoved then
        frame.dfBuffFactoryVersion = ver
        frame.dfBuffRowExtraX, frame.dfBuffRowExtraY, frame.dfBuffRowPoint = extraX, extraY, rowPoint
        frame.dfBuffRowPurge = purge
        local cfg = DF:BuildAuraRowConfig(db, "buff", {
            unit = frame.unit,
            frame = frame,   -- for the derived Aura Designer buff-bar dedup union
            filterList = BuildDirectBuffFilters(db),
            testSeed = frame.dfTestAuraSeed,
            extraOffsetX = extraX, extraOffsetY = extraY, rowPoint = rowPoint,
            purge = purge,
        })
        -- Re-apply the z-order via the engine (buff rows sit at +32, not ApplyZOrder's 40). Frame Level
        -- is deliberately NOT in the sig, so a level-only change never reaches _build.
        h:ApplyZOrder(cfg)
        local structSig, tuningSig = rowStructSig(cfg), rowTuningSig(cfg)
        if frame.buffFactoryStructSig ~= structSig then
            -- "I changed a setting and nothing happened" is always answered by WHICH
            -- SIG MOVED. Both are already computed, and this only runs when the
            -- layout version bumped, so it is free at steady state.
            if DF:DebugActive("AURAROW") then
                DF:Debug("AURAROW", "buff: REBUILD - struct sig %s -> %s",
                    tostring(frame.buffFactoryStructSig), tostring(structSig))
            end
            local prevStruct, prevTuning = frame.buffFactoryStructSig, frame.buffFactoryTuningSig
            frame.buffFactoryStructSig = structSig
            frame.buffFactoryTuningSig = tuningSig
            -- structSig doubles as the container PARKING key: its definition is exactly
            -- "changing this needs a new container", which is precisely the condition
            -- for safely re-adopting a parked one. A/B/A (profile swap, preset toggle,
            -- AutoProfiles zone transition) reuses instead of stranding.
            -- ☠ SIGS RESTORED ON ERROR. An error mid-rebuild (e.g. a forbidden write during PvP
            -- prep) must not leave the NEW sig recorded against an OLD container, or every later
            -- drive compares equal and takes the no-op branch for the whole session. A restored
            -- sig makes the next drive simply retry.
            local okRB, errRB = pcall(h.Rebuild, h, cfg, structSig)   -- structural (filter set/regions/tooltips) — discrete, leak-safe
            if not okRB then
                frame.buffFactoryStructSig, frame.buffFactoryTuningSig = prevStruct, prevTuning
                if DF:DebugActive("AURAROW") then
                    DF:DebugWarn("AURAROW", "buff: rebuild failed (sig restored for retry): %s", tostring(errRB))
                end
            end
        else
            if frame.buffFactoryTuningSig ~= tuningSig then
                if DF:DebugActive("AURAROW") then
                    DF:Debug("AURAROW", "buff: TUNING - tuning sig %s -> %s (struct unchanged)",
                        tostring(frame.buffFactoryTuningSig), tostring(tuningSig))
                end
                frame.buffFactoryTuningSig = tuningSig
                -- Per-record filter STRINGS and candidateFilters both ride cfg.filter;
                -- the struct sig pins every record's KEY, so the fresh list is
                -- group-identical and applyGroupTuning re-derives both from it (keys
                -- line up with the declared groups). This is what makes "Only Mine"
                -- (HELPFUL <-> HELPFUL|PLAYER) a tune rather than a rebuild.
                h.config.filter = cfg.filter
                h:ApplyTuning(cfg)              -- max/sort/candidateFilters — in place, no leak
            end
            h:ApplyStyle(cfg.style, cfg.layout) -- cosmetics — in place, no leak
        end
    end

    -- The purgeable split keeps the row at Max in all (DF:BuffPurgeCaps), re-counted on
    -- every drive (UNIT_AURA, a target change). Friendly, off, or a preview (no real
    -- unit to count): no caps, every group at Max.
    if frame.dfBuffPurgeable ~= nil and h.SetGroupMaxOverrides then
        local caps
        if purge == true and not DF:FrameInTestScope(frame, "any") then
            caps = DF:BuffPurgeCaps(h.config and h.config.filter, frame.unit, h.config and h.config.max)
        end
        h:SetGroupMaxOverrides(caps)
    end
end

-- ============================================================
-- DEBUFF FACTORY BRIDGE (P3) — mirror of the buff bridge with debuff keys.
-- Filter list = the native direct-debuff filters; dispel colouring binds through
-- AddDispelTypeTexture in the Color style, carrying customDispelColorMap — so custom per-type colours ARE
-- expressible and the account-wide Colors-page palette drives this row. Debuff rows
-- get NO spell-ID candidate filters: harmful spell-ID maps do nothing on friendly
-- frames (Meorawr gate).
-- ============================================================

-- Render gate (excludes test mode, which paints legacy icons directly).
function DF:UseFactoryForDebuffs(frame, db)
    return DF.AuraContainer and DF.AuraContainer.IsSupported()
        and not DF:FrameInTestScope(frame, "any")
        and not DF:MemTestDisabled("enableAuras")
end

-- GUI-facing predicate (does NOT exclude test mode — see FactoryOwnsBuffRow).
function DF:FactoryOwnsDebuffRow(db)
    return (DF.AuraContainer and DF.AuraContainer.IsSupported()) or false
end

-- Drive the factory debuff row for one frame. Structure identical to DriveBuffFactory
-- (see its comments for the build-once / combat-defer / version-gate reasoning).
--
-- Row-claim dedup (C1): the filter records are built with the Aura Designer's
-- claimed-category set (DF:GetClaimedDebuffCategories — nil when AD is off /
-- doesn't own AD / has no debuff groups), so categories an enabled AD debuff
-- group displays are dropped from the row. Claims fold into the row signature
-- for free — they change the RECORDS, and filterStructSig serializes the records
-- — so a claim/unclaim (which rides an auraLayoutVersion bump from the AD GUI's
-- structural refresh) re-enters the version gate below and rebuilds.
--
-- EMPTY-LIST PARK: claims can empty a non-empty selection (every selected
-- category claimed). normalizeFilters maps an EMPTY filter list back to
-- "HELPFUL" (show all), so an emptied row must never reach the container —
-- park instead: hide the plain anchor frame (combat-safe, no backend op) and
-- stamp dfDebuffFactoryEmptyVer so steady-state drives return without
-- rebuilding records. The next version bump re-evaluates the claims.
-- Merge the debuff blacklist (db.debuffBlacklist) into the debuff row's filter
-- records as excludeSpellIDs. ROW-ONLY (never the AD debuff-group facade). A nil
-- filterList (show-all) becomes one HARMFUL record carrying just the exclude; an
-- empty array (fully claimed) is left parked. Called in DriveDebuffFactory BEFORE
-- the row signature is taken, so a blacklist toggle moves cfSig and re-tunes the
-- row (cfSig now serializes excludeSpellIDs). No-op when nothing is blacklisted.
local function applyDebuffBlacklist(filterList, db)
    local blMap = DF.AuraBlacklist and DF.AuraBlacklist.BuildExcludeMap
        and DF.AuraBlacklist.BuildExcludeMap(db.debuffBlacklist)
    if not blMap then return filterList end
    if filterList == nil then
        return { { filter = "HARMFUL", key = "bl", candidateFilters = { excludeSpellIDs = blMap } } }
    end
    if #filterList == 0 then return filterList end   -- fully claimed: nothing to exclude from
    for i = 1, #filterList do
        local rec = filterList[i]
        local cf = rec.candidateFilters or {}
        cf.excludeSpellIDs = blMap
        rec.candidateFilters = cf
    end
    return filterList
end

function DF:DriveDebuffFactory(frame, db)
    local ver = DF.auraLayoutVersion or 0
    -- ☠ SELF-NESS IS PART OF THE PLAN AND MOVES WITHOUT THE VERSION: a Dwarf's own frame
    -- counts bleeds as By Me (Stoneform), and roster churn reassigns a frame to or from
    -- the player with no layout bump. The stamp only forces the re-plan below; the
    -- records it produces carry the difference into the signatures, so it is APPLIED.
    local racialSelf = DF:IsRacialDispelSelf(frame.unit)
    local selfMoved = (frame.dfDebuffRacialSelf or false) ~= racialSelf
    if frame.dfDebuffFactoryEmptyVer then
        if frame.dfDebuffFactoryEmptyVer == ver and not selfMoved then return end
        frame.dfDebuffFactoryEmptyVer = nil   -- version or self-ness moved: re-evaluate
    end

    -- ★ PER-FRAME IMPORTANT-HIGHLIGHT OPT-OUT (preview only; nothing sets this stamp on a
    -- live frame). The enlarged + badged treatment is right for a real row but wrong on
    -- EVERY preview frame at once: it swamped the raid grid, and on the party tank it sat
    -- over the AFK countdown.
    --
    -- ⚠ Done by SHADOWING ONE KEY, not by threading a flag through the resolver, because
    -- the resolver already gates on exactly this key and the Aura Designer facade already
    -- suppresses the treatment the same way (a db carrying no debuffImportant* keys).
    -- That facade is also the proof this is safe: it is a FLAT scratch table, so
    -- BuildDirectDebuffFilters reads plain scalar keys synchronously and never pairs()
    -- the db -- an __index proxy is indistinguishable to it.
    --
    -- Cached per frame and re-made only when the source db identity changes (profile or
    -- mode switch), so this costs one table for the life of the frame rather than one per
    -- update. ⚠ Tri-state: nil means "use the normal rule", only an explicit false opts out.
    if frame.dfTestShowImportantDebuff == false then
        if frame.dfNoImportantSrcDb ~= db then
            frame.dfNoImportantDb = setmetatable({ debuffImportantHighlight = false },
                                                 { __index = db })
            frame.dfNoImportantSrcDb = db
        end
        db = frame.dfNoImportantDb
    end

    local h = frame.debuffFactory
    local extraX, extraY, rowPoint = rowPlacement(frame, db, "debuff")
    if not h then
        local filterList = BuildDirectDebuffFilters(db,
            DF.GetClaimedDebuffCategories and DF:GetClaimedDebuffCategories(frame, db), racialSelf)
        filterList = applyDebuffBlacklist(filterList, db)
        frame.dfDebuffRacialSelf = racialSelf
        if filterList and #filterList == 0 then
            frame.dfDebuffFactoryEmptyVer = ver   -- fully claimed: no container at all
            return
        end
        h = DF.AuraContainer:Create(frame, DF:BuildAuraRowConfig(db, "debuff", {
            unit = frame.unit,
            filterList = filterList,
            testSeed = frame.dfTestAuraSeed,
            extraOffsetX = extraX, extraOffsetY = extraY, rowPoint = rowPoint,
        }))
        frame.dfDebuffRowExtraX, frame.dfDebuffRowExtraY, frame.dfDebuffRowPoint = extraX, extraY, rowPoint
        frame.debuffFactory = h
        frame.dfDebuffFactoryVersion = ver
        if h then
            frame.debuffFactoryStructSig = rowStructSig(h.config)
            frame.debuffFactoryTuningSig = rowTuningSig(h.config)
        end
    end

    if not h then return end

    local rowAlpha = db.debuffAlpha or 1
    if frame.dfDebuffFactoryAlpha ~= rowAlpha then
        frame.dfDebuffFactoryAlpha = rowAlpha
        h:GetFrame():SetAlpha(rowAlpha)
    end

    if h:GetUnit() ~= frame.unit then
        if DF:DebugActive("AURAROW") then
            DF:Debug("AURAROW", "debuff: retarget %s -> %s%s",
                tostring(h:GetUnit()), tostring(frame.unit),
                InCombatLockdown() and " (in combat)" or "")
        end
        h:SetUnit(frame.unit)
        confirmRetarget(h, "debuff", frame.unit)
    end
    if not frame.dfDebuffFactoryShown then
        frame.dfDebuffFactoryShown = true
        h:SetIntentShown(true)   -- see the buff drive
    end

    -- A frame's row placement that moved (rowPlacement) counts as a bump for this row.
    local extraMoved = frame.dfAuraRowPlacement ~= nil
        and (frame.dfDebuffRowExtraX ~= extraX or frame.dfDebuffRowExtraY ~= extraY
             or frame.dfDebuffRowPoint ~= rowPoint)
    if frame.dfDebuffFactoryVersion ~= ver or selfMoved or extraMoved then
        frame.dfDebuffFactoryVersion = ver
        frame.dfDebuffRowExtraX, frame.dfDebuffRowExtraY, frame.dfDebuffRowPoint = extraX, extraY, rowPoint
        local filterList = BuildDirectDebuffFilters(db,
            DF.GetClaimedDebuffCategories and DF:GetClaimedDebuffCategories(frame, db), racialSelf)
        filterList = applyDebuffBlacklist(filterList, db)
        frame.dfDebuffRacialSelf = racialSelf
        if filterList and #filterList == 0 then
            -- Fully claimed while a container stands: park it hidden (intent-recorded,
            -- combat-safe) until a version bump changes the claim set.
            h:SetIntentShown(false)
            frame.dfDebuffFactoryShown = false
            frame.dfDebuffFactoryEmptyVer = ver
            return
        end
        local cfg = DF:BuildAuraRowConfig(db, "debuff", {
            unit = frame.unit,
            filterList = filterList,
            testSeed = frame.dfTestAuraSeed,
            extraOffsetX = extraX, extraOffsetY = extraY, rowPoint = rowPoint,
        })
        -- Re-apply the z-order via the engine. Frame Level is deliberately NOT in the sig,
        -- so a level-only change never reaches _build.
        h:ApplyZOrder(cfg)
        local structSig, tuningSig = rowStructSig(cfg), rowTuningSig(cfg)
        if frame.debuffFactoryStructSig ~= structSig then
            -- "I changed a setting and nothing happened" is always answered by WHICH
            -- SIG MOVED. Both are already computed, and this only runs when the
            -- layout version bumped, so it is free at steady state.
            if DF:DebugActive("AURAROW") then
                DF:Debug("AURAROW", "debuff: REBUILD - struct sig %s -> %s",
                    tostring(frame.debuffFactoryStructSig), tostring(structSig))
            end
            local prevStruct, prevTuning = frame.debuffFactoryStructSig, frame.debuffFactoryTuningSig
            frame.debuffFactoryStructSig = structSig
            frame.debuffFactoryTuningSig = tuningSig
            -- Sigs restored on error — see the buff drive above.
            local okRB, errRB = pcall(h.Rebuild, h, cfg, structSig)   -- structural — REPLACES the config wholesale (structSig = park key)
            if not okRB then
                frame.debuffFactoryStructSig, frame.debuffFactoryTuningSig = prevStruct, prevTuning
                if DF:DebugActive("AURAROW") then
                    DF:DebugWarn("AURAROW", "debuff: rebuild failed (sig restored for retry): %s", tostring(errRB))
                end
            end
        else
            if frame.debuffFactoryTuningSig ~= tuningSig then
                if DF:DebugActive("AURAROW") then
                    DF:Debug("AURAROW", "debuff: TUNING - tuning sig %s -> %s (struct unchanged)",
                        tostring(frame.debuffFactoryTuningSig), tostring(tuningSig))
                end
                frame.debuffFactoryTuningSig = tuningSig
                -- hideLong minutes / Keep Important within a stable category set
                -- live in the RECORDS' candidateFilters — swap the (group-identical)
                -- list so applyGroupTuning re-derives them (see the buff driver).
                h.config.filter = cfg.filter
                h:ApplyTuning(cfg)              -- max/sort/candidateFilters — in place, no leak
            end
            h:ApplyStyle(cfg.style, cfg.layout) -- cosmetics — in place, no leak
        end
    end
end

-- ============================================================
-- PLAYER DEAD STATE (tracked, diagnostic)
-- ============================================================
-- Written ONLY by PLAYER_DEAD / PLAYER_ALIVE / PLAYER_UNGHOST and seeded at
-- PLAYER_ENTERING_WORLD (Core.lua) — the DF.playerInCombat convention, and never a raw
-- UnitIsDeadOrGhost read at the point of use, which would be right only on whichever pass
-- happened to follow the transition.
--
-- ⚠ NOTHING ACTS ON THIS TODAY, ON PURPOSE. The filter change that did (c46e4771) rested
-- on an unverified reading of the RAID token and was reverted — see neg() in
-- BuildDirectDebuffFilters. The state stays because the AURAROW overflow watch stamps it
-- on every line, and "did this row break on the death edge" is the question a capture has
-- to answer. Give it a consumer again only once a log says which way the token moves.
function DF:SetPlayerDeadState(dead)
    dead = dead and true or false
    if DF.playerIsDead == dead then return end
    DF.playerIsDead = dead
    if DF:DebugActive("AURAROW") then
        DF:Debug("AURAROW", "player dead state -> %s", tostring(dead))
    end
end

-- ============================================================
-- DEFENSIVE-ICON FACTORY BRIDGE (pilot — first non-buff consumer)
-- Routes the defensive row through DF.AuraContainer on 12.1 using the native
-- BIG_DEFENSIVE / EXTERNAL_DEFENSIVE filters. Reuses the buff bridge's config SHAPE
-- + rowStructSig/rowTuningSig (the element-agnostic row signatures). Defensive settings have a
-- different key layout (defensiveIcon* + defensiveBar*), so they get a dedicated
-- mapper rather than the prefix builder. Native-only on 12.1: gated on
-- AuraContainer.IsSupported() → no effect on live 12.0.x.
-- Known v1 gaps (native filters can't exclude specific instances until PTR-4):
-- no AD/buff dedup, no range fade, CENTER growth falls back to RIGHT.
-- ============================================================

-- Render gate (excludes test mode, which paints legacy icons directly).
function DF:UseFactoryForDefensive(frame, db)
    return DF.AuraContainer and DF.AuraContainer.IsSupported()
        and BuildDirectDefensiveFilters() ~= nil
        and not DF:FrameInTestScope(frame, "any")
        and not DF:MemTestDisabled("enableDefensive")
end

-- GUI-facing predicate (does NOT exclude test mode, so a "blocked" overlay doesn't
-- flicker while previewing). Mirrors DF:FactoryOwnsBuffRow.
function DF:FactoryOwnsDefensiveRow(db)
    return (DF.AuraContainer and DF.AuraContainer.IsSupported()
        and BuildDirectDefensiveFilters() ~= nil) or false
end

-- Map the defensive settings -> the AuraContainer config SHAPE. Filter = the native
-- defensive list the legacy classifier already uses; a row of up to defensiveBarMax
-- icons. Stacks use the legacy min-2 display. rowStructSig/rowTuningSig treat this cfg
-- the same as a buff cfg (they read derived fields, not db keys).
function DF:BuildDefensiveRowConfig(db, unit)
    local iconSize = db.defensiveIconSize or 24
    local dur
    if db.defensiveIconShowDuration ~= false then
        -- Colour-by-time mode + curve (see the buff/debuff row builder for the mechanism).
        local colorMode = DF:ResolveDurationColorMode(db.defensiveIconDurationColorByTime)
        local colorSpec = DF:GetDurationColorSpec(colorMode)
        local colorByTime = DF:DurationColorUsesBuckets(colorMode)
        -- Shared TextStyle spec (picks up defensiveIconDurationFont/Scale/Outline/X/Y/
        -- JustifyH/JustifyV/Color); feature fields ride on top.
        dur = DF.TextStyle:BuildSpec(db, "defensiveIconDuration", {
            baseSize = 10, defaultAnchor = "CENTER", boxW = iconSize, boxH = iconSize,
        })
        dur.show = true
        dur.stableCenter = true   -- centred countdown: stable box, no shift, no wobble
        local defFormat = db.defensiveIconDurationFormat or "NUMBER"
        dur.formatter, dur.textFormat = DF:GetDurationFormatFields(defFormat, nil, colorByTime)
        if colorSpec then dur.color = nil end
        dur.colorCurve, dur.colorProperty = (colorSpec and colorSpec.curve), (colorSpec and colorSpec.property)
        dur.formatKey = defFormat .. DF:GetDurationColorSig(colorMode)
        -- Hide duration text on permanent auras (Wave 4, default ON — see the
        -- buff/debuff row builder for the mechanism notes).
        if db.defensiveIconDurationHideOnPermanent ~= false then dur.zeroText = "" end
        -- Duration-text update rate (Wave 5a, account-wide; nil at the NORMAL default).
        dur.updateInterval = DF:GetAuraDurationUpdateInterval()
    end

    -- FILTER REGISTRY: the category selection drives the row as ONE plain HELPFUL
    -- group + a spell-ID map (include = selected presets/customs; exclude =
    -- Uncategorised complement). "all" (empty/absent selection) keeps the legacy
    -- token fallback below — the pre-registry behavior, byte-for-byte.
    -- SINGLE group (12.1): overlapping groups render DUPLICATE buttons — the container
    -- has no cross-group dedup and addon-side dedup is impossible (button contents are
    -- secret). Guardian Spirit proved BIG ∩ EXTERNAL ≠ ∅; externals are classified as
    -- big defensives (Blizzard's BigDefensive comparator expects them in ONE list), so
    -- one BIG_DEFENSIVE group covers the row with no dupes. Legacy/test mode keeps the
    -- two-filter scan + Lua dedup (BuildDirectDefensiveFilters) — different pipeline.
    -- IN-GAME CHECK: if an external-only defensive (e.g. PS/Ironbark on someone) stops
    -- showing, external ⊄ big on this build — revert to BuildDirectDefensiveFilters().
    local factoryFilter, defensiveCandidates
    local res = DF.FilterRegistry:ResolveSelection(db.defensiveFilterSelection, false)
    if res.kind == "include" then
        factoryFilter = { "HELPFUL" }
        defensiveCandidates = { includeSpellIDs = res.map }
    elseif res.kind == "exclude" then
        factoryFilter = { "HELPFUL" }
        defensiveCandidates = { excludeSpellIDs = res.map }
    else -- "all": legacy token fallback (empty selection safety net)
        if AuraFilters.BigDefensive then factoryFilter = { "HELPFUL|" .. AuraFilters.BigDefensive }
        elseif AuraFilters.ExternalDefensive then factoryFilter = { "HELPFUL|" .. AuraFilters.ExternalDefensive }
        else
            -- ☠ NEVER FALL THROUGH TO "NO FILTER". Reaching here means neither the
            -- registry NOR the Blizzard tokens could answer, and leaving both
            -- factoryFilter and defensiveCandidates nil hands normalizeFilters a
            -- nil list -- whose last-ditch default is a bare `{ f = "HELPFUL" }`.
            -- That renders EVERY helpful aura in the defensive slot, which is what
            -- the 12.1-launch reports were (see the AuraFilters note at the top of
            -- this file). Failing OPEN on a filter is the worst possible direction.
            --
            -- ⚠ But an EMPTY row is nearly as bad for someone who enabled the
            -- feature, so resolve the SHIPPED DEFAULT selection first: that gives a
            -- working defensive row from the curated presets rather than a dead one.
            -- Only if that also comes back empty do we render nothing -- which at
            -- that point means the spell DB itself is unavailable and there is
            -- genuinely nothing correct to show.
            --   ⚠ PartyDefaults deliberately: defensiveFilterSelection is not among
            -- the raid overrides, so RaidDefaults' copy is identical. If a raid-
            -- specific default is ever added, this needs the mode-correct table.
            factoryFilter = { "HELPFUL" }
            local dflt = DF.PartyDefaults and DF.PartyDefaults.defensiveFilterSelection
            local dres = dflt and DF.FilterRegistry:ResolveSelection(dflt, false)
            if dres and dres.kind == "include" and next(dres.map) then
                defensiveCandidates = { includeSpellIDs = dres.map }
                -- Count behind DebugActive: arguments evaluate before DebugWarn can
                -- short-circuit, and this builder runs per frame.
                if DF.DebugActive and DF:DebugActive("AURAROW") then
                    local n = 0
                    for _ in pairs(dres.map) do n = n + 1 end
                    DF:DebugWarn("AURAROW", "defensive: no registry selection and no Blizzard tokens -- fell back to the shipped default preset set (%d ids)", n)
                end
            else
                -- Render NOTHING rather than everything. Loud, because this means
                -- the filter registry answered nothing for the shipped defaults.
                defensiveCandidates = { includeSpellIDs = {} }
                DF:DebugWarn("AURAROW", "defensive: no selection, no tokens, and the default preset set resolved EMPTY -- rendering nothing (check the FilterRegistry spell DB)")
            end
        end
    end

    return {
        unit     = unit,
        mode     = "row",
        adBorderAnim = true,   -- opt into DF-owned border animations (see buildPlacedConfig)
        filter   = factoryFilter or BuildDirectDefensiveFilters(),
        candidateFilters = defensiveCandidates,
        max      = db.defensiveBarMax or 4,
        enabled  = true,
        -- Native sort per the Sort Order dropdown (tuning-only — the filter string
        -- never moves with it). EXTERNALS (the default) = the shipped BigDefensive
        -- order: longest-duration external first, own defensives last
        -- (AuraUtil.BigDefensiveAuraCompare) — "show me the save someone else put
        -- on this player". TIME = soonest-to-expire first (ExpirationOnly).
        -- DEFAULT = nil = Blizzard's inbound slot order.
        sort     = (function()
            local o = db.defensiveSortOrder
            if o == "DEFAULT" then return nil end
            if o == "TIME" then return { method = "ExpirationOnly" } end
            return { method = "BigDefensive" }
        end)(),
        -- P5 preview: HELPFUL category alone would page the buff pool — show
        -- curated defensives instead.
        testPool = "defensives",
        -- The row's own preview count (default 1), not the Buffs count: nothing on the panel
        -- says the Buffs slider governs the defensive icon. Without a testMax the preview would
        -- fall through to the row's full `max` and declare one AuraGroup per icon for a curated
        -- pool of four defensives. ☠ Keep this in step with the SetTestMax in TestMode.lua's
        -- defensive drive — two writers, one value.
        testMax = db.testDefensiveCount or 0,
        tooltips = db.tooltipDefensiveEnabled ~= false,
        -- Z-order: an ABSOLUTE offset from the unit frame. Highest of the aura surfaces, so a
        -- defensive cue is never buried. Applied via h:ApplyZOrder(cfg) at Create + re-apply.
        --
        -- ★ 65, NOT the legacy 51. A row is not one level thick: the anchor sits at +offset,
        -- Blizzard's container at +1, its buttons at +2, and DF's own slot art stacks ON the
        -- button — border +10, duration text +13, stack text +14. So ONE row occupies ~16
        -- levels, and at 51 the buff/debuff rows drew OVER the defensive icon wherever they
        -- overlapped. Any new row baseline must clear the one below it by at least ~17.
        frameLevelOffset = db.defensiveIconFrameLevel or 65,
        layout = {
            size     = db.defensiveIconSize or 24,
            scale    = db.defensiveIconScale or 1,
            spacingX = db.defensiveBarSpacing or 2,
            spacingY = db.defensiveBarSpacing or 2,
            anchor   = db.defensiveIconAnchor or "CENTER",
            growth   = db.defensiveBarGrowth or "RIGHT_DOWN",
            wrap     = db.defensiveBarWrap or 5,
            offsetX  = db.defensiveIconX or 0,
            offsetY  = db.defensiveIconY or 0,
            preScaledStep = false,   -- legacy defensive spacing (unscaled size term; no double-scale)
        },
        style = {
            icon   = { show = true, zoom = true, inset = 0 },
            border = (db.defensiveIconShowBorder ~= false) and { db = db, prefix = "defensiveIcon" } or nil,
            cooldown = { show = not db.defensiveIconHideSwipe, reverse = true, edge = false, numbers = false },
            duration = dur,
            -- Tooltip placement + combat-hide (Tooltips page) — see the buff row.
            tooltip  = buildTooltipSpec(db, "Defensive"),
            -- Duration bar strip (nil when disabled — byte-neutral; see the buff row).
            bar      = DF:BuildDurationBarSpec(db, "defensiveDurationBar"),
            -- Shared TextStyle spec, same as the buff and debuff rows, so the stack count can be
            -- resized like the duration text (12.1 pushes some stack counts to three digits).
            -- The Config defaults render baseSize 14 × Scale 1 = 14 with OUTLINE.
            -- Color gets NO default on purpose — an absent key reads nil and TextStyle leaves the
            -- colour alone.
            -- ⚠ Font HAS a Config default ("DF Roboto SemiBold"): SafeSetFont resolves a nil font to
            -- FRIZQT__ (the Blizzard fallback), not to the DF house font.
            -- No formatter: forbidden on container rows (secret trap — see the
            -- GetStacksFormatter tombstone above). Native default = counts > 1.
            stacks = (function()
                local st = DF.TextStyle:BuildSpec(db, "defensiveIconStack", {
                    baseSize = 14, defaultAnchor = "BOTTOMRIGHT",
                    defaultOffsetX = 2, defaultOffsetY = -1,
                    boxW = db.defensiveIconSize or 24, boxH = db.defensiveIconSize or 24,
                })
                st.show = true
                return st
            end)(),
        },
    }
end

-- Drive the factory defensive row for one frame. Mirrors DriveBuffFactory: lazy create,
-- hide the legacy defensive pool (no double render), keep on the frame's unit, re-apply
-- on a layout-version bump. The container self-updates from UNIT_AURA (no per-tick render).
function DF:DriveDefensiveFactory(frame, db)
    local h = frame.defensiveFactory
    if not h then
        h = DF.AuraContainer:Create(frame, DF:BuildDefensiveRowConfig(db, frame.unit))
        frame.defensiveFactory = h
        frame.dfDefFactoryVersion = DF.auraLayoutVersion or 0
        if h then
            frame.defensiveFactoryStructSig = rowStructSig(h.config)
            frame.defensiveFactoryTuningSig = rowTuningSig(h.config)
        end
    end

    if not h then return end

    -- Keep the container on the frame's current unit; Handle:SetUnit applies in combat too.
    if h:GetUnit() ~= frame.unit then
        if DF:DebugActive("AURAROW") then
            DF:Debug("AURAROW", "defensive: retarget %s -> %s%s",
                tostring(h:GetUnit()), tostring(frame.unit),
                InCombatLockdown() and " (in combat)" or "")
        end
        h:SetUnit(frame.unit)
        confirmRetarget(h, "defensive", frame.unit)
    end
    if not frame.dfDefFactoryShown then
        frame.dfDefFactoryShown = true
        h:SetIntentShown(true)   -- see the buff drive
    end

    -- Re-apply settings only on a layout-version bump (defensive option changes bump it
    -- via UpdateAllDefensiveBars -> InvalidateAuraLayout), in combat too (see the buff drive).
    local ver = DF.auraLayoutVersion or 0
    if frame.dfDefFactoryVersion ~= ver then
        frame.dfDefFactoryVersion = ver
        local cfg = DF:BuildDefensiveRowConfig(db, frame.unit)
        -- Re-apply the z-order via the engine (honors runtime defensiveIconFrameLevel changes).
        -- Frame Level is deliberately NOT in the sig, so a level-only change never reaches _build.
        h:ApplyZOrder(cfg)
        local structSig, tuningSig = rowStructSig(cfg), rowTuningSig(cfg)
        if frame.defensiveFactoryStructSig ~= structSig then
            -- "I changed a setting and nothing happened" is always answered by WHICH
            -- SIG MOVED. Both are already computed, and this only runs when the
            -- layout version bumped, so it is free at steady state.
            if DF:DebugActive("AURAROW") then
                DF:Debug("AURAROW", "defensive: REBUILD - struct sig %s -> %s",
                    tostring(frame.defensiveFactoryStructSig), tostring(structSig))
            end
            local prevStruct, prevTuning = frame.defensiveFactoryStructSig, frame.defensiveFactoryTuningSig
            frame.defensiveFactoryStructSig = structSig
            frame.defensiveFactoryTuningSig = tuningSig
            -- Sigs restored on error — see the buff drive above.
            local okRB, errRB = pcall(h.Rebuild, h, cfg, structSig)   -- structural (filter set/regions/tooltips); structSig = park key
            if not okRB then
                frame.defensiveFactoryStructSig, frame.defensiveFactoryTuningSig = prevStruct, prevTuning
                if DF:DebugActive("AURAROW") then
                    DF:DebugWarn("AURAROW", "defensive: rebuild failed (sig restored for retry): %s", tostring(errRB))
                end
            end
        else
            if frame.defensiveFactoryTuningSig ~= tuningSig then
                if DF:DebugActive("AURAROW") then
                    DF:Debug("AURAROW", "defensive: TUNING - tuning sig %s -> %s (struct unchanged)",
                        tostring(frame.defensiveFactoryTuningSig), tostring(tuningSig))
                end
                frame.defensiveFactoryTuningSig = tuningSig
                h.config.filter = cfg.filter    -- group-identical records (see the buff driver)
                h:ApplyTuning(cfg)              -- max/sort/candidateFilters — in place, no leak
            end
            h:ApplyStyle(cfg.style, cfg.layout) -- cosmetics — in place, no leak
        end
    end
end

-- ============================================================
-- MISSING-BUFF FACTORY BRIDGE — read-free layout-push inversion (live-confirmed probe).
-- One "missing"-mode handle per tracked raid buff: an empty spellID-filtered group
-- parks the badge inside a clip window; the buff's (blank) button pushes it out. ZERO
-- aura reads — works in combat on every assistable unit, independent of the
-- transitional whitelist.
-- Manual multi-buff mode shows EVERY tracked-and-missing buff as a strip of badges: a
-- "first missing only" priority pick would be a cross-aura read, which is impossible.
-- Class-detection mode tracks one buff.
-- ============================================================

local MISSING_BADGE_SIZE = 24   -- fallback when missingBuffIconSize is unset; missingBuffIconScale scales the strip
local MISSING_BADGE_GAP  = 2

-- Render gate (excludes test mode; the test drive calls the factory itself).
-- WoW Forever runs this too: its buffs come in RANKS with different spell ids, so
-- FilterRegistry/SpellDB_Forever.lua replaces DF.RaidBuffs with every rank, group version
-- and item source of the four shared buffs (no Skyfury / Bronze there), plus Forever's
-- extras (Divine Spirit, Thorns, Salvation, a paladin blessing) and their per-member rules.
function DF:UseFactoryForMissingBuff(frame, db)
    return DF.AuraContainer and DF.AuraContainer.IsSupported()
        and not DF:FrameInTestScope(frame, "any")
        and not DF:MemTestDisabled("enableMissingBuff")
end

-- GUI-facing predicate (does NOT exclude test mode — see FactoryOwnsBuffRow).
function DF:FactoryOwnsMissingBuff(db)
    return (DF.AuraContainer and DF.AuraContainer.IsSupported()) or false
end

-- ---- Per-unit rules (WoW Forever) --------------------------------------------
-- Forever's DF.RaidBuffs entries (FilterRegistry/SpellDB_Forever.lua, generated)
-- carry rule fields; retail's carry none, so every rule below is a no-op there:
--   manaOnly   = only on classes that use mana (Arcane Intellect, Divine Spirit)
--   notTank    = never on a tank (Salvation)
--   tankOption = a setting that, when on, keeps the buff to tanks (Thorns)
--   opt        = a Forever extra: its own switch counts under auto-detect too, and
--                auto-detect tracks it only once the player knows a rank of it
--   blessings  = the paladin blessing check: one cell, icon picked per member role
-- Roles come from DF:GetUnitRole; unknown / NONE reads as DPS. A unit whose class or
-- role can't be read passes every rule (a missing icon beats a hidden one).
local MISSING_NO_MANA = { WARRIOR = true, ROGUE = true }
local BLESSING_ROLE_KEY = {
    TANK = "missingBuffBlessingTank", HEALER = "missingBuffBlessingHealer", DAMAGER = "missingBuffBlessingDPS",
}
local BLESSING_ROLE_DEFAULT = { TANK = "might", HEALER = "wisdom", DAMAGER = "might" }

-- Does the player know any rank of these spells? Cached per id list; the cache
-- clears on SPELLS_CHANGED (event frame below).
local missingKnownCache = {}
local function playerKnowsAny(ids)
    local known = missingKnownCache[ids]
    if known == nil then
        known = false
        local isKnown = IsPlayerSpell or IsSpellKnown
        if isKnown then
            for i = 1, #ids do
                if isKnown(ids[i]) then known = true; break end
            end
        end
        missingKnownCache[ids] = known
    end
    return known
end

local function missingUnitRole(unit)
    local role = DF.GetUnitRole and DF:GetUnitRole(unit)
    if role == "TANK" or role == "HEALER" then return role end
    return "DAMAGER"
end

local function missingUnitPasses(info, unit, db)
    if not (info.manaOnly or info.notTank or info.tankOption) or not unit then return true end
    if info.manaOnly then
        local _, cls = UnitClass(unit)
        if cls and MISSING_NO_MANA[cls] then return false end
    end
    if info.notTank and missingUnitRole(unit) == "TANK" then return false end
    if info.tankOption and db[info.tankOption] then
        -- Solo there is no group role: the player's own frame keeps the check.
        if missingUnitRole(unit) ~= "TANK" and IsInGroup and IsInGroup() then return false end
    end
    return true
end

-- The blessing check's cell for one member: the role's pick, as a derived entry
-- (same ids, key and slot; its own icon, filter and signature). A paladin is checked
-- for THEIR OWN blessing (HELPFUL|PLAYER): with several paladins each one is reminded
-- to bless everyone. A paladin who knows neither the pick nor Kings gets no cell.
-- Anyone else (manual mode) is checked for any paladin's blessing.
local missingBlessingCells = {}
local function missingBlessingCell(info, unit, db)
    local role = missingUnitRole(unit)
    local pick = db[BLESSING_ROLE_KEY[role]]
    if not info.blessings[pick] then pick = BLESSING_ROLE_DEFAULT[role] end
    local isPaladin = select(2, UnitClass("player")) == "PALADIN"
    if isPaladin and not playerKnowsAny(info.blessings[pick]) then
        if not playerKnowsAny(info.blessings.kings) then return nil end
        pick = "kings"
    end
    local sig = info[2] .. ":" .. pick .. (isPaladin and ":own" or "")
    local cell = missingBlessingCells[sig]
    if not cell then
        cell = { info[1], info[2], info[3], info[4],
            icon = info.blessings[pick][1],
            filter = isPaladin and "HELPFUL|PLAYER" or "HELPFUL",
            sig = sig }
        missingBlessingCells[sig] = cell
    end
    return cell
end

-- Tracked raid buffs per settings: class-detection = only YOUR class's buff(s);
-- manual = every enabled missingBuffCheck* key; then the per-unit rules above.
-- Returns DF.RaidBuffs entries ({spellIDOrTable, configKey, name, class}) in
-- DF.RaidBuffs order (the blessing check as a derived entry).
local function missingTrackedBuffs(db, unit)
    local list = {}
    local classKeys
    if db.missingBuffClassDetection then
        local v = DF.ClassToRaidBuff and DF.ClassToRaidBuff[select(2, UnitClass("player"))]
        if not v then return list end   -- class has no raid buff -> nothing to track
        classKeys = {}
        if type(v) == "table" then   -- Forever: a list per class
            for i = 1, #v do classKeys[v[i]] = true end
        else
            classKeys[v] = true
        end
    end
    for i = 1, #DF.RaidBuffs do
        local info = DF.RaidBuffs[i]
        local want
        if classKeys then
            want = classKeys[info[2]]
                and (not info.opt or (db[info[2]] and playerKnowsAny(info[1])))
        else
            want = db[info[2]]
        end
        if want and missingUnitPasses(info, unit, db) then
            if info.blessings then info = missingBlessingCell(info, unit, db) end
            if info then list[#list + 1] = info end
        end
    end
    return list
end
DF._missingTrackedBuffs = missingTrackedBuffs   -- tests

-- Forever: a role change or a newly learned rank changes what each member is
-- checked for. Re-drive every frame once the burst settles (the drive rebuilds a
-- frame's cells only when its signature moved).
if DF.IS_FOREVER then
    local missingRuleEvents = CreateFrame("Frame")
    missingRuleEvents:RegisterEvent("PLAYER_ROLES_ASSIGNED")
    missingRuleEvents:RegisterEvent("SPELLS_CHANGED")
    local pending = false
    missingRuleEvents:SetScript("OnEvent", function(_, event)
        if event == "SPELLS_CHANGED" then wipe(missingKnownCache) end
        if pending then return end
        pending = true
        C_Timer.After(0.2, function()
            pending = false
            -- Past the 0.1s throttle: a roster sweep a moment earlier may have read
            -- the old roles, and this pass must not be the one it drops.
            DF.lastMissingBuffUpdate = nil
            if DF.UpdateAllMissingBuffIcons then DF:UpdateAllMissingBuffIcons() end
        end)
    end)
end

-- Structural signature: the tracked set (cell handles are created per entry).
local function missingFactorySig(tracked)
    local keys = {}
    for i = 1, #tracked do keys[i] = tracked[i].sig or tracked[i][2] end
    return table.concat(keys, ",")
end

-- Per-cell container config: HELPFUL + includeSpellIDs (any rank/variant ID of
-- the tracked buff matches). Helpful spell-ID maps apply on assistable units —
-- exactly the frames this feature targets (the badge is guard-hidden elsewhere).
local function buildMissingCellConfig(info, unit, size)
    local ids = type(info[1]) == "table" and info[1] or { info[1] }
    local map = {}
    for i = 1, #ids do map[ids[i]] = true end
    return {
        unit = unit,
        mode = "missing",
        filter = info.filter or "HELPFUL",   -- the paladin's own-blessing cell: HELPFUL|PLAYER
        candidateFilters = { includeSpellIDs = map },
        badge = { w = size, h = size },
        -- ☠ MUST BE EXPLICIT, AND MUST BE 0. ApplyZOrder does
        -- `parent:GetFrameLevel() + (frameLevelOffset or 40)`, and this is the ONE
        -- Create site whose parent is not the unit frame but an already-offset
        -- child of it: the strip, which layoutMissingStrip puts at
        -- frame + missingBuffIconFrameLevel. Omitting the key would stack a SECOND +40 on
        -- top -- at the default 35 the badges would render at frame+75, over the defensive row
        -- at 65, and the Frame Level slider would be off by 40 at every setting. 0 puts the
        -- cells on the strip's own level, which is what the setting says. Every other Create
        -- with a non-frame parent passes an explicit offset too.
        frameLevelOffset = 0,
        enabled = true,
    }
end

-- Outward reach (px) of the missing-buff border animation — how far it extends BEYOND
-- the icon. The clip window keeps this much transparent margin around the badge so the
-- animation shows outside the icon when the buff is missing, and the layout-push grows to
-- match so it does NOT leak onto buffed units (the badge + its spill both clear the window
-- when the buff is present). Returns 0 when there's no border animation, so a non-animated
-- badge keeps the exact icon-sized window as before. Conservative — over-estimating is
-- harmless (the extra margin is transparent, and a bigger push still just clips off-window):
--   negative inset pushes the art out · offset shifts it · the effect's own glow/particles
--   reach ~half the icon at scale 1.
local function missingAnimSpill(db, badgeSize)
    if db.missingBuffIconShowBorder == false then return 0 end
    local t = db.missingBuffIconBorderAnimationType
    if not t or t == "NONE" then return 0 end
    local inset = db.missingBuffIconBorderAnimationInset or 0
    local offX  = math.abs(db.missingBuffIconBorderAnimationOffsetX or 0)
    local offY  = math.abs(db.missingBuffIconBorderAnimationOffsetY or 0)
    local scale = math.max(1, db.missingBuffIconBorderAnimationScale or 1)
    -- The anim rect (host) is the icon inset-adjusted by the animation inset (negative =
    -- larger). Some effects flare well past their steady state during the one-shot INTRO —
    -- Proc's contracting burst (PROC_BURST_SCALE 150/42 of the host) and Flash's opening
    -- outer glow (2F, F = host*1.4) — so size the window to the intro, not the loop, else
    -- the intro clips at the window edge. Others hug the border ~half the icon.
    local host = badgeSize - 2 * inset
    local artOut
    if t == "DF_PROC" then
        artOut = (host * (150 / 42) - badgeSize) / 2
    elseif t == "DF_FLASH" then
        artOut = (host * 2 * 1.4 - badgeSize) / 2
    else
        artOut = math.max(0, -inset) + badgeSize * 0.5 * scale
    end
    local out = math.max(0, artOut) + math.max(offX, offY)
    out = math.min(badgeSize * 5, math.max(0, math.ceil(out)))
    -- pp: the spill enters the badge's anchor offsets and the window size — a
    -- fractional-pixel spill shifts the badge off the grid (uneven border). Snap
    -- it in the strip's scaled space like the badge size/pitch.
    if out > 0 and db.pixelPerfect and DF.PixelPerfect then
        local ss = db.missingBuffIconScale or 1.5
        out = DF:PixelPerfect(out * ss) / ss
    end
    return out
end

-- Paint one cell's badge: spell icon + unified DF.Border (missingBuffIcon* keys).
-- The badge frame's POSITION derives from the container's secret size (§20c):
-- never pixel-snap it or read its rect; secretRect borders render anchor-only.
-- Animation is stripped like the container rows (expiry-triggered anim is dead
-- and the badge should match the aura buttons' treatment).
local function styleMissingBadge(h, db, frame, info)
    local badge = h.GetBadgeFrame and h:GetBadgeFrame()
    if not badge then return end
    local firstID = info.icon or (type(info[1]) == "table" and info[1][1] or info[1])
    if not badge.dfIcon then
        badge.dfIcon = badge:CreateTexture(nil, "ARTWORK")
        badge.dfIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    local iconTex
    if C_Spell and C_Spell.GetSpellTexture then iconTex = C_Spell.GetSpellTexture(firstID)
    elseif GetSpellTexture then iconTex = GetSpellTexture(firstID) end
    badge.dfIcon:SetTexture(iconTex)

    local showBorder = db.missingBuffIconShowBorder ~= false
    -- pp: no manual pre-snap here — the badge renders inside the strip's SetScale
    -- (layoutMissingStrip), so Border:Apply snaps via spec.renderScale below and the
    -- art inset goes through the same SnapThickness so both land identically.
    local borderSize = db.missingBuffIconBorderSize or 2
    if not badge.dfBorder then
        badge.dfBorder = DF.Border:New(badge, { frameLevelOffset = 0, secretRect = true })
    end
    local spec = DF.Border:BuildSpec(db, "missingBuffIcon", { unit = frame.unit, frame = frame, iconMode = true })
    spec.enabled = showBorder
    spec.size = borderSize
    spec.renderScale = db.missingBuffIconScale or 1.5   -- the strip's SetScale (layoutMissingStrip)
    -- DF_DASH sizes its dash layout from the border's frame width/height; the badge's
    -- rect is SECRET (secretRect on the container button subtree, reading it taints), so
    -- feed the configured badge size for the dash math to use instead.
    spec.knownWidth = db.missingBuffIconSize or MISSING_BADGE_SIZE
    spec.knownHeight = spec.knownWidth
    -- Animate only via the DF-owned (taint-safe) types — a glow library that SetParents
    -- pooled frames onto the secretRect badge is forbidden on the native button subtree. Continuous animation is safe now: the shared anim driver hosts on
    -- UIParent and the badge's border is torn down in _teardownContainer's StopAnimation
    -- pass (the GUI offers only DF types; this guards stale/imported profiles).
    local safeAnim = DF.AuraContainer and DF.AuraContainer.SAFE_BORDER_ANIM
    if spec.animation and not (safeAnim and safeAnim[spec.animation.type]) then
        spec.animation = nil
    end
    DF.Border:Apply(badge.dfBorder, spec)

    local artInset = showBorder
        and DF.Border:SnapThickness(borderSize, db.pixelPerfect, spec.renderScale) or 0
    badge.dfIcon:ClearAllPoints()
    badge.dfIcon:SetPoint("TOPLEFT", artInset, -artInset)
    badge.dfIcon:SetPoint("BOTTOMRIGHT", -artInset, artInset)
end

-- pp: the badge subtree renders under the strip's SetScale — quantize the badge
-- size in that scaled space so every cell window / badge edge lands on whole
-- physical pixels. Field-caught (/df debug ppdump): a raw size rendered the cell at
-- 28.13 physical px — the right/top edges straddled the grid and the badge
-- border drew visibly thicker on one side.
local function missingBadgeSizeFor(db)
    local size = db.missingBuffIconSize or MISSING_BADGE_SIZE
    if db.pixelPerfect and DF.PixelPerfect then
        local ss = db.missingBuffIconScale or 1.5
        size = DF:PixelPerfect(size * ss) / ss
    end
    return size
end

-- Whole-pixel cell pitch (badge size + gap) in strip space — cells 2+ otherwise
-- accumulate fractional offsets (size must already be quantized by the caller).
local function missingPitchFor(db, size)
    local gap = MISSING_BADGE_GAP
    if db.pixelPerfect and DF.PixelPerfect then
        local ss = db.missingBuffIconScale or 1.5
        gap = DF:PixelPerfect(gap * ss) / ss
    end
    return size + gap
end

-- Position/scale/level the strip (the OUR-side outer frame all cells live in) —
-- mirrors the missingBuffIcon* position keys, applied to the strip. The strip
-- is a plain DF frame (non-secret rect): pixel-snap is fine HERE.
local function layoutMissingStrip(frame, db, strip, cellCount)
    local size = missingBadgeSizeFor(db)
    -- The gap the cells are actually placed with (pp-quantized by missingPitchFor),
    -- not the raw constant: a strip a fraction wider than its cells shifts a
    -- CENTER / RIGHT anchor off the cells it is meant to centre.
    local w = cellCount * size + math.max(0, cellCount - 1) * (missingPitchFor(db, size) - size)
    strip:SetSize(math.max(w, 1), size)
    strip:SetScale(db.missingBuffIconScale or 1.5)
    local anchor = db.missingBuffIconAnchor or "CENTER"
    strip:ClearAllPoints()
    strip:SetPoint(anchor, frame, anchor, db.missingBuffIconX or 0, db.missingBuffIconY or 0)
    DF:SnapPointToPixelGrid(strip, db.pixelPerfect)
    -- ☠ FALLBACK 60, NOT 35. 35 was the PRE-MIGRATION default and it survived here after
    -- the key moved to 60 (_missingBuffBaselineV3) — so a db missing the key put the strip
    -- at frame+35, INSIDE the aura band (40) instead of above it, and the badges rendered
    -- under the very icons they exist to sit over. Same drifted-fallback shape as the
    -- oor*Alpha constants: invisible while Config seeds the key, wrong the moment it does
    -- not (an old import, a hand-edited SavedVariables). Keep equal to Config's
    -- missingBuffIconFrameLevel.
    strip:SetFrameLevel(math.max(0, frame:GetFrameLevel() + (db.missingBuffIconFrameLevel or 60)))
end

-- ============================================================
-- MISSING-BUFF PACKING (out of combat only) -- bug #1149
-- The read-free cells sit on FIXED slots, (i-1) * pitch from the strip's left, and the
-- strip is sized + anchored for EVERY tracked buff. With four tracked and one missing,
-- the lone badge sits wherever its slot happens to be instead of on the anchor. In
-- combat that is the price of zero aura reads. OUT of combat the reads are legal, so:
-- ask each tracked buff "is any of your ids (every rank) on this unit?", put the
-- missing cells first (contiguous, tracked order) and size + anchor the strip for the
-- MISSING count, so LEFT / CENTER / RIGHT lay out around what is actually drawn.
--   * Present cells are NOT hidden: they sit after the missing ones, past the strip's
--     sized width. Their badge is pushed out of its clip window by the buff's own
--     button, so they draw nothing. If that buff drops IN combat, the read-free
--     mechanism still shows its badge -- right after the missing group, so the strip
--     is merely one cell off-centre until combat ends.
--   * No reset to fixed slots on entering combat, deliberately: fixed slots bring back
--     the very gaps this fixes, and the packed order already degrades gracefully. A
--     buff cast mid-combat leaves a gap where its badge was, until combat ends.
--   * ANY secret, failed or unanswerable read aborts the pass and leaves the current
--     layout untouched (fixed slots, or the last packed state).
--   * Repacks: UNIT_AURA on a roster unit (coalesced, 0.25s), and every out-of-combat
--     drive pass (roster / unit change / settings / leaving combat, which re-drives
--     every frame via UpdateAllMissingBuffIcons).
-- State lives on the frame (dfMissingTracked, dfMissingPackedCount) and on each cell
-- handle (dfMissingPresent). No per-event allocation: the pending sets and the answer
-- scratch are reused.
-- ============================================================
local MissingPack = { pending = {}, units = {}, scratch = {}, scheduled = false, DELAY = 0.25 }
DF._MissingPack = MissingPack   -- tests / debug

-- Is any id of this tracked entry on the unit? true / false, or nil = can't tell
-- (no API, an error, a secret answer). The paladin's own-blessing cell
-- (filter HELPFUL|PLAYER) only counts a blessing the player cast.
function MissingPack.present(unit, info)
    local api = C_UnitAuras and C_UnitAuras.GetUnitAuraBySpellID
    if type(api) ~= "function" then return nil end
    local ids = info[1]
    local list = type(ids) == "table"
    local ownOnly = info.filter ~= nil and info.filter:find("PLAYER", 1, true) ~= nil
    for i = 1, (list and #ids or 1) do
        local ok, aura = pcall(api, unit, list and ids[i] or ids)
        if not ok or (issecretvalue and issecretvalue(aura)) then return nil end
        if aura ~= nil then
            if type(aura) ~= "table" then return nil end
            if not ownOnly then return true end
            local mine = aura.isFromPlayerOrPlayerPet
            if issecretvalue and issecretvalue(mine) then return nil end
            if mine == nil then
                local src = aura.sourceUnit
                if issecretvalue and issecretvalue(src) then return nil end
                mine = src == "player" or src == "pet"
            end
            if mine then return true end
        end
    end
    return false
end

-- Answer every tracked entry into the scratch (index-aligned with tracked). Returns
-- the missing count + the scratch, or nil on the first unanswerable entry -- nothing
-- has been written to the cells yet, so an abort changes nothing.
function MissingPack.scan(unit, tracked)
    local answers, missing = MissingPack.scratch, 0
    for i = 1, #tracked do
        local p = MissingPack.present(unit, tracked[i])
        if p == nil then return nil end
        answers[i] = p
        if not p then missing = missing + 1 end
    end
    return missing, answers
end

-- Slot (0-based) for the cell at tracked index i: fixed unless the frame holds a
-- packed state with 0 < missing < n, then missing cells first and present after.
-- nextMissing / nextPresent are the running counters (the caller threads them).
function MissingPack.slot(i, present, packed, nextMissing, nextPresent)
    if not packed then return i - 1, nextMissing, nextPresent end
    if present then return nextPresent, nextMissing, nextPresent + 1 end
    return nextMissing, nextMissing + 1, nextPresent
end

-- Position every cell and size + anchor the strip for what it shows.
function MissingPack.place(frame, db, strip, tracked, cells)
    local n = #tracked
    local m = frame.dfMissingPackedCount
    local packed = m ~= nil and m > 0 and m < n
    local size = missingBadgeSizeFor(db)
    local pitch = missingPitchFor(db, size)
    local spill = missingAnimSpill(db, size)
    local nextMissing, nextPresent = 0, packed and m or 0
    for i = 1, n do
        local h = cells[tracked[i][2]]
        if h then
            local slot
            slot, nextMissing, nextPresent = MissingPack.slot(i, h.dfMissingPresent, packed, nextMissing, nextPresent)
            h:ClearAllPoints()
            -- Shift the (spill-enlarged) window left by the spill so the CENTRED badge
            -- still lands on the badge-pitch grid -- icon position unchanged, window grows.
            h:SetPoint("LEFT", strip, "LEFT", slot * pitch - spill, 0)
        end
    end
    layoutMissingStrip(frame, db, strip, packed and m or n)
end

-- Back to fixed slots (unit moved / cells rebuilt): the packed answers belonged to
-- the old unit or the old cells.
function MissingPack.reset(frame, db, strip, tracked, cells)
    if frame.dfMissingPackedCount == nil then return end
    frame.dfMissingPackedCount = nil
    if cells then
        for _, h in pairs(cells) do h.dfMissingPresent = nil end
        if strip and tracked then MissingPack.place(frame, db, strip, tracked, cells) end
    end
end

function MissingPack.packFrame(frame)
    local cells, tracked, strip = frame.missingFactory, frame.dfMissingTracked, frame.missingBuffStrip
    if not (cells and tracked and strip) or #tracked < 2 then return end
    if InCombatLockdown() then return end
    if frame.dfIsTestFrame or DF.testMode or DF.raidTestMode
        or (DF.AuraContainer and DF.AuraContainer._testMode) then return end
    local unit = frame.unit
    if not unit or not UnitExists(unit) then return end
    -- The API answers nil for a unit the client can't see (another map): that is
    -- "don't know", not "missing".
    if UnitIsVisible then
        local vis = UnitIsVisible(unit)
        if not vis or (issecretvalue and issecretvalue(vis)) then return end
    end
    local db = DF:GetFrameDB(frame)
    if not (db and db.missingBuffIconEnabled) then return end
    local missing, answers = MissingPack.scan(unit, tracked)
    if not missing then
        if DF:DebugActive("AURAROW") then
            DF:Debug("AURAROW", "missing buff: pack skipped on %s (an aura read was secret or failed)", tostring(unit))
        end
        return
    end
    local changed = frame.dfMissingPackedCount ~= missing
    for i = 1, #tracked do
        local h = cells[tracked[i][2]]
        if h and h.dfMissingPresent ~= answers[i] then
            h.dfMissingPresent = answers[i]
            changed = true
        end
    end
    if not changed then return end
    frame.dfMissingPackedCount = missing
    MissingPack.place(frame, db, strip, tracked, cells)
end

local function missingPackUnitFrame(frame)
    if frame.unit and MissingPack.units[frame.unit] then MissingPack.packFrame(frame) end
end

function MissingPack.flush()
    MissingPack.scheduled = false
    if not InCombatLockdown() then
        for frame in pairs(MissingPack.pending) do MissingPack.packFrame(frame) end
        if next(MissingPack.units) then
            if DF.IteratePartyFrames then DF:IteratePartyFrames(missingPackUnitFrame) end
            if DF.IterateRaidFrames then DF:IterateRaidFrames(missingPackUnitFrame) end
            if DF.IteratePinnedFrames then DF.IteratePinnedFrames(missingPackUnitFrame) end
        end
    end
    wipe(MissingPack.pending)
    wipe(MissingPack.units)
end

-- Queue a pack for a frame and/or every frame showing a unit. Out of combat only;
-- one coalesced pass per DELAY however many aura events land.
function MissingPack.request(frame, unit)
    if InCombatLockdown() then return end
    if frame then MissingPack.pending[frame] = true end
    if unit then MissingPack.units[unit] = true end
    if not MissingPack.scheduled then
        MissingPack.scheduled = true
        C_Timer.After(MissingPack.DELAY, MissingPack.flush)
    end
end

function MissingPack:OnUnitAura(_, unit)
    if unit and not InCombatLockdown() then MissingPack.request(nil, unit) end
end
if DF.RegisterRosterUnitEvent then
    DF:RegisterRosterUnitEvent(MissingPack, "UNIT_AURA", "OnUnitAura")
end

-- Drive the missing-buff strip for one frame. Mirrors the row drives: lazy create,
-- hide the legacy icon (no double render), guard visibility on the NON-aura state
-- (dead/offline/range/UnitCanAssist — the read-free mechanism only answers aura
-- presence), keep cells on the frame's unit, re-apply on a layout-version bump.
-- Non-aura visibility for the missing-buff strip: the badge must never claim
-- "missing" on a corpse / offline / out-of-range / unassistable unit. All
-- non-secret reads; range mirrors the legacy issecretvalue guard. DELIBERATE
-- change vs legacy: no UnitIsPlayer on GROUP frames — legacy excluded NPC group
-- members because its aura SCAN couldn't check them, but raid buffs are castable on
-- follower-dungeon NPCs (Krathe-verified) and the read-free widget works on any
-- assistable unit. Pets stay excluded (pet frames don't run this feature).
--
-- ☠☠ THE PLAYERS-ONLY TERM IS SCOPED TO PINNED FRAMES, AND MUST STAY THAT WAY.
-- It arrived unscoped and killed the feature outright in follower dungeons: every
-- party member there is an NPC, so the strip hid on all of them and showed only on
-- your own frame -- reported by Aur0r4 on 5.1.3 with a fresh profile, confirmed by
-- Krathe in a follower dungeon. The bug it was fixing is real but NARROWER than the
-- code it shipped as: a story-mode companion on a PINNED frame nagging about class
-- raid buffs nobody can give it, which is exactly how the changelog scoped it
-- ("(Pinned Frames) Story-mode NPC companions ..."). The paragraph above is the
-- older claim and it was the correct one; the unscoped term was added beneath it
-- without reconciling the two, so for a build the file argued with itself.
-- ⚠ Residual, accepted: a story companion occupying a real PARTY slot rather than a
-- pinned frame can still nag. A useless icon is cosmetic; a dead feature in every
-- follower dungeon is not.
--
-- ☠ SPLIT OUT of DriveMissingBuffFactory on purpose. The drive only runs from
-- RefreshFactoryRows, which fires on an aura-LAYOUT bump (a settings change) and
-- additionally bails in combat. Death is neither, so a companion dying mid-pull
-- left the badge asserting "missing Fortitude" on a corpse until the next
-- settings change or combat end — field-reported in a follower dungeon
-- (UnitIsDeadOrGhost was already true; nothing re-asked).
-- Unit-state changes call THIS instead: non-secret reads plus one SetShown on a
-- DF-owned strip, so it is combat-safe and a no-op when nothing changed.
function DF:RefreshMissingBuffVisibility(frame)
    if not frame then return end
    local strip = frame.missingBuffStrip
    if not strip then return end   -- feature never built on this frame

    local unit = frame.unit
    local visible
    if DF.AuraContainer and DF.AuraContainer._testMode then
        -- P5 preview: fabricated test units fail every unit API — visibility is
        -- the test panel's toggle (UpdateTestMissingBuff gates on it before
        -- calling). The badges show because missing containers stay DISABLED
        -- for the test session (the provider bounce skips them), so every
        -- group is empty and every badge sits parked in its window.
        visible = true
    else
        -- ☠ PLAYERS ONLY ON PINNED FRAMES (#1046/S7) — see the header. A story-mode
        -- companion passes every other term here (assistable, alive — and
        -- UnitIsConnected can read secret-truthy on such units, sailing through the
        -- `and` chain), so pinned NPCs nagged about buffs nobody can give them.
        -- ☠ DO NOT DROP THE isPinnedFrame SCOPE. Unscoped, this term hides the strip
        -- on every follower-dungeon party member, because they are all NPCs.
        visible = unit and UnitExists(unit)
            and (not frame.isPinnedFrame or UnitIsPlayer(unit))
            and not UnitIsDeadOrGhost(unit) and UnitIsConnected(unit)
            and not frame.isPetFrame and UnitCanAssist("player", unit)
        if visible then
            local inRange = frame.dfInRange
            if issecretvalue and issecretvalue(inRange) then
                visible = false
            elseif inRange == false then
                visible = false
            end
        end
    end
    visible = visible and true or false
    if frame.dfMissingStripShown ~= visible then
        frame.dfMissingStripShown = visible
        strip:SetShown(visible)
    end
end

function DF:DriveMissingBuffFactory(frame, db)

    local strip = frame.missingBuffStrip
    local cells = frame.missingFactory

    -- Feature off -> hide the strip (keep the cells; cheap re-show on re-enable).
    if not db.missingBuffIconEnabled then
        if strip and frame.dfMissingStripShown ~= false then
            strip:Hide()
            frame.dfMissingStripShown = false
        end
        return
    end

    -- Lazy strip + cells; recreate the cells when the tracked set changes (rare:
    -- settings toggle / class-detection flip). Handle creation is combat-guarded
    -- inside the factory (defers the container build to regen).
    local tracked = missingTrackedBuffs(db, frame.unit)
    if #tracked == 0 then
        -- Nothing to track (no manual buffs checked / class has no raid buff):
        -- drop any stale cells and keep the strip hidden.
        if cells then
            for _, h in pairs(cells) do h:Destroy() end
            frame.missingFactory = nil
            frame.missingFactorySig = nil
        end
        frame.dfMissingTracked = nil
        frame.dfMissingPackedCount = nil
        if strip and frame.dfMissingStripShown ~= false then
            strip:Hide()
            frame.dfMissingStripShown = false
        end
        return
    end
    -- Badge size is NOT in the signature: it hot-applies through h:SetBadgeSize
    -- (live group-layout mutator + our frames) in the version-gated block below —
    -- a size slider drag must never recreate containers (per-tick churn).
    local badgeSize = missingBadgeSizeFor(db)
    local sig = missingFactorySig(tracked)
    if not strip then
        strip = CreateFrame("Frame", nil, frame.contentOverlay or frame)
        frame.missingBuffStrip = strip
        frame.dfMissingStripShown = nil
    end
    if not cells or frame.missingFactorySig ~= sig then
        -- The one destructive edge in this row: every cell is destroyed and the set
        -- rebuilt. Worth seeing, and it only fires when the tracked-buff set moves.
        if DF:DebugActive("AURAROW") then
            DF:Debug("AURAROW", "missing buff: REBUILD cells - sig %s -> %s (%s)",
                tostring(frame.missingFactorySig), tostring(sig),
                cells and "replacing existing" or "first build")
        end
        if cells then
            for _, h in pairs(cells) do h:Destroy() end
        end
        cells = {}
        frame.missingFactory = cells
        frame.missingFactorySig = sig
        frame.dfMissingPackedCount = nil   -- new cells start on fixed slots; the pack below re-reads
        frame.dfMissingFactoryVersion = DF.auraLayoutVersion or 0
        local spill = missingAnimSpill(db, badgeSize)
        -- pp: whole-pixel cell pitch in the STRIP's scaled space (the strip carries
        -- missingBuffIconScale), else cells 2+ accumulate fractional offsets and
        -- their badge borders render uneven while cell 1's are clean.
        local pitch = missingPitchFor(db, badgeSize)
        for i = 1, #tracked do
            local info = tracked[i]
            local cellCfg = buildMissingCellConfig(info, frame.unit, badgeSize)
            cellCfg.badge.spill = spill   -- transparent room for the border animation to spill outside the icon
            local h = DF.AuraContainer:Create(strip, cellCfg)
            if h then
                h:ClearAllPoints()
                -- Shift the (spill-enlarged) window left by the spill so the CENTRED badge
                -- still lands on the badge-pitch grid — icon position unchanged, window grows.
                h:SetPoint("LEFT", strip, "LEFT", (i - 1) * pitch - spill, 0)
                styleMissingBadge(h, db, frame, info)
                cells[info[2]] = h
            end
        end
        layoutMissingStrip(frame, db, strip, #tracked)
    end

    -- The list the packing pass (#1149) answers against; the cells are keyed off it.
    frame.dfMissingTracked = tracked

    -- Non-aura visibility (corpse / offline / out-of-range / unassistable).
    -- Owned by RefreshMissingBuffVisibility so unit-state changes can re-apply
    -- it without coming through this drive — see the note on that function.
    DF:RefreshMissingBuffVisibility(frame)

    local unit = frame.unit

    -- Keep cells on the frame's unit (roster churn); refresh the border spec with
    -- the new unit's class/role colour. Combat: SetUnit self-defers in the factory.
    local trackedByKey
    for key, h in pairs(cells) do
        if h:GetUnit() ~= unit then
            h:SetUnit(unit)
            if not trackedByKey then
                trackedByKey = {}
                for i = 1, #tracked do trackedByKey[tracked[i][2]] = tracked[i] end
            end
            if trackedByKey[key] then styleMissingBadge(h, db, frame, trackedByKey[key]) end
        end
    end
    -- The packed order (#1149) answered for the OLD unit: back to fixed slots (legal in
    -- combat -- plain DF frames), and the request below re-packs once out of combat.
    if trackedByKey then MissingPack.reset(frame, db, strip, tracked, cells) end

    -- Re-apply settings on a layout-version bump only, in combat too (see the buff drive).
    -- Size hot-applies per cell (window/badge/cell mutators) + cells re-space.
    local ver = DF.auraLayoutVersion or 0
    if frame.dfMissingFactoryVersion ~= ver then
        frame.dfMissingFactoryVersion = ver
        local spill = missingAnimSpill(db, badgeSize)
        for i = 1, #tracked do
            local info = tracked[i]
            local h = cells[info[2]]
            if h then
                if h.SetBadgeSize then h:SetBadgeSize(badgeSize, badgeSize) end
                -- Live-apply the animation spill (grows window/push, re-centres badge) with
                -- no teardown, so a slider drag re-flows the spill without restarting the anim.
                if h.SetBadgeSpill then h:SetBadgeSpill(spill) end
                styleMissingBadge(h, db, frame, info)
            end
        end
        -- Re-space the cells + strip, keeping the packed order if there is one.
        MissingPack.place(frame, db, strip, tracked, cells)
    end

    -- Out of combat: re-pack around what is actually missing (#1149). Coalesced, and
    -- a no-op in combat / test mode / with a single tracked buff.
    if #tracked > 1 then MissingPack.request(frame) end
end

-- Immediately re-drive the factory rows on every active frame (out of combat).
-- The drives normally run inside the aura update cycle, so a GUI layout change —
-- which only bumps auraLayoutVersion — would otherwise apply "one aura event late"
-- (the live slider lag). Called from DF:InvalidateAuraLayout right after the bump.
-- Cheap when nothing changed: each drive is version-gated and its ApplyStyle path
-- uses the container's live layout mutators (no rebuild).
local function driveFactoryRowsNow(frame)
    if not frame or not frame.unit then return end
    local db = DF:GetFrameDB(frame)
    if not db then return end
    if db.showBuffs and DF:UseFactoryForBuffs(frame, db) then
        DF:DriveBuffFactory(frame, db)
    end
    if db.showDebuffs and DF:UseFactoryForDebuffs(frame, db) then
        DF:DriveDebuffFactory(frame, db)
    end
    if db.defensiveIconEnabled and DF:UseFactoryForDefensive(frame, db) then
        DF:DriveDefensiveFactory(frame, db)
    end
    if db.missingBuffIconEnabled and DF:UseFactoryForMissingBuff(frame, db) then
        DF:DriveMissingBuffFactory(frame, db)
    end
    -- Un-gated on the enable setting: the drive tears its container down when the
    -- overlay is off, so a GUI disable applies on this pass rather than one late.
    if DF.UseFactoryForDispelOverlay and DF:UseFactoryForDispelOverlay(frame, db) then
        DF:DriveDispelOverlayFactory(frame, db)
    end
    -- Aura Designer factory sync: AD otherwise re-syncs on the next aura event only,
    -- so a Filter Designer edit (which bumps auraLayoutVersion) would leave filter-
    -- group containers one event stale. The sync is cheap when nothing changed
    -- (sig-compare walk) — same gating as UpdateAuras_Enhanced.
    -- Unlike the drives above, the sync has no version latch of its own: it re-walks its
    -- signatures every time. Skipped when this frame was already synced at the current
    -- version for this unit -- a layout switch's own sweep has always done so a frame earlier.
    -- ☠ THE "IS ME" ANSWER IS THE THIRD KEY. A roster reshuffle can point the SAME raidN token
    -- at a different player, you included, and Only on My Frame blocks then belong on a
    -- different frame. Version and unit both read unchanged, so without this key the sync is
    -- skipped and the reminder stays on whoever now holds your old token.
    local ADF = DF.AuraDesigner and DF.AuraDesigner.Factory
    if DF.IsAuraDesignerEnabled and DF:IsAuraDesignerEnabled(frame)
        and ADF
        and DF.UseFactoryForAD and DF:UseFactoryForAD(frame, db)
        and not (frame.dfADSyncVer == DF.auraLayoutVersion and frame.dfADSyncUnit == frame.unit
            and (not ADF.ADGate or frame.dfADSyncMe == ADF.ADGate.frameIsMe(frame))) then
        DF.AuraDesigner.Factory:SyncFrame(frame)
    end
end
-- One frame's rows, for a frame the walk below doesn't reach.
DF.DriveFactoryRowsNow = driveFactoryRowsNow

-- DEBOUNCED to one pass per frame-render: GUI callbacks often bump the version
-- several times in one click (Invalidate + UpdateAllFrames chains), and slider
-- drags fire per tick — coalescing keeps a 40-man raid drag at one drive pass
-- per rendered frame instead of one per callback. The 0-delay timer re-checks
-- combat when it fires (timers can land after lockdown re-engages).
local factoryRefreshQueued = false
function DF:RefreshFactoryRows()
    if factoryRefreshQueued then return end
    if not (DF.AuraContainer and DF.AuraContainer.IsSupported and DF.AuraContainer.IsSupported()) then return end
    factoryRefreshQueued = true
    C_Timer.After(0, function()
        factoryRefreshQueued = false
        -- Drives every frame NOW, in combat too: waiting for each frame's next UNIT_AURA
        -- left a quiet frame half-applied (a disabled Defensive Icons row hidden at once
        -- while the buff row kept claiming its defensives). Restyles that cannot land while
        -- auras are secret are held back by the engine itself.
        if DF.IteratePartyFrames then DF:IteratePartyFrames(driveFactoryRowsNow) end
        if DF.IterateRaidFrames then DF:IterateRaidFrames(driveFactoryRowsNow) end
        -- Pinned frames were skipped here and "caught up on their next aura
        -- event" — which for a quiet unit is minutes away, so GUI edits looked
        -- inert on pinned sets until something else moved (#1046). Same drive,
        -- same version gates; cheap when nothing changed.
        if DF.PinnedFrames and DF.PinnedFrames.ForEachActiveFrame then
            DF.PinnedFrames:ForEachActiveFrame(driveFactoryRowsNow)
        end
        -- Group pet frames carry their own buff/debuff rows with pet-specific
        -- placement (Frames/Pets.lua PET AURA ROWS); their filters and looks follow
        -- the main rows, so the same edits re-drive them -- preview pets included.
        if DF.RefreshPetAuras then DF:RefreshPetAuras() end
    end)
end

function DF:UpdateAuras_Enhanced(frame)
    if not frame or not frame.unit then return end

    -- ☠ PERF TEST: the enableAuras flag is folded into UseFactoryForBuffs /
    -- UseFactoryForDebuffs, NOT early-returned here. On 12.1 the container is
    -- Blizzard-driven: once built it renders and self-updates from the sealed
    -- side, so skipping THIS function stops our decisions but not the auras.
    -- Turning the flag off has to reach the "factory inactive -> hide the
    -- container" path below, which is what actually takes them off the frame.
    -- (This early-returned for the whole of v4/v5-alpha, which is why the
    -- checkbox looked inert and freed no memory.)

    -- Use raid DB for raid frames, party DB for party frames
    local db = DF:GetFrameDB(frame)

    -- Factory buff row. Compute once. If a container was built but the factory path is no
    -- longer active (test mode, or showBuffs off), hide it via its plain anchor frame
    -- (combat-safe, queues no backend op) so it can't double up. DriveBuffFactory re-shows
    -- it when it drives.
    -- ☠ SetIntentShown, never GetFrame():Hide(). A raw hide leaves the handle's intent
    -- reading "wants shown", and the identity-gate sweep (target change, roster, loading
    -- screens) re-shows the disabled row with live auras in it. Intent survives sweeps.
    local buffFactoryActive = db.showBuffs and DF:UseFactoryForBuffs(frame, db)
    if frame.buffFactory and not buffFactoryActive then
        frame.buffFactory:SetIntentShown(false)
        frame.dfBuffFactoryShown = false   -- keep DriveBuffFactory's shown-cache coherent
    end
    local debuffFactoryActive = db.showDebuffs and DF:UseFactoryForDebuffs(frame, db)
    if frame.debuffFactory and not debuffFactoryActive then
        frame.debuffFactory:SetIntentShown(false)
        frame.dfDebuffFactoryShown = false
    end
    -- Missing-buff strip mirror: hide it when the factory path goes inactive (test
    -- mode enter / feature off) so the legacy/test render can't double up.
    local missingFactoryActive = db.missingBuffIconEnabled and DF:UseFactoryForMissingBuff(frame, db)
    if frame.missingBuffStrip and not missingFactoryActive and frame.dfMissingStripShown then
        frame.missingBuffStrip:Hide()
        frame.dfMissingStripShown = false
    end

    -- Aura Designer runs when enabled; standard buffs can coexist if showBuffs is on.
    local adEnabled = DF:IsAuraDesignerEnabled(frame)
    if adEnabled then
        -- Run AD engine (indicators, frame effects, etc.). The native factory bridge
        -- (DF.AuraDesigner.Factory) owns AD when DF:UseFactoryForAD is true; that gate is
        -- false only without the aura container or in test mode, where nothing runs here.
        if DF.AuraDesigner and DF.AuraDesigner.Factory and DF:UseFactoryForAD(frame, db) then
            DF.AuraDesigner.Factory:SyncFrame(frame)
        end

    end


    -- Buff display: the native container renders the row (Blizzard-driven).
    -- Shown when: AD is off, OR AD is on with showBuffs enabled (coexistence)
    if (not adEnabled or db.showBuffs) and buffFactoryActive then
        DF:DriveBuffFactory(frame, db)
    end

    -- Debuff display (always runs — AD doesn't manage debuffs)
    if debuffFactoryActive then
        DF:DriveDebuffFactory(frame, db)
    end
end

-- ============================================================
-- INITIALIZATION
-- ============================================================

local OriginalUpdateAuras = nil
local enhancedAurasInitialized = false

local function InitializeEnhancedAuras()
    if enhancedAurasInitialized then return end

    -- Replace UpdateAuras with enhanced version
    if DF.UpdateAuras and not OriginalUpdateAuras then
        OriginalUpdateAuras = DF.UpdateAuras
        DF.UpdateAuras = DF.UpdateAuras_Enhanced
    elseif not DF.UpdateAuras then
        -- DF.UpdateAuras doesn't exist yet - define it directly
        DF.UpdateAuras = DF.UpdateAuras_Enhanced
    end

    enhancedAurasInitialized = true

end

-- ============================================================
-- CRITICAL: Initialize synchronously, not with delay!
-- During combat reload, delayed initialization would fire AFTER combat
-- lockdown re-establishes, causing UpdateAuras to use the old (non-cached)
-- version instead of the Blizzard-cache-based enhanced version.
-- ============================================================
InitializeEnhancedAuras()

-- ============================================================
-- SAFEGUARD: Ensure enhanced version is used even if Icons.lua
-- loads after Auras.lua (shouldn't happen, but be defensive)
-- ============================================================
local auraInitFrame = CreateFrame("Frame")
auraInitFrame:RegisterEvent("ADDON_LOADED")
auraInitFrame:SetScript("OnEvent", function(self, event, arg1)
    if arg1 == "DandersFrames" then
        -- Double-check that enhanced version is active
        if DF.UpdateAuras ~= DF.UpdateAuras_Enhanced then
            if DF.UpdateAuras then
                OriginalUpdateAuras = DF.UpdateAuras
            end
            DF.UpdateAuras = DF.UpdateAuras_Enhanced
        end
        self:UnregisterEvent("ADDON_LOADED")
    end
end)

-- ============================================================
-- HIDE/SHOW BLIZZARD RAID FRAMES
-- Blizzard mode: hide containers, strip events but keep UNIT_AURA
-- Direct mode: fully disable frames (unregister ALL events,
--   reparent party frames to a hidden parent)
-- ============================================================

-- Track if we've installed hooks (only do once)
local blizzardHooksInstalled = false

-- Track which frames have been stripped so we can restore them
local strippedFrames = {}

-- Track frames that have been reparented to the hidden frame
local reparentedFrames = {}

-- Blizzard frames WE hid (alpha / scale / Hide). The "show" side of the visibility
-- pass only touches frames in here: restoring unconditionally overwrote Blizzard's
-- own state on every pass -- Edit Mode's party Frame Size (PartyFrame scale, bug
-- #1127) and the raid frames' out-of-range alpha (flicker + FPS drop, bug #1126).
local dfHiddenFrames = {}

-- Hidden parent frame for fully disabling Blizzard frames
local blizzardHiddenParent = CreateFrame("Frame")
blizzardHiddenParent:Hide()

-- ☠ (Removed) DF.blizzardFramesFullyDisabled, "track if Direct-mode full disable is
-- active". Assigned here and recomputed once further down, read NOWHERE in either
-- addon -- a flag named like a live gate that gated nothing. The expression feeding
-- it was vestigial too: both directMode locals were hardcoded true ("direct is the
-- only aura source (4.6.1)"), so it reduced to hidePartyFrames or hideRaidFrames.

-- Function to strip events from a Blizzard unit frame
-- fullDisable=true: unregister ALL events (Direct mode, no Blizzard aura data needed)
-- fullDisable=false: keep UNIT_AURA + combat events (Blizzard mode, need aura cache)
local function StripUnitFrameEvents(frame, fullDisable)
    if not frame then return end
    local unit = frame.unit
    if unit then
        pcall(function()
            frame:UnregisterAllEvents()
            if not fullDisable then
                -- Re-register UNIT_AURA so Blizzard's aura cache keeps updating
                frame:RegisterUnitEvent("UNIT_AURA", unit)
                -- Keep combat events for proper updates
                frame:RegisterEvent("PLAYER_REGEN_ENABLED")
                frame:RegisterEvent("PLAYER_REGEN_DISABLED")
            end
        end)
        strippedFrames[frame] = true
    end
end

-- Reparent a frame to the hidden parent (fully removes it from the visual tree)
local function ReparentToHidden(frame)
    if not frame then return end
    if InCombatLockdown() then return end
    pcall(function()
        if frame.GetParent then
            reparentedFrames[frame] = frame:GetParent()
        end
        frame:SetParent(blizzardHiddenParent)
        frame:Hide()
    end)
end

-- Restore a reparented frame back to its original parent
local function RestoreParent(frame)
    if not frame then return end
    if InCombatLockdown() then return end
    local originalParent = reparentedFrames[frame]
    if originalParent then
        pcall(function()
            frame:SetParent(originalParent)
        end)
        reparentedFrames[frame] = nil
    end
end

-- ★ SHARED WITH OTHER MODULES. The three helpers above, for any code that hides a
-- Blizzard frame of its own, so there is one implementation and one record of what
-- was stripped and reparented:
--   DF.BlizzardHide.StripEvents(frame, fullDisable)  -- needs frame.unit; see above
--   DF.BlizzardHide.Reparent(frame)                  -- out of combat only
--   DF.BlizzardHide.Restore(frame)                   -- back to the recorded parent
-- Claim the frame first (DF:ClaimBlizzardFrame, Core.lua) when DandersFrames has
-- handling of its own for it.
DF.BlizzardHide = DF.BlizzardHide or {}
DF.BlizzardHide.StripEvents = StripUnitFrameEvents
DF.BlizzardHide.Reparent = ReparentToHidden
DF.BlizzardHide.Restore = RestoreParent

-- Function to restore all events on a frame (call Blizzard's setup function)
local function RestoreUnitFrameEvents(frame)
    if not frame then return end
    if not strippedFrames[frame] then return end

    -- Restore parent first if it was reparented
    RestoreParent(frame)

    pcall(function()
        -- Call Blizzard's function to restore all events
        if CompactUnitFrame_UpdateUnitEvents then
            CompactUnitFrame_UpdateUnitEvents(frame)
        end
    end)
    strippedFrames[frame] = nil
end

-- Install hooks once to intercept Blizzard's event registration
local function InstallBlizzardHooks()
    if blizzardHooksInstalled then return end
    
    -- Hook CompactUnitFrame_UpdateUnitEvents to strip events but keep UNIT_AURA
    if CompactUnitFrame_UpdateUnitEvents then
        hooksecurefunc("CompactUnitFrame_UpdateUnitEvents", function(frame)
            -- Only strip events if we're hiding Blizzard frames
            local raidDb = DF:GetRaidDB()
            local partyDb = DF:GetDB()
            local shouldStrip = false
            
            if frame.unit then
                if frame.unit:match("^raid") and raidDb.hideBlizzardRaidFrames then
                    shouldStrip = true
                elseif frame.unit:match("^party") and partyDb.hideBlizzardPartyFrames then
                    shouldStrip = true
                elseif frame.unit == "player" and partyDb.hideBlizzardPartyFrames then
                    shouldStrip = true
                end
            end
            
            if shouldStrip then
                -- In Direct mode, fully disable (no events at all)
                local isDirectMode = false
                if frame.unit then
                    if frame.unit:match("^raid") then
                        isDirectMode = true
                    else
                        isDirectMode = true
                    end
                end
                StripUnitFrameEvents(frame, isDirectMode)
            end
        end)
    end

    -- Hook side menu frames to forcibly re-hide when Blizzard re-shows them
    -- SetAlpha(0) alone is insufficient — Blizzard code resets alpha on various events
    local function ShouldHideSideMenu()
        -- Always hide side menu when solo — it's a party/raid UI element
        if not IsInGroup() and not IsInRaid() then return true end
        local raidDb = DF:GetRaidDB()
        local partyDb = DF:GetDB()
        if not raidDb or not partyDb then return false end
        if IsInRaid() then
            return raidDb.hideBlizzardRaidFrames and not raidDb.showBlizzardSideMenu
        else
            return partyDb.hideBlizzardPartyFrames and not partyDb.showBlizzardSideMenu
        end
    end

    local function ForceHideSideMenuFrame(frame)
        if not frame then return end
        -- Recorded so the visibility pass shows it again once the menu should be back
        dfHiddenFrames[frame] = true
        pcall(function()
            if not InCombatLockdown() then
                frame:Hide()
            else
                frame:SetAlpha(0)
            end
        end)
    end

    if CompactRaidFrameManager then
        hooksecurefunc(CompactRaidFrameManager, "Show", function()
            if ShouldHideSideMenu() then
                ForceHideSideMenuFrame(CompactRaidFrameManager)
            end
        end)
        if CompactRaidFrameManager.displayFrame then
            hooksecurefunc(CompactRaidFrameManager.displayFrame, "Show", function()
                if ShouldHideSideMenu() then
                    ForceHideSideMenuFrame(CompactRaidFrameManager.displayFrame)
                end
            end)
        end
    end

    blizzardHooksInstalled = true
end

function DF:UpdateBlizzardFrameVisibility()
    local partyDb = DF:GetDB()
    local raidDb = DF:GetRaidDB()

    -- Separate settings for party and raid frames
    local hidePartyFrames = partyDb.hideBlizzardPartyFrames
    local hideRaidFrames = raidDb.hideBlizzardRaidFrames

    -- ⚠ THESE TWO LOCALS STAY. They look like leftovers -- both hardcoded true -- but they
    -- are read five more times further down this same function: two `hidePartyFrames and
    -- partyDirectMode` guards and three StripUnitFrameEvents(frame, ...) calls, where the
    -- value is the `fullDisable` argument. Delete them and those resolve as nil GLOBALS: the
    -- guards silently go false and the strip calls flip to fullDisable = false, leaving
    -- UNIT_AURA registered on frames that should be fully disabled.
    local partyDirectMode = true -- direct is the only aura source (4.6.1)
    local raidDirectMode = true

    -- Side menu visibility - hide when solo, respect setting when grouped
    local showSideMenu
    if not IsInGroup() and not IsInRaid() then
        showSideMenu = false
    elseif IsInRaid() then
        showSideMenu = raidDb.showBlizzardSideMenu
    else
        showSideMenu = partyDb.showBlizzardSideMenu
    end
    
    -- Install hooks if we're hiding frames
    if hidePartyFrames or hideRaidFrames then
        InstallBlizzardHooks()
    end
    
    -- Alpha-only hide. Showing only undoes OUR hide -- a frame we never hid keeps
    -- whatever alpha Blizzard gave it (range fade, Edit Mode opacity).
    local function SafeHideFrame(frame, hide)
        if not frame or not frame.SetAlpha then return end
        if hide then
            dfHiddenFrames[frame] = true
            pcall(frame.SetAlpha, frame, 0)
        elseif dfHiddenFrames[frame] then
            dfHiddenFrames[frame] = nil
            pcall(frame.SetAlpha, frame, 1)
        end
    end

    local function SafeScaleContainer(frame, hide)
        if not frame then return end
        if InCombatLockdown() then return end
        if hide then
            dfHiddenFrames[frame] = true
            pcall(function()
                frame:SetAlpha(0)
                frame:SetScale(0.001)
            end)
        elseif dfHiddenFrames[frame] then
            dfHiddenFrames[frame] = nil
            pcall(function()
                frame:SetAlpha(1)
                -- Let Edit Mode put its own Frame Size back (PartyFrame scale is
                -- FrameSize/100); plain 1 only if that isn't available.
                local restored = frame == PartyFrame and frame.UpdateSystemSettingFrameSize
                    and pcall(frame.UpdateSystemSettingFrameSize, frame)
                if not restored then
                    frame:SetScale(1)
                end
            end)
        end
    end
    
    local function HideSelectionHighlights(frame)
        if not frame then return end
        pcall(function()
            if frame.selectionHighlight and frame.selectionHighlight.SetShown then
                frame.selectionHighlight:SetShown(false)
            end
            if frame.selectionIndicator and frame.selectionIndicator.SetShown then
                frame.selectionIndicator:SetShown(false)
            end
        end)
    end
    
    -- Hide/show the main container frames (raid-style)
    SafeScaleContainer(CompactRaidFrameContainer, hideRaidFrames)
    
    -- Handle CompactPartyFrame (raid-style party frames)
    if CompactPartyFrame then
        -- (title is handled with the side menu below, which decides its final alpha)
        SafeHideFrame(CompactPartyFrame, hidePartyFrames)
        SafeHideFrame(CompactPartyFrame.borderFrame, hidePartyFrames)
        if hidePartyFrames then
            HideSelectionHighlights(CompactPartyFrame)
        end
    end
    
    -- Handle traditional portrait-style party frames
    if hidePartyFrames and partyDirectMode then
        -- Direct mode: fully disable (reparent to hidden frame)
        ReparentToHidden(PartyFrame)
    else
        RestoreParent(PartyFrame)
        SafeScaleContainer(PartyFrame, hidePartyFrames)
    end

    -- Handle individual traditional party member frames (PartyMemberFrame1-4)
    for i = 1, 4 do
        local frame = _G["PartyMemberFrame" .. i]
        if frame then
            if hidePartyFrames and partyDirectMode then
                ReparentToHidden(frame)
            else
                RestoreParent(frame)
                SafeHideFrame(frame, hidePartyFrames)
                SafeHideFrame(_G["PartyMemberFrame" .. i .. "PetFrame"], hidePartyFrames)
                SafeHideFrame(_G["PartyMemberFrame" .. i .. "BuffFrame"], hidePartyFrames)
                SafeHideFrame(_G["PartyMemberFrame" .. i .. "DebuffFrame"], hidePartyFrames)
            end
        end
    end

    -- Handle individual compact party member frames
    for i = 1, 5 do
        local frame = _G["CompactPartyFrameMember" .. i]
        if frame then
            if hidePartyFrames then
                SafeHideFrame(frame, true)
                HideSelectionHighlights(frame)
                StripUnitFrameEvents(frame, partyDirectMode)
            else
                -- Restore events when showing
                RestoreUnitFrameEvents(frame)
            end
        end
    end
    
    -- Handle raid frames
    for i = 1, 40 do
        local frame = _G["CompactRaidFrame" .. i]
        if frame then
            SafeHideFrame(frame, hideRaidFrames)
            if hideRaidFrames then
                HideSelectionHighlights(frame)
                StripUnitFrameEvents(frame, raidDirectMode)
            else
                -- Restore events when showing
                RestoreUnitFrameEvents(frame)
            end
        end
    end

    for group = 1, 8 do
        for member = 1, 5 do
            local frame = _G["CompactRaidGroup" .. group .. "Member" .. member]
            if frame then
                SafeHideFrame(frame, hideRaidFrames)
                if hideRaidFrames then
                    HideSelectionHighlights(frame)
                    StripUnitFrameEvents(frame, raidDirectMode)
                else
                    -- Restore events when showing
                    RestoreUnitFrameEvents(frame)
                end
            end
        end
        -- Also hide group headers
        local groupFrame = _G["CompactRaidGroup" .. group]
        SafeHideFrame(groupFrame, hideRaidFrames)
    end
    
    -- Force hide/show a frame using actual Hide()/Show() outside combat,
    -- falling back to SetAlpha inside combat to avoid taint.
    -- The hooks on Show() only re-hide when ShouldHideSideMenu() is true,
    -- so calling Show() here is safe — if we're showing, the setting is on
    -- and the hook will be a no-op.
    -- Showing only undoes OUR hide: an unconditional Show() every pass popped frames
    -- Blizzard keeps hidden on purpose (e.g. the Edit Mode party side panel).
    local function ForceHideShow(frame, hide)
        if not frame then return end
        local inCombat = InCombatLockdown()
        if hide then
            dfHiddenFrames[frame] = true
            pcall(function()
                if inCombat then
                    frame:SetAlpha(0)
                else
                    frame:Hide()
                end
            end)
        elseif dfHiddenFrames[frame] then
            pcall(function()
                frame:SetAlpha(1)
                if not inCombat then frame:Show() end
            end)
            -- In combat only the alpha came back; keep the record so the next
            -- out-of-combat pass (PLAYER_REGEN_ENABLED) does the Show().
            if not inCombat then dfHiddenFrames[frame] = nil end
        end
    end

    -- Handle raid frame manager
    if CompactRaidFrameManager then
        local sideMenuVisible = showSideMenu or not hideRaidFrames

        SafeHideFrame(CompactRaidFrameManager.container, hideRaidFrames)
        SafeHideFrame(CompactRaidFrameManager.toggleButton, hideRaidFrames)

        -- Handle the display frame (side panel with settings/pings) separately
        -- Use actual Hide() to prevent Blizzard from re-showing via alpha resets
        ForceHideShow(CompactRaidFrameManager.displayFrame, not sideMenuVisible)

        -- The main manager frame itself
        ForceHideShow(CompactRaidFrameManager, not sideMenuVisible)
    end

    -- Handle the side menu elements for party frames
    local partySideMenuVisible = showSideMenu or not hidePartyFrames

    if CompactPartyFrame then
        SafeHideFrame(CompactPartyFrame.title, not partySideMenuVisible)
        ForceHideShow(CompactPartyFrame.dropdown, not partySideMenuVisible)
        ForceHideShow(CompactPartyFrame.menuButton, not partySideMenuVisible)
    end

    if PartyFrame then
        ForceHideShow(PartyFrame.DropdownButton, not partySideMenuVisible)
        SafeHideFrame(PartyFrame.PartyMemberFrameDropDown, not partySideMenuVisible)
    end

    if EditModeManagerFrame and EditModeManagerFrame.PartyFramesSidePanel then
        ForceHideShow(EditModeManagerFrame.PartyFramesSidePanel, not partySideMenuVisible)
    end
end

-- One-shot HARD disable of Blizzard's compact raid/party system.
-- UpdateBlizzardFrameVisibility above only alpha-hides the
-- frames and strips per-frame events reactively — the CompactRaidFrameManager
-- (Raid Utility) keeps running its roster/layout work and the container keeps its
-- own events. This kills all of that once, at load, out of combat:
--   * UIParent's GROUP_ROSTER_UPDATE (drives UpdateRaidAndPartyFrames)
--   * CompactRaidFrameContainer / CompactPartyFrame event registration
--   * the CompactRaidFrameManager itself (unregister + reparent to a hidden frame
--     + tell Blizzard's own setting it should not show)
-- It is IRREVERSIBLE without a /reload, which is why the toggles now prompt for
-- one. Skipped entirely when the user keeps the Blizzard side menu (Raid Utility),
-- since that IS the manager — that case keeps the lighter alpha-hide behaviour.
-- Runs once (DF.blizzardHardDisabled); combat defers it to the next call (the
-- event handler below fires it again on PLAYER_REGEN_ENABLED).
function DF:HardDisableBlizzardFrames()
    if DF.blizzardHardDisabled then return true end
    if InCombatLockdown() then return false end

    local partyDb = DF.GetDB and DF:GetDB()
    local raidDb  = DF.GetRaidDB and DF:GetRaidDB()
    if not (partyDb and raidDb) then return false end

    local hideParty = partyDb.hideBlizzardPartyFrames
    local hideRaid  = raidDb.hideBlizzardRaidFrames
    -- Nothing to disable, or the user wants the Blizzard side menu (the manager) —
    -- either way, don't hard-disable. Mark done so we stop re-checking.
    if not (hideParty or hideRaid)
        or raidDb.showBlizzardSideMenu or partyDb.showBlizzardSideMenu then
        DF.blizzardHardDisabled = true
        return true
    end

    pcall(function()
        -- Stops Blizzard's UIParent from running UpdateRaidAndPartyFrames. That
        -- handler drives BOTH the party and raid default frames, so only drop it
        -- when both are disabled — otherwise a party-only disable would break the
        -- Blizzard raid frames the user still wants (and vice versa).
        if hideParty and hideRaid then
            UIParent:UnregisterEvent("GROUP_ROSTER_UPDATE")
        end

        if hideRaid then
            -- The ping mirror (Features/PingMirror.lua) reads pings off Blizzard's
            -- hidden compact frames, and in a raid those frames only get units while
            -- CompactRaidFrameContainer still hears roster events. Its TryUpdate has
            -- no visibility gate, so leaving the events on is enough, at the cost of
            -- Blizzard laying out its hidden raid frames in the background.
            local keepContainer = partyDb.pingIconEnabled or raidDb.pingIconEnabled
            if CompactRaidFrameContainer and not keepContainer then
                CompactRaidFrameContainer:UnregisterAllEvents()
                -- Irreversible this session; enabling the ping icon later prompts a reload.
                DF.blizzardContainerKilled = true
            end
            if CompactRaidFrameManager then
                CompactRaidFrameManager:UnregisterAllEvents()
                CompactRaidFrameManager:SetParent(blizzardHiddenParent)
            end
            if CompactRaidFrameManager_SetSetting then
                CompactRaidFrameManager_SetSetting("IsShown", "0")
            end
        end

        if hideParty and CompactPartyFrame then
            CompactPartyFrame:UnregisterAllEvents()
        end
    end)

    DF.blizzardHardDisabled = true
    return true
end

-- Apply visibility on load and when group changes
local blizzFrameEventHandler = CreateFrame("Frame")
blizzFrameEventHandler:RegisterEvent("PLAYER_ENTERING_WORLD")
blizzFrameEventHandler:RegisterEvent("GROUP_ROSTER_UPDATE")
blizzFrameEventHandler:RegisterEvent("PLAYER_REGEN_ENABLED")
blizzFrameEventHandler:RegisterEvent("PLAYER_TARGET_CHANGED")
blizzFrameEventHandler:RegisterEvent("RAID_ROSTER_UPDATE")
blizzFrameEventHandler:RegisterEvent("PARTY_MEMBER_ENABLE")
blizzFrameEventHandler:RegisterEvent("PARTY_MEMBER_DISABLE")

-- Coalesce rapid-fire events into a single deferred update to prevent
-- the multiple timer callbacks from fighting each other and causing flicker
local blizzVisibilityPending = false

blizzFrameEventHandler:SetScript("OnEvent", function(self, event)
    -- One-shot hard disable of the Blizzard compact system (self-guarded; a no-op
    -- once done). Deferred by combat, so PLAYER_REGEN_ENABLED retries it here. The
    -- reactive visibility pass below still runs to hide the actual frames.
    if DF.HardDisableBlizzardFrames then DF:HardDisableBlizzardFrames() end

    if event == "GROUP_ROSTER_UPDATE" then
        if DF.RosterDebugEvent then DF:RosterDebugEvent("Auras.lua(visibility):GROUP_ROSTER_UPDATE") end
    end
    -- Debounced update — first event arms the timer, subsequent events within
    -- the window are ignored; the single callback fires once Blizzard has settled
    if not blizzVisibilityPending then
        blizzVisibilityPending = true
        C_Timer.After(0.3, function()
            blizzVisibilityPending = false
            if DF.UpdateBlizzardFrameVisibility then
                DF:UpdateBlizzardFrameVisibility()
            end
        end)
    end
    
    -- For target changes, also do an immediate check to hide selection highlights
    if event == "PLAYER_TARGET_CHANGED" then
        local db = DF.GetDB and DF:GetDB()
        local raidDb = DF.GetRaidDB and DF:GetRaidDB()
        local hideParty = db and db.hideBlizzardPartyFrames
        local hideRaid = raidDb and raidDb.hideBlizzardRaidFrames
        
        if hideParty or hideRaid then
            -- Hide selection highlights on all Blizzard frames
            local function HideSelectionHighlight(frame)
                if frame then
                    if frame.selectionHighlight and frame.selectionHighlight.SetShown then
                        frame.selectionHighlight:SetShown(false)
                    end
                    if frame.selectionIndicator and frame.selectionIndicator.SetShown then
                        frame.selectionIndicator:SetShown(false)
                    end
                end
            end
            
            if hideParty then
                for i = 1, 5 do
                    HideSelectionHighlight(_G["CompactPartyFrameMember" .. i])
                end
            end
            if hideRaid then
                for i = 1, 40 do
                    HideSelectionHighlight(_G["CompactRaidFrame" .. i])
                end
                for group = 1, 8 do
                    for member = 1, 5 do
                        HideSelectionHighlight(_G["CompactRaidGroup" .. group .. "Member" .. member])
                    end
                end
            end
        end
    end
end)

-- Hook Blizzard's selection highlight function to hide it when our option is enabled
if CompactUnitFrame_UpdateSelectionHighlight then
    hooksecurefunc("CompactUnitFrame_UpdateSelectionHighlight", function(frame)
        local db = DF.GetDB and DF:GetDB()
        local raidDb = DF.GetRaidDB and DF:GetRaidDB()
        
        -- Only affect party/raid frames, not nameplates
        local unit = frame.unit or frame.displayedUnit
        if unit then
            local isParty = unit:match("^party") or unit == "player"
            local isRaid = unit:match("^raid")
            
            local shouldHide = false
            if isParty and db and db.hideBlizzardPartyFrames then
                shouldHide = true
            elseif isRaid and raidDb and raidDb.hideBlizzardRaidFrames then
                shouldHide = true
            end
            
            if shouldHide and frame.selectionHighlight and frame.selectionHighlight.SetShown then
                frame.selectionHighlight:SetShown(false)
            end
        end
    end)
end

-- ============================================================
-- /dfauras — the aura pipeline dump
--
-- This is the command we ask a user to paste back when auras render wrong, so
-- it is deliberately NON-DEV: a dump nobody can run on a release build is worth
-- nothing. It reports what we actually handed the container, not what the GUI
-- says, because the gap between those two is where aura bugs live.
-- ============================================================

-- Every AuraUtil.AuraFilters member DF can consult, and where (if anywhere) it
-- is reachable from the GUI. The point of the "unexposed" column: the debuff row
-- surfaces six category filters as toggles, the buff row surfaces NONE — its
-- filter string is only ever HELPFUL or HELPFUL|PLAYER.
local FILTER_CATALOGUE = {
    { key = "Raid",              where = "debuff row (Raid toggle)" },
    { key = "RaidInCombat",      where = "unexposed" },
    { key = "Cancelable",        where = "unexposed" },
    { key = "BigDefensive",      where = "defensive bar + buff dedup" },
    { key = "ExternalDefensive", where = "unexposed" },
    { key = "Important",         where = "unexposed" },
    { key = "CrowdControl",      where = "debuff row (Crowd Control toggle)" },
    { key = "Dispellable",       where = "debuff row (Dispellable, ANY mode)" },
}

-- Takes the CALLER'S writer rather than opening its own, so one command still
-- prints one header. Same shape as DF:DumpFlatLayoutState(o).
local function pr(o, fmt, ...)
    o:Line(select("#", ...) > 0 and format(fmt, ...) or fmt)
end

-- Render one container handle's live config. `h.config.filter` is the same
-- value normalizeFilters() consumes, so this prints the groups Blizzard is
-- actually being asked to build.
-- ☠ THE GROUP'S OWNED POOL SIZE, NOT ITS VISIBLE COUNT. GetAuraGroupFrameCount
-- returns the frame provider's #ownedFrames (Blizzard_AuraContainerFrameProviders):
-- batch-allocated at 10 per group inside AddAuraGroup, grown in steps of 10 when the
-- pool runs dry, and NEVER shrunk — released buttons stay owned. It is plain-readable
-- precisely because it leaks no presence. So a registered group reads 10 regardless of
-- what is showing; the visible count is not observable from outside. What the number
-- DOES carry is a session-latched high-water mark: pool > 10 proves that more than 10
-- auras were simultaneously assigned to that ONE group at some point — for a gated
-- (HELPFUL + spell-ID) group, the identity-gate fail-open flood.
-- Blizzard models a non-existent group as an empty one, so an unknown key answers 0
-- rather than throwing — safe to ask for every record including slot-mode ones.
-- ⚠ pcall'd and secrecy-checked anyway: a count derived from a secret aura set could
-- become secret, and tostring on a secret makes the whole output line VANISH.
local function groupFrameCount(h, key)
    local c = h.backend and h.backend.container
    if not c or not c.GetAuraGroupFrameCount then return nil end
    local ok, n = pcall(c.GetAuraGroupFrameCount, c, key)
    if not ok then return nil end
    if issecretvalue and issecretvalue(n) then return "secret" end
    return n
end

local function dumpRow(o, label, h)
    if not h then
        o:Section(label)
        o:Line("not built", "NEUTRAL")
        return
    end
    -- Report an unexpected shape instead of erroring on it. Not defensive
    -- padding: frame.missingFactory looks like the other three by name but is a
    -- MAP of handles, and calling GetUnit on it threw. A dump that dies halfway
    -- is worse than useless — it hides the rows it had not reached yet.
    if type(h) ~= "table" or type(h.GetUnit) ~= "function" then
        o:Section(label)
        -- A handle of the wrong shape IS a fault: something built the row wrong.
        o:Line(format("present but not a container handle (%s)", type(h)), "BAD")
        return
    end
    local cfg = h.config or {}
    -- config.sort is { method = <enum member NAME>, direction? } — names, not
    -- enum values, so this prints what we asked for even if the build renamed it.
    local sort = cfg.sort
    o:Section(label)
    o:Line(format("unit=%s shown=%s max=%s sort=%s/%s",
        tostring(h:GetUnit()),
        tostring(h:GetFrame() and h:GetFrame():IsShown()),
        tostring(cfg.max),
        tostring(sort and sort.method or "default"),
        tostring(sort and sort.direction or "Normal")))
    -- ☠ max IS PER GROUP, NOT PER ROW. Blizzard caps at AddAuraGroup/
    -- SetAuraGroupMaxFrameCount, so a row built from N filter records can render up to
    -- N x max. The pool sizes below cannot count what is VISIBLE (see groupFrameCount's
    -- header), but a pool above 10 names WHICH group once overflowed — that is the
    -- per-group attribution the screen cannot give.
    -- The player's own dead state rides along because it changes what the ENGINE
    -- matches: "RAID" means "harmful auras the player can dispel", and the identity gate
    -- flips which candidate filters are applicable on harmful auras
    -- (isHarmful and UnitCanAssist -> filters NOT applied). Run this alive and dead on
    -- the same unit and diff the two dumps; that pair is the whole diagnosis.
    o:Line(format("player: dead=%s  (RAID token and harmful spell-ID filters both move with this)",
        tostring(DF.playerIsDead)))

    local filter = cfg.filter
    if type(filter) == "string" then
        local n = groupFrameCount(h, "df1")
        pr(o, "group 1: %s   pool=%s", filter, tostring(n))
        if type(n) == "number" and n > 10 then
            o:Line(format("    pool %d > 10: this group once held more than 10 auras at"
                .. " once (session high-water mark — survives any heal)", n), "BAD")
        end
        return
    elseif type(filter) ~= "table" then
        pr(o, "filter: %s (unexpected type)", tostring(filter))
        return
    end

    local flooded = 0
    for i, f in ipairs(filter) do
        local str, key, cf
        if type(f) == "string" then str = f
        elseif type(f) == "table" then str, key, cf = f.filter, f.key, f.candidateFilters end
        -- Mirror the build's own key derivation (`rec.key or "df"..i`), or the count
        -- would be asked for a key the container never registered and answer 0.
        -- `pool`, not `n`: the candidateFilters block below declares its own `n` for map
        -- sizes, and two counts one nested inside the other is exactly how a dump starts
        -- reporting the wrong number.
        local pool = groupFrameCount(h, key or ("df" .. i))
        local over = type(pool) == "number" and pool > 10
        if over then flooded = flooded + 1 end
        pr(o, "group %d%s: %s   pool=%s%s", i, key and (" [" .. tostring(key) .. "]") or "",
            tostring(str), tostring(pool), over and "  << GREW PAST THE BATCH" or "")
        if cf then
            for _, ck in ipairs({ "isBossAura", "isRoleAura", "isBossOrRoleAura", "isPriorityAura",
                                  "isStealable", "canApplyAura", "isFromPlayerOrPlayerPet", "maxDuration" }) do
                if cf[ck] ~= nil then pr(o, "    %s = %s", ck, tostring(cf[ck])) end
            end
            for _, mk in ipairs({ "includeSpellIDs", "excludeSpellIDs", "includeDispelTypes", "excludeDispelTypes" }) do
                local m = cf[mk]
                if m then
                    local n = 0
                    for _ in pairs(m) do n = n + 1 end
                    pr(o, "    %s = %d entr%s", mk, n, n == 1 and "y" or "ies")
                end
            end
        end
    end

    -- THE LINE THIS WHOLE DUMP EXISTS FOR: pools are session high-water marks, so a
    -- flooded group testifies AFTER the fact — flagged BAD because for a gated group
    -- >10 simultaneous auras means the engine skipped its spell-ID map (fail-open).
    if flooded > 0 then
        o:Line(format("%d group%s grew past the 10-frame batch: more than 10 auras sat in"
            .. " one group at once at some point this session (latched even if since healed)",
            flooded, flooded == 1 and "" or "s"), "BAD")
    else
        o:Line(format("pools at batch size across %d group%s — no group has ever exceeded"
            .. " 10 simultaneous auras this session (visible counts are not readable;"
            .. " pool growth is the only engine-side overflow signal)",
            #filter, #filter == 1 and "" or "s"))
    end
end

DF:RegisterDebugSlash("DFAURAS", "Aura pipeline dump — filters, groups, dedup (add a unit token)", false, "/dfauras")
-- ============================================================
-- AURA ROW OVERFLOW WATCH (debug console, AURAROW category)
-- ============================================================
-- ☠ `max` IS PER GROUP, NOT PER ROW — Blizzard caps at AddAuraGroup /
-- SetAuraGroupMaxFrameCount — so a row built from N filter records can draw up to N x max
-- and nothing on screen tells you which number you are looking at.
--
-- ★ WHY A WATCH AND NOT A COMMAND. /dfauras answers for ONE unit, and the failure shows up
-- mid-pull on a raider you cannot identify in advance — by the time you have picked a unit
-- and typed the token, the moment is gone. Krathe's point exactly. So the console watches
-- every frame and records the anomaly when it happens; the log is read afterwards.
--
-- Costs nothing unless the AURAROW category is on. DF:DebugActive is the documented
-- predicate for this shape: DF:Debug short-circuits, but its ARGUMENTS are evaluated by
-- the caller first, so an unguarded table walk is paid whether logging is on or off.
local WATCH_INTERVAL = 1
local WATCH_ROWS = {
    { "debuff",    "debuffFactory"    },
    { "buff",      "buffFactory"      },
    { "defensive", "defensiveFactory" },
}
-- ☠ WHAT THIS WATCH CAN AND CANNOT SEE. groupFrameCount is the group's OWNED pool
-- size (see its header), NOT the visible count — comparing summed pools against
-- cfg.max would cry OVERFLOW on every healthy row (a 6-record row reads 60 forever: six
-- 10-frame batches). Visible counts are not readable from outside.
-- The one true engine-side signal is pool GROWTH: a pool only steps past its first-seen
-- size when MORE auras than it owned were simultaneously assigned in that ONE group,
-- so any growth is the overflow event, latched for the handle's lifetime. Baselines are
-- keyed per HANDLE (weak) so a rebuilt row baselines its fresh container's batch
-- instead of inheriting the old high-water mark and going blind.
local poolBaseline = setmetatable({}, { __mode = "k" })

-- File-local, not a closure built per tick: this runs once per frame per row per second
-- while the category is on, and a fresh closure each pass is garbage for nothing.
local function checkFrameOverflow(frame)
    if not frame or not frame.unit then return end
    for i = 1, #WATCH_ROWS do
        local label, field = WATCH_ROWS[i][1], WATCH_ROWS[i][2]
        local h = frame[field]
        if type(h) == "table" and type(h.GetUnit) == "function" and h.config then
            local filter = h.config.filter
            if type(filter) == "table" then
                local base = poolBaseline[h]
                if not base then base = {}; poolBaseline[h] = base end
                for gi, f in ipairs(filter) do
                    local key = (type(f) == "table" and f.key) or ("df" .. gi)
                    local n = groupFrameCount(h, key)
                    if type(n) == "number" and n > 0 then
                        if base[key] == nil then
                            -- First sight is the batch allocation; baseline silently.
                            base[key] = n
                        elseif n > base[key] then
                            local prev = base[key]
                            base[key] = n
                            -- The group KEY is the whole diagnosis: it names which record's
                            -- pool blew past its batch, which the screen cannot attribute.
                            -- ★ THE PER-UNIT TERMS, because the report is "only SOME people".
                            -- Whatever is different about the affected raiders has to be a
                            -- per-unit value, and these are the ones the aura path actually
                            -- reads. canAssist above all: it is the sole input to Blizzard's
                            -- identity gate (isHarmful and UnitCanAssist -> spell-ID candidate
                            -- filters are NOT applied), it is evaluated PER TARGET, and DF has
                            -- already field-confirmed it goes false for everyone while you are
                            -- a ghost (Update.lua's note on the observer-side case).
                            -- pcall'd and secrecy-checked: dfInRange can hold a secret boolean
                            -- from the UnitInRange fallback, and tostring on a secret makes the
                            -- whole line vanish rather than erroring.
                            local okA, canAssist = pcall(UnitCanAssist, "player", frame.unit)
                            if not okA or (issecretvalue and issecretvalue(canAssist)) then canAssist = "?" end
                            local inRange = frame.dfInRange
                            if issecretvalue and issecretvalue(inRange) then inRange = "secret" end
                            if DF:DebugActive("AURAROW") then
                                DF:DebugWarn("AURAROW",
                                    "POOL GREW %s %s row group %s: %d -> %d — more than %d auras sat in"
                                    .. " this one group at once (latched even if since healed)"
                                    .. " | playerDead=%s combat=%s | unitDead=%s canAssist=%s inRange=%s",
                                    tostring(frame.unit), label, tostring(key), prev, n, prev,
                                    tostring(DF.playerIsDead), tostring(DF.playerInCombat),
                                    tostring(UnitIsDeadOrGhost(frame.unit)), tostring(canAssist),
                                    tostring(inRange))
                            end
                        end
                    end
                end
            end
        end
    end
end

-- ☠ IterateAllFrames has NO pinned arm — a pinned frame has rows like any other.
function DF:ScanAuraRowOverflow()
    if DF.IterateAllFrames then DF:IterateAllFrames(checkFrameOverflow) end
    if DF.IteratePinnedFrames then DF.IteratePinnedFrames(checkFrameOverflow) end
end

-- One ticker for the life of the session. The body is a single boolean test until the
-- category is switched on, which is cheaper than arming and disarming it from every event
-- that could change the answer (and cannot go stale the way that would).
C_Timer.NewTicker(WATCH_INTERVAL, function()
    if not DF.DebugActive or not DF:DebugActive("AURAROW") then return end
    -- ☠ NOT IN TEST MODE. The preview deliberately fills every group from the curated
    -- sample pool — Handle:_slotCount returns testSlotCount there, NOT config.max — so a
    -- six-record debuff row reports 60 against a max of 3 and every frame in the raid
    -- would fire at once. That is the preview working, not a fault.
    if DF.AuraContainer and DF.AuraContainer._testMode then return end
    if DF.testMode or DF.raidTestMode then return end
    DF:ScanAuraRowOverflow()
end)

SlashCmdList["DFAURAS"] = function(msg)
    local unit = (msg or ""):lower():trim()
    if unit == "" then unit = "player" end

    -- DF:Out, not DF:Say. Say deliberately prints no separator rule because it is
    -- for one-liners; a multi-section dump wearing a one-liner header is the
    -- failure this whole sweep is meant to remove.
    local o = DF:Out("Aura Pipeline", "unit " .. unit)

    -- Capability gate first: on a build without the container widgets every row
    -- below is legitimately absent, and that is the answer, not a symptom.
    local AC = DF.AuraContainer
    o:Section("Container")
    o:Line(format("supported=%s spellFilter=%s sort=%s  (toc %s)",
        tostring(AC and AC.IsSupported and AC.IsSupported()),
        tostring(AC and AC.HasSpellFilter and AC.HasSpellFilter()),
        tostring(AC and AC.HasSort and AC.HasSort()),
        tostring(select(4, GetBuildInfo()))))

    -- Find the frame driving this unit.
    -- ★ THREE WAYS IN, AND `last` IS THE ONE THAT ACTUALLY WORKS MID-RAID.
    -- ☠ `mouseover` CANNOT be used from a slash command: moving the cursor to the chat box
    -- to type IS the mouse leaving the frame, so the token is empty by the time you press
    -- enter. I suggested it before realising that. `last` is the sticky record of the
    -- previous DF frame hovered (ClickCasting/Frames.lua) — point at the broken frame, then
    -- type. `target` works too, at the cost of changing your target.
    -- The UnitIsUnit pass below then resolves `target`, a player NAME, or any token that
    -- aliases a frame's unit, so you never need the raid index of a frame you are looking at.
    -- ⚠ pcall'd: UnitIsUnit throws on a token for a unit that does not exist, and a dump
    -- that errors while you are chasing something transient is worse than useless.
    local target
    if unit == "last" then
        target = DF._lastHoverFrame
        if not target then
            o:Line("No DF frame has been hovered yet — put the mouse over the frame you "
                .. "want, then run this again.", "WARN")
            o:Siblings("auras")
            return
        end
        unit = target.unit or "?"
        o:Line("Using the last hovered frame — unit " .. tostring(unit), "NEUTRAL")
    end
    if not target and DF.IterateAllFrames then
        DF:IterateAllFrames(function(f)
            if not target and f.unit == unit then target = f end
        end)
        if not target then
            DF:IterateAllFrames(function(f)
                if not target and f.unit then
                    local ok, same = pcall(UnitIsUnit, f.unit, unit)
                    if ok and same then target = f end
                end
            end)
        end
    end
    if not target then
        -- Reuse the writer opened above; a second DF:Out here printed the
        -- separator rule and the title twice on the not-found path.
        -- IterateAllFrames covers party/raid/arena, not pets or pinned sets.
        o:Line("No DF party/raid/arena frame is currently driving that unit.", "WARN")
        o:Line("Try `last` (the frame you most recently hovered), target, player, a raid1..40 token, or a player name.", "NEUTRAL")
        o:Siblings("auras")
        return
    end

    -- GetFrameDB resolves raid vs party AND the pinned effective-DB override, so
    -- this is the same table the drive functions read — not a mode guess.
    local db = DF:GetFrameDB(target)
    dumpRow(o, "Buff row",      target.buffFactory)
    dumpRow(o, "Debuff row",    target.debuffFactory)
    dumpRow(o, "Defensive bar", target.defensiveFactory)
    -- Missing buff is NOT one container. frame.missingFactory is a map of
    -- spell key -> handle, one cell per tracked buff (see DriveMissingBuffFactory),
    -- so it gets its own walk rather than being treated as a single row.
    local cells = target.missingFactory
    if type(cells) ~= "table" then
        o:Section("Missing buff")
        o:Line("not built", "NEUTRAL")
    else
        -- Keep the ORIGINAL keys for the lookup — they can be numeric spell IDs,
        -- and a tostring'd copy would index the map to nil.
        local keys = {}
        for k in pairs(cells) do keys[#keys + 1] = k end
        if #keys == 0 then
            o:Section("Missing buff")
            o:Line("built, no cells", "NEUTRAL")
        else
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            o:Section("Missing buff", #keys .. " cell(s)")
            for _, k in ipairs(keys) do
                dumpRow(o, "cell " .. tostring(k), cells[k])
            end
        end
    end

    -- Dedup state: which categories the Aura Designer has claimed, and whether
    -- the row is honouring the claim. "Show All + claims" is the common report.
    o:Section("Dedup")
    pr(o, "buff  -> defensive bar: %s", tostring(db and db.buffDeduplicateDefensives))
    pr(o, "debuff -> AD groups:    %s", tostring(db and db.debuffDeduplicateDesigner ~= false))
    if DF.GetClaimedDebuffCategories and db then
        local claimed = DF:GetClaimedDebuffCategories(target, db)
        if claimed and next(claimed) then
            local keys = {}
            for k, v in pairs(claimed) do if v then keys[#keys + 1] = k end end
            table.sort(keys)
            pr(o, "AD claims: %s", table.concat(keys, ", "))
        else
            pr(o, "AD claims: none")
        end
    end
    pr(o, "debuff mode: %s", (db and db.directDebuffShowAll) and "SHOW ALL" or "categories")

    -- Blizzard's category filters on this build, and what we do with them.
    o:Section("Blizzard filter catalogue")
    for _, e in ipairs(FILTER_CATALOGUE) do
        local tok = AuraFilters and AuraFilters[e.key]
        pr(o, "%-18s %s  %s", e.key, tok and "present" or "ABSENT ", e.where)
    end
    pr(o, "(the buff row exposes none of these — its string is only HELPFUL or HELPFUL|PLAYER)")

    o:Siblings("auras")
end

