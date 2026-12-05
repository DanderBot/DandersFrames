local NS = ...

-- ============================================================
-- UNIT FRAME MAP OWNERSHIP (bug #1150)
-- DandersFrames/Frames/Headers.lua
-- ------------------------------------------------------------
-- "player" sits on the party header AND on the arena header (showPlayer). A
-- hidden arena/raid header's children keep their unit and their own shown
-- flag, with events turned off. If one of them owns the unitFrameMap entry the
-- dispatcher skips it and the live party frame's health freezes, no error.
-- ============================================================

local SRC = df_file_source("Frames/Headers.lua"):gsub("\r\n", "\n")

local function liftBlock(startPat)
    local a = SRC:find(startPat)
    local b = a and SRC:find("\nend\n", a, true)
    check(a ~= nil and b ~= nil, "lift: found " .. startPat)
    return (a and b) and SRC:sub(a + 1, b + 4) or ""
end

-- ---- fake frames ----------------------------------------------------------
local Frame = {}
Frame.__index = Frame
function Frame:IsShown() return self.shown end
function Frame:IsVisible()
    if not self.shown then return false end
    if self.parent then return self.parent:IsVisible() end
    return true
end
function Frame:GetParent() return self.parent end
function Frame:GetAttribute(k) return self.attrs[k] end
function Frame:SetAttribute(k, v) self.attrs[k] = v end

local function header(shown, parent)
    return setmetatable({ shown = shown, parent = parent, attrs = {} }, Frame)
end
local function child(hdr, slot, unit, enabled)
    local c = setmetatable({ shown = true, parent = hdr, attrs = { unit = unit }, unit = unit,
                             dfEventsEnabled = enabled }, Frame)
    hdr.attrs["child" .. slot] = c
    return c
end

-- ---- the lifted code ------------------------------------------------------
local map, guids = {}, {}
local DF = {}
local now = 100
local env = setmetatable({
    DF = DF, unitFrameMap = map, unitGuidCache = guids,
    UnitGUID = function(u) return "GUID-" .. u end,
    issecretvalue = function() return false end,
    GetTime = function() return now end,
}, { __index = _G })

local chunk = table.concat({
    liftBlock("\nlocal function IsMapFrameUsable%("),
    liftBlock("\nlocal function IsMapFrameActive%("),
    liftBlock("\nfunction DF:SetHeaderChildrenEventsEnabled%("),
    liftBlock("\nfunction DF:RebuildUnitFrameMap%("),
    liftBlock("\nlocal function GetMappedFrame%("),
    "\nreturn IsMapFrameUsable, IsMapFrameActive, GetMappedFrame\n",
}, "\n")
local f, err = loadstring(chunk, "=Headers-map")
check(f ~= nil, "lifted map code parses (" .. tostring(err) .. ")")
setfenv(f, env)
local IsMapFrameUsable, IsMapFrameActive, GetMappedFrame = f()

-- ---- the bug-#1150 world ----------------------------------------------------
local container = header(true)
local partyHeader = header(true, container)
local arenaHeader = header(false, container)   -- hidden outside arena
DF.partyHeader, DF.arenaHeader = partyHeader, arenaHeader
local partyPlayer = child(partyHeader, 1, "player", true)
local partyOne    = child(partyHeader, 2, "party1", true)
local arenaPlayer = child(arenaHeader, 1, "player", false)  -- left over from the last arena

print("-- helpers")
eq(IsMapFrameUsable(partyPlayer), true, "party child: usable")
eq(IsMapFrameUsable(arenaPlayer), false, "arena child under a hidden header: not usable")
eq(IsMapFrameActive(arenaPlayer), false, "arena child: not active")
container.shown = false
eq(IsMapFrameActive(partyPlayer), true, "hidden CONTAINER (zone transition): party child still active")
eq(IsMapFrameUsable(partyPlayer), false, "...but not usable (not visible)")
container.shown = true

print("-- RebuildUnitFrameMap: the arena header no longer steals player")
DF:RebuildUnitFrameMap()
eq(map.player, partyPlayer, "player -> party child (arena scanned later, refused)")
eq(map.party1, partyOne, "party1 -> party child")

print("-- RebuildUnitFrameMap: a stale arena owner is replaced")
map.player = arenaPlayer
DF:RebuildUnitFrameMap()
eq(map.player, partyPlayer, "inactive owner overwritten by the active party child")

print("-- RebuildUnitFrameMap: zone transition (container hidden) still maps")
for k in pairs(map) do map[k] = nil end
container.shown = false
DF:RebuildUnitFrameMap()
eq(map.player, partyPlayer, "container hidden: party child still mapped (IsShown, not IsVisible)")
container.shown = true

print("-- RebuildUnitFrameMap: only inactive candidates still fill an empty slot")
for k in pairs(map) do map[k] = nil end
partyHeader.shown = false
partyPlayer.dfEventsEnabled = false
DF:RebuildUnitFrameMap()
check(map.player ~= nil, "player still mapped when nothing is active (unchanged behaviour)")
partyHeader.shown = true
partyPlayer.dfEventsEnabled = true

print("-- RebuildUnitFrameMap: in arena the arena child wins")
arenaHeader.shown = true
arenaPlayer.dfEventsEnabled = true
partyHeader.shown = false
partyPlayer.dfEventsEnabled = false
DF:RebuildUnitFrameMap()
eq(map.player, arenaPlayer, "arena active: arena child owns player")
arenaHeader.shown = false
arenaPlayer.dfEventsEnabled = false
partyHeader.shown = true
partyPlayer.dfEventsEnabled = true

print("-- GetMappedFrame: an unusable owner heals like a miss")
map.player = arenaPlayer
DF.lastMapRebuild = nil
eq(GetMappedFrame("player"), partyPlayer, "unusable owner -> rebuild -> party child")
eq(map.player, partyPlayer, "map repaired")
map.player = arenaPlayer
eq(GetMappedFrame("player"), arenaPlayer, "throttled: no second rebuild inside 1s")
now = now + 1.5
eq(GetMappedFrame("player"), partyPlayer, "after the throttle window it heals")
local rebuildsBefore = DF.lastMapRebuild
now = now + 5
eq(GetMappedFrame("player"), partyPlayer, "usable owner: returned directly")
eq(DF.lastMapRebuild, rebuildsBefore, "...without a rebuild")
eq(GetMappedFrame("target"), nil, "non-group token miss: nil, no rebuild")
eq(DF.lastMapRebuild, rebuildsBefore, "...throttle untouched")

print("-- SetHeaderChildrenEventsEnabled(true) claims the header's shown children")
map.player = arenaPlayer
DF:SetHeaderChildrenEventsEnabled(partyHeader, true)
eq(map.player, partyPlayer, "enabling the party header reclaims player")
DF:SetHeaderChildrenEventsEnabled(arenaHeader, true)
eq(map.player, partyPlayer, "enabling a HIDDEN header claims nothing")
eq(arenaPlayer.dfEventsEnabled, true, "...but still sets the flag")
DF:SetHeaderChildrenEventsEnabled(arenaHeader, false)
local pinnedHdr = header(true, container)
local pinned = child(pinnedHdr, 1, "player", false)
pinned.isPinnedFrame = true
DF:SetHeaderChildrenEventsEnabled(pinnedHdr, true)
eq(map.player, partyPlayer, "pinned children never claim")

print("-- source shape: OnShow guard and same-GUID reclaim")
check(SRC:find("self.dfEventsEnabled == false and owner and owner ~= self\n%s*and IsMapFrameUsable%(owner%)"),
      "OnShow: an inactive frame does not overwrite a usable owner")
check(SRC:find("SKIPPED%-same\"%)\n.-unitFrameMap%[actualUnit%] ~= self and IsMapFrameUsable%(self%) then\n%s*unitFrameMap%[actualUnit%] = self\n%s*end\n%s*return"),
      "same unit + same GUID: a usable frame reclaims its map entry")
