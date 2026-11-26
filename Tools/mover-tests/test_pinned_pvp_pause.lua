-- ============================================================
-- PINNED FRAMES: THE PvP PAUSE HOLDS, AND LIFTS (Features/PinnedFrames.lua)
-- "Disable in PvP" (default on) hides every pinned set in arenas and
-- battlegrounds. It used to leak: SetEnabled showed a set regardless, the
-- one-shot hide never re-ran, a manual add pushed a fresh nameList into a
-- paused header, and leaving test mode re-showed the header. Every show path
-- now reads one shared check (PinnedFrames:IsPvPPaused via PinnedSetVisible),
-- and ApplyPvPPause resumes live on leaving PvP or unticking the box,
-- deferring through PLAYER_REGEN_ENABLED in combat.
-- The REAL file is loaded into a sandbox; only frames and WoW APIs are faked.
-- ============================================================

local function norm(s) return (s:gsub("\r\n", "\n")) end

-- ---------- fake frames ----------
local noop = function() end
local FrameMT = {}
FrameMT.__index = function(t, k)
    local m = rawget(FrameMT, k)
    if m ~= nil then return m end
    return noop
end
function FrameMT.Show(f) f.shown = true end
function FrameMT.Hide(f) f.shown = false end
function FrameMT.SetShown(f, v) f.shown = v and true or false end
function FrameMT.IsShown(f) return f.shown end
function FrameMT.SetAttribute(f, k, v) f.attrs[k] = v end
function FrameMT.GetAttribute(f, k) return f.attrs[k] end
function FrameMT.SetScript(f, k, fn) f.scripts[k] = fn end
local function NewFrame()
    return setmetatable({ shown = true, attrs = {}, scripts = {} }, FrameMT)
end

-- ---------- world state ----------
local W = { inBG = false, combat = false, timers = {}, notified = {} }

local partyDB = { pinnedFrames = { disableInPvP = true, sets = {
    { enabled = true, showLabel = true, showInSoloMode = true, players = { "Tank-Realm" } },
} } }
local raidDB = { pinnedFrames = { disableInPvP = true, sets = {} } }

local DF = {
    L = setmetatable({}, { __index = function(_, k) return k end }),
    db = { party = partyDB, raid = raidDB },
    GUI = {},
}
function DF:GetDB() return partyDB end
function DF:GetRaidDB() return raidDB end
function DF:IsInArena() return false end
function DF:IsInBattleground() return W.inBG end
function DF:Debug() end
function DF:DebugWarn() end
function DF:DebugActive() return false end
function DF:RegisterDebugSlash() end
function DF:InvalidatePinnedUnitCache() end
local mainSorts = 0
function DF:RefreshMainFrameSorting() mainSorts = mainSorts + 1 end

local eventFrame
local env = setmetatable({
    CreateFrame = function()
        local f = NewFrame()
        eventFrame = eventFrame or f
        return f
    end,
    InCombatLockdown = function() return W.combat end,
    IsInRaid = function() return false end,
    IsInGroup = function() return true end,
    GetNumGroupMembers = function() return 2 end,
    UnitExists = function(u) return u == "party1" end,
    GetUnitName = function(u) return u == "player" and "Me-Realm" or "Tank-Realm" end,
    UnitName = function(u) return u == "player" and "Me" or "Tank" end,
    GetRealmName = function() return "Realm" end,
    UnitIsConnected = function() return true end,
    GetRaidRosterInfo = function() return nil end,
    SlashCmdList = {},
    C_Timer = { After = function(_, fn) W.timers[#W.timers + 1] = fn end },
}, { __index = _G })

local chunk, err = loadstring(norm(df_file_source("Features/PinnedFrames.lua")), "@PinnedFrames.lua")
check(chunk ~= nil, "PinnedFrames.lua parses (" .. tostring(err) .. ")")
if not chunk then return end
setfenv(chunk, env)
local okLoad, loadErr = pcall(chunk, "DandersFrames", DF)
check(okLoad, "PinnedFrames.lua loads in the sandbox (" .. tostring(loadErr) .. ")")
if not okLoad then return end

local PF = DF.PinnedFrames
check(type(PF.IsPvPPaused) == "function", "one shared PinnedFrames:IsPvPPaused check exists")
check(type(PF.ApplyPvPPause) == "function", "PinnedFrames:ApplyPvPPause exists")

local function fire(event, ...) eventFrame.scripts.OnEvent(eventFrame, event, ...) end
local function drainTimers()
    for _ = 1, 5 do
        local t = W.timers
        W.timers = {}
        if #t == 0 then return end
        for _, fn in ipairs(t) do fn() end
    end
end

-- Heavy layout work is out of scope; the show/hide + nameList logic is real.
for _, m in ipairs({ "ApplyLayoutSettings", "RefreshChildFrames", "ResizeContainer",
                     "ApplyBossLayout", "HidePlayerTestFrames", "AutoPopulateSet",
                     "CleanOfflinePlayers" }) do
    PF[m] = function() return false end
end
PF.onPvPPauseChanged = function(paused) W.notified[#W.notified + 1] = paused end

local container, header, label = NewFrame(), NewFrame(), NewFrame()
PF.containers[1], PF.headers[1], PF.labels[1] = container, header, label
PF.initialized = true
PF.currentMode = "party"
local set = partyDB.pinnedFrames.sets[1]

print("-- outside PvP the set shows normally")
PF:SetEnabled(1, true)
eq(container.shown, true, "container shown")
eq(header.shown, true, "header shown")
eq(header.attrs.nameList, "Tank-Realm", "nameList built from the roster")
eq(PF:IsPvPPaused(), false, "not paused outside PvP")

print("-- zoning into a battleground pauses every set")
W.inBG = true
fire("PLAYER_ENTERING_WORLD")
drainTimers()
eq(PF:IsPvPPaused(), true, "paused in a battleground")
eq(container.shown, false, "container hidden")
eq(header.shown, false, "header hidden")
eq(label.shown, false, "label hidden")
eq(PF.pvpHidden, true, "pause recorded")
eq(W.notified[#W.notified], true, "settings page told the pause started")
eq(set.enabled, true, "the set's own Enable is untouched")

print("-- nothing re-shows a paused set")
PF:SetEnabled(1, true)
eq(container.shown, false, "SetEnabled (set toggle) keeps it hidden")
PF:RefreshEnabledState()
eq(container.shown, false, "RefreshEnabledState (profile refresh / auto layout) keeps it hidden")
eq(header.shown, false, "...header too")
PF:SetShowLabel(1, true)
eq(label.shown, false, "Show Label does not float a label over a paused set")
header.attrs.nameList = "SENTINEL"
set.players[#set.players + 1] = "Healer-Realm"
PF:UpdateHeaderNameList(1)
eq(header.attrs.nameList, "SENTINEL", "a manual add does not push a nameList into a paused header")
eq(header.shown, false, "...nor re-show it")
fire("GROUP_ROSTER_UPDATE")
drainTimers()
eq(container.shown, false, "a roster update keeps it hidden")
PF:ProcessAllSets()
eq(container.shown, false, "a second ProcessAllSets keeps it hidden")
PF.testModeActive = true
PF:ExitTestMode()
eq(header.shown, false, "leaving test mode / the mover keeps the header hidden")
eq(container.shown, false, "...and the container")

print("-- unticking Disable in PvP mid-battleground resumes live")
partyDB.pinnedFrames.disableInPvP = false
raidDB.pinnedFrames.disableInPvP = false
PF:ProcessAllSets()
eq(PF:IsPvPPaused(), false, "no longer paused")
eq(container.shown, true, "container back without a reload")
eq(header.shown, true, "header back")
eq(header.attrs.nameList, "Tank-Realm", "nameList rebuilt on resume (Healer not in the group)")
eq(PF.pvpHidden, nil, "pause cleared")
eq(W.notified[#W.notified], false, "settings page told the pause ended")

print("-- re-ticking it in combat defers the hide to PLAYER_REGEN_ENABLED")
partyDB.pinnedFrames.disableInPvP = true
raidDB.pinnedFrames.disableInPvP = true
W.combat = true
PF:ProcessAllSets()
eq(container.shown, true, "no secure hide in combat")
eq(PF.pendingPvPPause, true, "pause queued for regen")
PF:SetEnabled(1, true)  -- queued in combat, replayed at regen
W.combat = false
fire("PLAYER_REGEN_ENABLED")
eq(container.shown, false, "hidden once combat ends")
eq(header.shown, false, "header hidden once combat ends")
eq(PF.pendingPvPPause, nil, "queue drained")

print("-- unticking in combat resumes at PLAYER_REGEN_ENABLED")
partyDB.pinnedFrames.disableInPvP = false
raidDB.pinnedFrames.disableInPvP = false
W.combat = true
PF:ProcessAllSets()
eq(container.shown, false, "no secure show in combat")
eq(PF.pendingPvPPause, true, "resume queued for regen")
W.combat = false
fire("PLAYER_REGEN_ENABLED")
eq(container.shown, true, "shown once combat ends")

print("-- leaving the battleground resumes")
partyDB.pinnedFrames.disableInPvP = true
raidDB.pinnedFrames.disableInPvP = true
PF:ProcessAllSets()
eq(container.shown, false, "paused again (box ticked, still in BG)")
W.inBG = false
fire("PLAYER_ENTERING_WORLD")
drainTimers()
eq(PF:IsPvPPaused(), false, "not paused after leaving")
eq(container.shown, true, "container back after leaving PvP")
eq(header.shown, true, "header back after leaving PvP")
eq(PF.pvpHidden, nil, "pause cleared after leaving")
eq(W.notified[#W.notified], false, "settings page told the pause ended")

print("-- the settings page wires the note")
local page = norm(options_file_source("GUI/Pages/Frames.lua"))
check(page:find("IsPvPPaused", 1, true) ~= nil, "Pinned page reads PinnedFrames:IsPvPPaused")
check(page:find("onPvPPauseChanged", 1, true) ~= nil, "Pinned page registers for live pause changes")
local KEY = "Pinned frames are paused in arenas and battlegrounds. Untick Disable in PvP to use them here."
check(page:find('L["' .. KEY .. '"]', 1, true) ~= nil, "note text goes through L[...]")
local enUS = norm(df_file_source("Locales/enUS.lua"))
check(enUS:find('L["' .. KEY .. '"]', 1, true) ~= nil, "note string is in enUS.lua")
