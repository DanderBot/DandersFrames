-- AceLocale silent mode is ALWAYS on by default. AceLocale's default
-- `readmeta` metatable calls geterrorhandler() on missing keys, which
-- causes spurious errors when external code (BugSack, debug helpers
-- calling :ToDebugString() etc.) introspects our L table — and also
-- fires for any source-build run where translations haven't been pulled.
--
-- To opt back into warnings (useful when developing locally to catch
-- missing L["..."] keys), use `/df debug localewarn` in-game. That swaps the
-- L table's metatable to one that calls geterrorhandler() on misses.
local L = LibStub("AceLocale-3.0"):NewLocale("DandersFrames", "enUS", true, true)
if not L then return end

-- ============================================================
-- ENGLISH SOURCE STRINGS
-- This file serves as the development fallback AND the source
-- for CurseForge localization. At build time, the packager
-- replaces the @localization@ block below with all registered
-- strings from CurseForge.
--
-- To add a new localizable string:
-- 1. Add L["Your String"] = true below (alphabetically)
-- 2. Use L["Your String"] in the code
-- 3. CurseForge discovers it on next build
-- ============================================================

--@localization(locale="enUS", format="lua_additive_table", same-key-is-true=true)@

-- ☠ EMPTY EXPORTS RENDER AS BLANK TEXT. CurseForge auto-discovers new phrases from
-- the uploaded package, and for phrases it picked up that way (as opposed to ones
-- pushed through an enUS import with a real string value) it stores an EMPTY English
-- source text. The packager then writes them out verbatim as L["Key"] = "" -- 790 of
-- them in v5.2.0 -- and since enUS is the baseline every client loads, every settings
-- label among them vanished for everyone (field report, 2026-08-17: "some texts in
-- menus are missing"). AceLocale's key-fallback only fires for keys that are ABSENT,
-- so an empty string sails straight through to SetText.
-- Sweep the app table right here, before any other file reads L at file scope: an
-- empty value is never a legitimate translation, so it reverts to the key. The
-- portal-side fix (an enUS import so the English text is really stored) is separate;
-- this makes the addon immune to the export regardless.
do
    local app = LibStub("AceLocale-3.0"):GetLocale("DandersFrames", true)
    if app then
        for k, v in pairs(app) do
            if v == "" then rawset(app, k, k) end
        end
    end
end

-- Development fallback: these strings are used when running
-- from source (not a packaged build). Keep in sync with usage.
--@do-not-package@

-- Search system strings
L["%d linked"] = true
L["%d mirrored"] = true
L["%d of %d parts linked"] = true
L["%d separate"] = true
L["%s - %s half"] = true
L["%s - %s quarter"] = true
L["%s - Full ring"] = true
L["%s is a mirror image of %s."] = true
L["%s linked with %s"] = true
L["%s on %s is no longer linked to %s."] = true
L["%s style: %s"] = true
L["%s's settings for every linked part are copied to %s now."] = true
L["%s: %s position"] = true
L["%s: %s size & style"] = true
L["(missing)"] = true
L["12.1 AuraContainer factory (build, filters, capability gate)"] = true
L["2D Portrait"] = true
L["3D Model"] = true
L["3D Portrait"] = true
L["3D Rotation"] = true
L["3D Zoom"] = true
L["A frame links to one other frame, so this replaces their current links."] = true
L["A portrait on one frame's left sits on the other frame's right. Buffs growing right grow left. Up and down never flip, and shadows keep their direction."] = true
L["A ring holds at most %d bars."] = true
L["Add Bar"] = true
L["Add Ring"] = true
L["Always separate"] = true
L["A ring can't place these at the end of the health fill. Shields and heal prediction fill back from the far end, heal absorbs from the start. Turn one off here if it has its own ring."] = true
L["Arrangement"] = true
L["At most %d rings."] = true
L["Attached"] = true
L["Aura Designer (incl. sounds)"] = true
L["Aura row drivers: rebuild vs tuning vs style, retargets"] = true
L["Auto-create profiles disabled. Profiles will not be created for new loadouts."] = true
L["Auto-create profiles enabled."] = true
-- ⚠ No colour escapes in locale keys: a translator unbalancing |c…|r swallows the
-- rest of the chat line. The caller wraps the substituted name instead.
L["Auto-created profile: %s"] = true
L["Auto-profile evaluation and runtime overlay"] = true
L["Bars in this ring"] = true
L["Bars or Ring, ring size and portrait."] = true
L["Bars Text Template"] = true
L["Behaviour"] = true
L["Behind the Bars"] = true
L["BOSS"] = true
L["Boss %d"] = true
L["Boss Color"] = true
L["Boss Layout"] = true
L["Both frames match. Change either one and the other follows."] = true
L["Both frames put it in the same place. Moving it on either frame moves it on both."] = true
L["Both frames share its size and style. Change it on either frame and both change."] = true
L["Brewmaster Stagger"] = true
L["Cast Bar"] = true
L["Cast Bar Alpha"] = true
L["Changes stay on the frame you edit. Use it when one part should differ, like buffs in a different spot on Target."] = true
L["Changing who draws a unit frame requires a UI reload to take effect.\n\nReload now?"] = true
L["Charged Pip"] = true
L["Choose the frame linked to %s. Changing this asks first, then copies %s's shared parts onto it."] = true
L["Choose which frame this link starts from. Mirrored parts are flipped relative to this frame."] = true
L["Class / Reaction"] = true
L["Class Icon"] = true
L["Class Options"] = true
L["Class Power"] = true
L["Classification Border"] = true
L["Classification Colors"] = true
L["Color the frame's border by the unit's classification, using the Classification Colors."] = true
L["Copy All"] = true
L["Copy from..."] = true
L["Copy to..."] = true
L["Corner and offsets of each icon."] = true
L["Corner and offsets of the PvP and elite/rare icons."] = true
L["Death Knight Runes"] = true
L["Decimals"] = true
L["Desaturate When Dead"] = true
L["Detach"] = true
L["Detached"] = true
L["Detached or attached, and latency (Player only)."] = true
L["Dim on Hover"] = true
L["Draw a dragon gripping the end of the frame on elite, rare and boss units."] = true
L["Each frame keeps its own size and style."] = true
L["Each frame places it on its own. Moving it on one frame leaves the other alone."] = true
L["Edit in Mover"] = true
L["Edit link"] = true
L["Elapsed"] = true
L["Elite / Rare"] = true
L["Elite and rare marks only matter on Target."] = true
L["Elite Color"] = true
L["Elite Dragon"] = true
L["Empty Pip"] = true
L["Enable Cast Bar"] = true
L["Enable Class Power"] = true
L["Every part is the same on both frames, nothing flipped."] = true
L["Every part shares its size and style, and its position is mirrored. %s becomes a mirror image of %s."] = true
L["Everything else: sizes, colours, textures, fonts, borders, counts and timers."] = true
L["Fade the portrait while the mouse is over the frame, so text shown on hover reads over it."] = true
L["Failed"] = true
L["Fill and Cover Corners"] = true
L["Fill and Cover Corners needs the innermost ring's Gap at 0. Until then the model is fitted inside."] = true
L["Fill counter-clockwise."] = true
L["First frame"] = true
L["Fit Inside"] = true
L["Flipped left to right. If it sits on %s's left, it sits on %s's right, and growth directions reverse. Up and down stay the same."] = true
L["FOCUS"] = true
L["Focus Target"] = true
L["Focus Target can only be Blizzard when Focus is."] = true
L["Follow the Frame"] = true
L["For NPCs Use"] = true
L["Frame Source"] = true
L["Friendly"] = true
L["Glow Important Spells"] = true
L["Half"] = true
L["Health colour mode, so Target can colour by reaction."] = true
L["Height, colours, texture, interrupt marker."] = true
L["Height, texture, colours, background."] = true
L["Height, texture, colours."] = true
L["Hide Blizzard Player Cast Bar"] = true
L["Hide Out of Combat"] = true
L["Hide When Empty"] = true
L["Hide When Not Casting"] = true
L["Hostile"] = true
L["How a 3D portrait sits in the round middle: fitted inside the circle, filling it with its corners covered, or drawn as the 2D portrait."] = true
L["Icon side, spell name and timer sides, offsets."] = true
L["Icon size, how many, rows, borders, timers."] = true
L["Identical on both frames."] = true
L["Identity gate: park/hide verdicts with reasons, latches, recovery"] = true
L["Important Glow"] = true
L["In Front of the Bars"] = true
L["Indicator Info"] = true
L["Cannot delete the default profile"] = true
L["Cannot rename the default profile"] = true
L["Click-casting binding apply, hover, PreClick state"] = true
L["Click-casting will be disabled only while flying."] = true
L["Click-casting will be disabled while mounted/flying."] = true
L["Click-casting will no longer change your target."] = true
L["Click-casting will now also target the unit you cast on."] = true
L["Click-casting will stay active while flying."] = true
L["Click-casting will stay active while mounted/flying."] = true
L["Colour picker handover to/from Blizzard's picker"] = true
L["Created profile: %s"] = true
L["Dispel"] = true
L["Dispel overlay binds and colour resolution"] = true
L["Export failed: %s"] = true
L["Export for"] = true
L["External API callback fires (OnFramesSorted, etc.)"] = true
L["Flat raid layout and sorting"] = true
L["Frame Layout"] = true
L["Frame size, spacing, growth direction, container resize"] = true
L["FrameSort addon integration"] = true
L["Filter registry: custom filter import, scrub and reference rewrites"] = true
L["Group composition changes, throttling, sorting decisions"] = true
L["Inside Left"] = true
L["Inside Right"] = true
L["Interrupted"] = true
L["Interrupted / Failed"] = true
L["Interruptible"] = true
L["Keep Health Bar Inside Border"] = true
L["Keep Health Bar Inside Border is on (Frame page), so the resource bar keeps inside the border too"] = true
L["Keeps the link but shares nothing. Each frame keeps its current settings."] = true
L["Kick Not Ready"] = true
L["Layer"] = true
L["Link"] = true
L["Link %s to %s?\n\n%s's linked settings are copied to %s now, and from then on a change on either one changes the other."] = true
L["Link %s?\n\n%s's %s settings are copied to %s now."] = true
L["Link Two Frames"] = true
L["Link two frames so that changing one also changes the other. For each part of the frame, choose what the two frames share."] = true
L["Linked by default"] = true
L["Linked Frames"] = true
L["Linked to %s — %s. Linked settings changed here also change %s."] = true
L["linked with"] = true
L["Make Own Template"] = true
L["Mirror All"] = true
L["Mirrored"] = true
L["Move this ring one step in."] = true
L["Move this ring one step out."] = true
L["Moves the lower piece (the tail) left or right on its own."] = true
L["Neutral"] = true
L["Never linked: where each frame sits on screen, and whether it uses DandersFrames or Blizzard's frame."] = true
L["No bars"] = true
L["No frames are linked. Use Link Two Frames to link two."] = true
L["No position settings"] = true
L["Not Interruptible"] = true
L["Not linked. Each frame has its own."] = true
L["Not linked. Each frame keeps its own setting."] = true
L["On the Health Ring"] = true
L["On Top of Health Bar"] = true
L["On Top of Health Bar draws the resource bar over the health bar, wherever Anchor and the offsets put it. The other choices run it along that side of the frame and shorten the health bar to make room, so the health bar can't show through when the frame fades. Frames that don't show a resource bar keep the whole health bar."] = true
L["Only for position and direction."] = true
L["Only show this while the mouse is over the frame, fading in and out."] = true
L["Only used when the frames wrap into more than one row"] = true
L["Out of range and out of combat fading."] = true
L["Outer"] = true
L["Outer: the portrait's side, on the edge away from the frame."] = true
L["overlap"] = true
L["Part"] = true
L["PET"] = true
L["Pet"] = true
L["Pick two frames to link, like Focus and Target. A frame can be linked to one other frame at a time."] = true
L["Pick two frames, then Link."] = true
L["Pill"] = true
L["Pip Gap"] = true
L["Pips"] = true
L["PLAYER"] = true
L["Player and Target show different icons (resting, combat, leader)."] = true
L["Portrait"] = true
L["Portrait Alpha"] = true
L["Portrait: on the portrait's top and bottom edges, clear of auras and cast bars. Uses the frame when the portrait is off or sits inside the frame."] = true
L["Position & Direction"] = true
L["position mirrored"] = true
L["position mirrored, size and style shared"] = true
L["position shared"] = true
L["position, size and style shared"] = true
L["Positions mirror. %s keeps its own size and style."] = true
L["Preview Frames"] = true
L["PvP Icon"] = true
L["Quarter"] = true
L["Rare Color"] = true
L["Rare Elite Color"] = true
L["Reaction"] = true
L["Remaining"] = true
L["Remaining / Total"] = true
L["Remove this bar."] = true
L["Remove this ring."] = true
L["Removes this link. Both frames keep the settings they have now. Nothing is reset."] = true
L["Reset %s settings to defaults?\n\nThe linked settings on %s are reset too.\n\nThis cannot be undone."] = true
L["Resting Icon"] = true
L["Result"] = true
L["Ring"] = true
L["Ring draws health and power as rings round a round portrait, and the frame becomes a square of Ring Size. The cast bar stays a bar."] = true
L["Ring Size"] = true
L["Ring Text Template"] = true
L["Ring: Above"] = true
L["Ring: Below"] = true
L["Ring: Center"] = true
L["Ring: Left Side"] = true
L["Ring: Right Side"] = true
L["Rings"] = true
L["Rings: %d"] = true
L["Rounded Box"] = true
L["Row Spacing"] = true
L["Same"] = true
L["Same as Party Frames"] = true
L["Same on both frames."] = true
L["Same positions. %s keeps its own size and style."] = true
L["Same size and style. Each frame places it on its own."] = true
L["Second frame"] = true
L["Selection, hover, aggro and threat highlights."] = true
L["Separate"] = true
L["Separate All"] = true
L["Separate by default"] = true
L["Separate by default because it follows the way health fills, which mirroring does not flip."] = true
L["Separate by default for the same reason as Absorbs."] = true
L["Set 3D Portrait to 3D Model to change this."] = true
L["Set Frame Style to Bars to change this."] = true
L["Set Frame Style to Ring to change this."] = true
L["Settings search: breadcrumb resolution and navigation failures"] = true
L["Header show/hide and state-driver changes"] = true
L["Health bar value writes, including Reduced Max Health"] = true
L["Import for"] = true
L["Lua script errors and pcall failures"] = true
L["No bindings to clear."] = true
L["No profile to export"] = true
L["Personal Targeted Spells: cast pickup, target changes, and why a cast was skipped"] = true
L["Pet frame lifecycle and visibility"] = true
L["Pinned frames init, layout changes, boss handler, test mode"] = true
L["Popup and dialog config errors"] = true
L["Profile '%s' does not exist."] = true
L["Profile imported: %s"] = true
L["Profile load, save, switch, full refresh"] = true
L["Profile switch to '%s' queued (in combat)"] = true
L["Profiles include both Party and Raid settings. Exporting and importing always works on the profile as a whole, no matter which mode tab is selected above. Use the 'Export for' and 'Import for' checkboxes in each column to choose which mode's settings are included."] = true
-- ☠ DEBUG-LISTING TEXT IS NOT LOCALISED, AND MUST NOT BE ADDED BACK.
-- The `/df debug` listing used to print L[DF.DEBUG_GROUP_NAMES[g]] and L[r.desc],
-- which made every group heading and every command description a locale KEY —
-- around fifty developer-only strings ("container identity-gate dump", "audit
-- test-pool spell IDs against this client"). Those call sites now print raw; see
-- the note beside them in Core.lua.
--
-- Two reasons this is a rule and not a preference: CLAUDE.md's never-localize list
-- names slash-command diagnostics explicitly, and the packager's -S flag uploads
-- English source strings to the translation portal on the next build — once
-- developer text is in front of translators for ten languages, taking it back is a
-- portal cleanup rather than a git revert.
--
-- "Other" is deliberately NOT removed: it is also a general-purpose label with its
-- own readers, and is defined in the alphabetical block below.
L["Raid container position writes (jumping/stuck-position bug)"] = true
L["Range fading checks and cache decisions"] = true
L["Reload separators and init confirmation"] = true
L["Reload to finish turning on Unit Frames."] = true
L["Renamed profile: %s → %s"] = true
L["Reset bindings to defaults (Target + Menu). %d custom binding(s) removed."] = true
L["Role icon show/hide decisions and combat transitions"] = true
L["Secure header creation, attributes and re-anchoring"] = true
L["Secure position handler trigger and snippet runs"] = true
L["Settings that start out different on each frame."] = true
L["Settings window internals — slider drag paths, relayout"] = true
L["Shapes"] = true
L["Shared, but flipped left to right, so the frames face each other."] = true
L["Show Empower Stages"] = true
L["Show Hover State"] = true
L["Show Kick-Ready Mark"] = true
L["Show Latency"] = true
L["Show on Hover"] = true
L["Show Placeholder Frames in Test Mode"] = true
L["Show Portrait"] = true
L["Show Spark"] = true
L["Show Spell Target"] = true
L["Show Tail"] = true
L["Show the dragon and the border on this classification."] = true
L["Side"] = true
L["Single Bar"] = true
L["Sizes and positions are not copied from group frames."] = true
L["Size (0 = bar height)"] = true
L["Size & Position"] = true
L["Size & Style"] = true
L["Size (0 = frame height)"] = true
L["size and style shared"] = true
L["Size and style."] = true
L["Size, colours and what it shows."] = true
L["Size, style (3D, 2D, class), zoom, border."] = true
L["Slide In"] = true
L["Soft Edge"] = true
L["Softens the end of the fill."] = true
L["Some bars in this ring overlap and draw over each other."] = true
L["Space inside this ring, between it and the ring or portrait within."] = true
L["Spec Icon"] = true
L["Spell Name"] = true
L["Stops the health bar at the inner edge of the frame border instead of running under it, so the border sits over the frame background rather than over health. The resource bar keeps inside the border too."] = true
L["Switched to profile: %s (%s)"] = true
L["Tail Offset X"] = true
L["Tapped"] = true
L["TARGET"] = true
L["Target of Target can only be Blizzard when Target is."] = true
L["Target only exists when you have a target, so its rules usually differ."] = true
L["Targeted List cast pickup + why a cast was dropped, stop, interrupter lookup"] = true
L["Text Designer render and mirror state"] = true
L["Texture and atlas resolution, including missing-file fallback"] = true
L["Texture, colour, overshield glow."] = true
L["Texture, colour."] = true
L["The Aura Designer template."] = true
L["The bar runs the whole side while it matches the health bar"] = true
L["The corner it starts from, growth direction, offsets."] = true
L["The innermost ring is at the top."] = true
L["The lower piece, under the frame. Off on Boss frames, where each boss's cast bar sits under it."] = true
L["The rings, and which side each bar sits on."] = true
L["The setting is shared. Editing it on either frame changes both."] = true
L["The Text Designer template, fonts and colours."] = true
L["These usually differ between the two frames. You can still link them."] = true
L["Thickness, colour, glow."] = true
L["This part has nothing to place, so only its size and style can be linked."] = true
L["TOT"] = true
L["ToT"] = true
L["Turn off %s to change this"] = true
L["Turn on %s to change this"] = true
L["Turn On and Reload"] = true
L["Turn on Show Border to use this"] = true
L["Turn on Unit Frames first."] = true
L["Turning Unit Frames on or off requires a UI reload to take effect.\n\nReload now?"] = true
L["Turning it on or off stays separate on each frame."] = true
L["Unit Frames couldn't load: %s."] = true
L["Unit Frames handles the Blizzard player frame."] = true
L["Unit Frames is turned off for this character in the AddOns list."] = true
L["Unit Icons"] = true
L["Unlink"] = true
L["Unlink %s and %s?\n\nBoth keep their settings as they are now. They just stop changing together."] = true
L["When it shows."] = true
L["When the frame shows (combat, group, target)."] = true
L["Where incoming heals sit on the bar."] = true
L["Where it sits, offsets."] = true
L["Where its text and markers sit, left and right offsets."] = true
L["Where the bar sits on the frame. Along a side (Placement), only the Anchor's part along that side counts, and only for a bar shorter than the side: left, centre or right on a top or bottom side; top, middle or bottom on a left or right side."] = true
L["Where the shield sits on the bar."] = true
L["Where the tooltip opens."] = true
L["Where things sit on the frame: which side, which corner, offsets, and which way icons grow."] = true
L["Which buffs show (Player shows yours, Target shows all)."] = true
L["Which debuffs show (Target shows enemy debuffs)."] = true
L["Which edge it sits on, offsets."] = true
L["Which side each text sits on. Mirrored text is flipped when drawn; the Text Designer template itself is not changed."] = true
L["Which side of the frame it is on, offsets."] = true
L["Width, height, scale and frame fading."] = true
L["Your bindings were copied to this new profile. You can customize it in the Profiles tab."] = true
L["clear stuck auto-layout overrides"] = true
L["console page"] = true
L["Turns every category on except the noisy ones, which log many lines per frame during layout and sorting."] = true
L["Two click-casting addons on the same frames fight over every click."] = true
L["Enable those only while reproducing a layout or sorting bug."] = true
L["debug commands"] = true
L["Debug logging"] = true
L["Defensives"] = true
L["dev build"] = true
L["Dev tools (alpha/beta builds only)"] = true
L["hide test frames"] = true
L["list debug commands (on/off toggles debug logging)"] = true
L["lock/unlock party frames"] = true
L["lock/unlock raid frames"] = true
L["open settings"] = true
L["open the debug console page"] = true
L["reset party + raid profiles to defaults"] = true
L["reset settings window size/position"] = true
-- (Removed) the block of debug-command descriptions that used to live here. The
-- previous note explained that they were locale KEYS because Core.lua's listing did
-- L[r.desc] — that is no longer true, and the whole class is now printed raw. See
-- the ☠ note at the top of this file before adding any of them back.
-- Test-panel raid-grey reason for the Targeted List. Replaces the old shared
-- string, which explained the group cast-fingerprint matching that no longer exists.
L["Search..."] = true
L["Search Results"] = true
L["Search unavailable during combat"] = true
L["No results found"] = true
L["No settings found.\nTry different keywords."] = true
L["(click header to edit)"] = true
L["(%d found)"] = true
-- Breadcrumb button on a search result. Two-part, like every other DF tooltip: the
-- button's own label already names the destination, so the title is the ACTION.
-- ("Go to %s" retired with it -- it had exactly one consumer, this tooltip.)
L["Show me"] = true
L["Open this setting's own page and highlight it."] = true
L["Show In Combat"] = true
L["Show Out of Combat"] = true
-- Misc GUI fallback strings (banner / confirm)
L["Does NOT work in Mythic+ keystones. In combat, results may be slightly delayed."] = true
L["Updates instantly, including in combat and Mythic+. Each tracked buff that is missing shows its own icon."] = true
-- Footer support links (Discord / PayPal / Patreon)
L["Need support? Join our Discord"] = true
L["Needs attention"] = true
L["Join the DandersFrames Discord"] = true
L["Settings to include"] = true
L["Status Icons"] = true
L["show DandersFrames users in your group"] = true
L["Support / diagnostics"] = true
L["Support with PayPal"] = true
L["Support DandersFrames Development"] = true
L["Support with Patreon"] = true
L["Support DandersFrames on Patreon"] = true
L["Reset ALL aura configurations to defaults?\n\nThis cannot be undone."] = true

L["    Show Frame Glow"] = true
-- Designer Templates (Aura/Text Designer template bar)
L["Template:"] = true
L["Inherit (Global)"] = true
L["Duplicate"] = true
L["Rename"] = true
L["Name the new template:"] = true
L["Name the duplicated template:"] = true
L["Rename template:"] = true
L["Delete template \"%s\"? Anything using it reverts to Default."] = true
L["Pick an Aura Designer template below for this layout. 'Inherit (Global)' follows your global one."] = true
L["Pick a Text Designer template below for this layout. 'Inherit (Global)' follows your global one."] = true
-- ClickCasting UI strings
L["Higher priority wins"] = true
L["Hold Alt"] = true
L["Hold Ctrl"] = true
L["Hold Shift"] = true
L["A newer version is available (%s). Get it on CurseForge."] = true
L["A-Z"] = true
L["Active Bindings"] = true
L["Active Bindings (%d)"] = true
L["Active:"] = true
L["Advanced"] = true
L["Alert Below (%)"] = true
L["Alert Below (seconds)"] = true
L["Alert Text"] = true
L["All"] = true
L["Always"] = true
L["Any Buff"] = true
L["Any Target"] = true
L["At least one spell ID must stay ticked. Untick the spell itself to stop tracking it."] = true
L["Attack Ping"] = true
L["Apply to Frames:"] = true
L["Are you sure?"] = true
L["Aura Designer Template"] = true
L["Auto-Create Profiles"] = true
L["Auto-create profiles for loadouts"] = true
L["Binding:"] = true
L["Bindings only cast their assigned spell"] = true
L["cast a resurrection spell instead."] = true
L["Blizzard's built-in click-casting may conflict with\nDandersFrames click-casting settings.\n\nWe recommend clearing Blizzard's bindings from\nframes where you use DandersFrames bindings."] = true
L["Bind Action"] = true
L["Bind Item"] = true
L["Bind Spell"] = true
L["Blizzard Click-Casting"] = true
L["BG Carrier Icon"] = true
L["Combat Icon"] = true
L["Enable Combat Icon"] = true
L["Shows crossed swords on a party/raid member who is in combat."] = true
L["Cancel"] = true
L["Cast on mouse down"] = true
L["Click-casting on a unit frame fires when you press the mouse button (down) instead of releasing it (up). Applies to mouse clicks on frames only — keyboard binds are unaffected."] = true
L["Categories"] = true
L["Changes the Blizzard game setting 'nameplateShowOffscreen', which decides whether enemies outside your view still get a nameplate. This feature spots casts by watching the game's enemy nameplates, so with the setting off an enemy casting behind you is missed until you turn to face it — even if you have it targeted. Note that this is a game setting, not a DandersFrames one: it applies to your whole account and changes the game's nameplates everywhere."] = true
L["Changing the addon language requires a UI reload to take effect.\n\nReload now?"] = true
L["Character"] = true
L["Choose Icon"] = true
L["Create Custom Macro"] = true
L["Clear"] = true
L["Clear All Bindings"] = true
L["Clear Blizzard Bindings"] = true
L["Clearing is permanent — Blizzard's click-casting bindings cannot be restored afterwards."] = true
L["Click item slot to bind"] = true
L["Click macro to bind"] = true
L["Click spell to bind"] = true
L["Click to bind..."] = true
L["Click to edit"] = true
L["Click-Casting"] = true
L["Click-Casting Addon Conflict"] = true
L["Combat Only"] = true
L["Compact"] = true
L["Compatible Bindings"] = true
L["Compatible Only"] = true
L["Completely enable or disable the Party or Raid frame system. Disabled modes are never created, consuming zero performance in the background. Requires a UI reload to apply."] = true
L["Condition"] = true
L["Confirm"] = true
L["Copy"] = true
L["Crisp Font Rendering (SDF)"] = true
L["Custom"] = true
L["Dead + In combat: Cast Battle Res (Rebirth, etc.)"] = true
L["Dead + Out of combat: Cast Mass Res or normal Res"] = true
L["Delete"] = true
L["Deleted Filter"] = true
L["Disable Only While Flying"] = true
L["Disable While Mounted"] = true
L["Disable while mounted/flying"] = true
L["Disabled"] = true
L["Edit Binding"] = true
L["Edit Copy"] = true
L["Edit Macro"] = true
L["Enable"] = true
L["Enable Anyway"] = true
L["Disable in PvP"] = true
L["Enabled"] = true
L["Enter new profile name:"] = true
L["Exclude Self"] = true
L["Pinned frames are a party/raid feature. Leave on to keep them hidden in arena and battlegrounds, where the constant unit churn can hurt performance. Applies to both party and raid pinned sets."] = true
L["Export"] = true
L["For expiry colour, set the %s in Appearance."] = true
L["For items/macros that need @cursor, @mouseover, etc. Consumes the keybind and prevents action bar use."] = true
L["For nameplates & world units. %sDoes not work with action bar binds.%s"] = true
L["Frames: %s"] = true
L["Friendly Boss NPCs"] = true
L["Friendly Only"] = true
L["General"] = true
L["Global Keybind:"] = true
L["Glyph"] = true
L["Go Back"] = true
L["Grid"] = true
L["Having multiple click-casting addons enabled\nmay cause conflicts and unexpected behavior.\n\n%sUse at your own risk!%s"] = true
L["Holy Bulwark and Sacred Weapon share the same aura signature and cannot be tracked separately. Both buffs will trigger this single indicator."] = true
L["Hostile Only"] = true
L["Ignore"] = true
L["Improvements"] = true
L["Import"] = true
L["Import All"] = true
L["Import All (%d)"] = true
L["Import Click Casting Profile"] = true
L["Compatible (%d)"] = true
L["In Any Buff"] = true
L["In Combat Only"] = true
L["In My Buffs"] = true
L["Incompatible Bindings"] = true
L["Items"] = true
L["LOADOUT ASSIGNMENTS"] = true
L["List"] = true
L["Macro Options:"] = true
L["Macro Text:"] = true
L["Macros"] = true
L["Makes this binding work everywhere, consuming the keybind."] = true
L["Mouseover"] = true
-- Quick Macro Builder pattern labels
L["Mouseover → Target → Self (Helpful)"] = true
L["Mouseover → Target (Helpful)"] = true
L["Mouseover Only (Helpful)"] = true
L["Mouseover → Target (Harmful)"] = true
L["Focus → Mouseover → Target"] = true
L["Name:"] = true
L["New"] = true
L["New Feature"] = true
L["New Features"] = true
L["New Profile"] = true
L["No default profile set"] = true
L["Not Set"] = true
L["Open the Profiles tab to manage profiles"] = true
L["Or enter Icon ID:"] = true
L["Other Frames"] = true
L["Others Only"] = true
L["Out of Combat Only"] = true
L["Out of combat"] = true
L["Press any key, mouse button, or scroll wheel\n(with modifiers if desired)"] = true
L["Press key/click/scroll..."] = true
L["Priority:"] = true
L["Profile Settings"] = true
L["Profile: %s"] = true
L["Profiles"] = true
L["Quick Bind"] = true
L["Quick Bind Mode"] = true
L["Quick Macro"] = true
L["Remove all bindings from the current profile."] = true
L["When this tooltip appears while you are out of combat. Always shows it on hover; a Hold option requires that key; Never suppresses it."] = true
L["When this tooltip appears while you are in combat, independently of the out-of-combat setting. Set this to Never and no key will reveal it mid-fight. Press or release a Hold key while already hovering and the tooltip follows immediately."] = true
L["Reset to Defaults"] = true
L["Res + Mass"] = true
L["Res + Mass + Combat"] = true
L["Save"] = true
L["Selecting an option will disable the other addon(s)\nand reload your UI."] = true
L["Show:"] = true
L["Smart Res:"] = true
L["Smart Resurrection"] = true
L["Spec Default"] = true
L["Spells"] = true
L["Sync from WoW"] = true
L["Target"] = true
L["Target of Target"] = true
L["Target Type:"] = true
L["Target Unit"] = true
L["Target on cast"] = true
L["Target unit when click-casting"] = true
L["Also make this unit your target when you click-cast on it. Overrides the global 'Target unit when click-casting' setting."] = true
L["toggle the test mode panel"] = true
L["When enabled, click-casting a spell on a frame also makes that unit your target. Individual bindings can override this in the binding editor."] = true
L["When using any spell binding on a dead target,"] = true
L["Targeting Fallback:"] = true
L["Targeting: %s"] = true
L["This allows normal clicking on unit frames to select targets while traveling."] = true
L["This includes druid flight form, but not ground mounts."] = true
L["This warning will not appear again after confirming."] = true
L["Use"] = true
L["Use DandersFrames"] = true
L["Use %s"] = true
L["Using spec default"] = true
L["View Imported Macro"] = true
L["When disabled: Click spell to open Binding Editor."] = true
L["When enabled, a new profile will be automatically"] = true
L["When enabled, click-casting bindings will be temporarily disabled while you are mounted or in druid flight form."] = true
L["When enabled, click-casting bindings will be temporarily disabled while you are in a flying state."] = true
L["When enabled: Click spell, press key to bind instantly."] = true
L["Works when hovering frames. Action bars work when not hovering."] = true
L["YOUR PROFILES"] = true
L["%d binds"] = true
L["[Linked]"] = true
L["[Override]"] = true
L["[Unassigned]"] = true
L["Auto-create disabled"] = true
L["Loadout expects: %s"] = true
L["No loadout detected"] = true
L["Profile matched to loadout"] = true
L["Will auto-create on switch"] = true
L["unknown error"] = true
L["— (shared across specs)"] = true
L["— click to edit"] = true
-- StaticPopup dialog strings (ClickCasting)
L["Copy this string to share your profile:"] = true
L["Done"] = true
L["Don't show this warning again"] = true
L["Draw above frame border"] = true
L["Create"] = true
L["Create, duplicate, rename or delete a template."] = true
L["Delete profile '%s'?\n\nThis cannot be undone."] = true
L["Enter name for copy of '%s':"] = true
L["Enter new name for '%s':"] = true
L["Export failed. Please try again or check for errors."] = true
L["Import failed. Please try again or check for errors."] = true
L["Import failed: %s"] = true
L["OK"] = true
L["Paste a profile string to import:"] = true
L["Reset all bindings to defaults?\n\nThis will set:\n• Left Click = Target Unit\n• Right Click = Open Menu\n\n%sThis cannot be undone.%s"] = true
-- Dialogs.lua dynamic strings
L["Delete macro '%s'?\nAny bindings using this macro will be removed."] = true
L["Delete imported macro '%s'?\nAny bindings using this macro will be removed.\n\n(The original WoW macro will not be affected)"] = true
L["%s detected.\n\nWhich click-casting addon would you like to use?"] = true
L["This profile was created for %s%s%s.\nSome bindings may not be compatible with %s%s%s."] = true
L["Some bindings use spells that are not available\nto your current class or specialization."] = true
L["Some changes only take effect after a reload."] = true
L["Profile: %s%s%s\n%s%d compatible%s   %s%d incompatible%s   %s%d total%s"] = true
-- ClickCasting UI strings (additional)
L["Add #showtooltip"] = true
L["Add /stopcasting"] = true
L["Bound: %s"] = true
L["Character Import"] = true
L["Create Macro"] = true
L["Custom Macro"] = true
L["Enter a spell name above..."] = true
L["General Import"] = true
L["Import WoW Macros"] = true
L["Left-click to add/edit binding"] = true
L["Left-click to select"] = true
L["Left-click: Bind"] = true
L["New Binding"] = true
L["No item equipped"] = true
L["No macros match the current filter."] = true
L["No macros yet.\nClick '+ New' to create one or 'Import' to import from WoW."] = true
L["Pattern:"] = true
L["Preview:"] = true
L["Quick Macro Builder"] = true
L["Right-click to delete"] = true
L["Right-click to save"] = true
L["Right-click: Edit/View"] = true
L["Selected: %d"] = true
L["Spell:"] = true
L["USE"] = true
-- End ClickCasting UI strings
L["    Show ZZZ Icon"] = true
L["%d - %d players"] = true
L["%d bindings"] = true
-- The way IN, on a settings row's footer strip: what is left behind the click
-- once the row's commonly-changed controls are drawn on the plate itself.
L["%d more settings"] = true
-- ...and what the same corner offers instead when there is nothing left
-- behind the click: the settings are all on the row, so the way in becomes
-- a way to keep them open beside another page.
L["Pin settings in popout"] = true
L["%d of %d IDs"] = true
L["%d of %d on"] = true
L["%d of %d tracked"] = true
-- The header on a CURATED custom filter once some of its spells are ticked off. The plain
-- form below still serves every other case, so an ordinary filter's header never changes.
L["%d of %d spells"] = true
L["%d override"] = true
L["%d overrides"] = true
L["%d players"] = true
-- A settings row with nothing on its plate is a one-line button: its corner
-- says how many settings are behind the click.
L["%d settings"] = true
L["%d spells"] = true
L["%d-%d players"] = true
L["%d-%d%%"] = true
L["%d-%ds"] = true
L["%d%% and above"] = true
L["%ds and above"] = true
L["%s (Copy)"] = true
L["%s (Ranks %d-%d)"] = true
L["%s or %s"] = true
L["Profile reset to defaults: %s"] = true
L["(offline)"] = true
L["+ Import Filter"] = true
L["+ New Buff Filter"] = true
L["Higher numbers draw on top of lower ones. Every Frame Level in DandersFrames uses the same scale, counted up from the unit frame, so you can compare them directly."] = true
L["1"] = true
L["20 players (fixed)"] = true
L["20 (Fixed)"] = true
L["\"%s\" will be overwritten."] = true
L["A layout with this name already exists in %s"] = true
L["A profile with this name already exists"] = true
L["A to Z"] = true
L["A UI reload is needed"] = true
L["Abbreviate"] = true
L["Above"] = true
L["Above Health Bar"] = true
L["Above Owner"] = true
L["Above Party"] = true
L["Above Raid"] = true
L["Absorb Amount"] = true
L["Absorb Shield"] = true
L["Absorbs"] = true
L["Actions"] = true
L["Active"] = true
L["Add"] = true
L["active"] = true
L["Remove this pinned set? Its members and settings will be lost."] = true
L["Add Color Stop"] = true
L["Add from a Filter"] = true
L["Add from a Spell"] = true
L["Add from Database"] = true
L["Add Group"] = true
L["Add Indicator"] = true
L["Add Item"] = true
L["Add Layout"] = true
L["Add Offline Player"] = true
L["Add players from the roster\nor use quick add buttons"] = true
L["Add Text Element"] = true
L["Added #%d as an unknown spell ID — name and icon will show if the ID is valid."] = true
L["Added %s."] = true
L["Additive (ADD)"] = true
L["Affected Elements"] = true
L["AFK"] = true
L["AFK Icon"] = true
L["AGGRO"] = true
L["Aggro Flag"] = true
L["Aggro Highlight"] = true
L["Alignment"] = true
L["All %s movers are turned off under DandersFrames in /mover config."] = true
L["All Buffs"] = true
L["All Categories"] = true
L["All Classes"] = true
L["All Debuffs"] = true
L["All Frames"] = true
L["All Frames lifts every unit frame while the mouse is on any of them, so the whole group is readable and clickable."] = true
L["All good. Nothing needs your attention."] = true
L["All Incoming"] = true
L["All players in a unified grid. Sorting applies raid-wide."] = true
L["Alpha"] = true
L["Alphabetical"] = true
L["Alphabetical (within class/role)"] = true
L["Order Applied"] = true
L["Already added."] = true
L["Already in this filter."] = true
L["Already tracked in Any Buff."] = true
L["Already tracked in My Buffs."] = true
L["Always First"] = true
L["Always Green"] = true
L["Always Last"] = true
L["Addon Language"] = true
L["Adds a thin mana bar to your own power bar while it shows another power: druid forms, Shadow, Elemental or a vehicle. Only on the frame that shows you."] = true
L["Adjust For Frame Border"] = true
L["Anchor"] = true
L["Anchor To"] = true
L["Animate"] = true
L["Animated Border"] = true
L["Any buff in the spell database, from any caster — including your own."] = true
L["Auto layout \"%s\" is active. Unlock it from the Auto Layouts page to move its frames."] = true
L["Appearance"] = true
L["Members"] = true
L["Setup"] = true
L["pinned"] = true
L["Apply to All"] = true
L["Arcane Intellect (Mage)"] = true
L["Arena"] = true
L["Arena header will show using raid1-5 unit IDs"] = true
L["Arena mode %sDISABLED%s"] = true
L["Run %s again to turn this off."] = true
L["Attach the handle to the container, the first visible unit, or the last visible unit."] = true
L["Attach To"] = true
L["Attached (into health)"] = true
L["Attached (overflows)"] = true
L["Attached (wraps back)"] = true
L["Attached to Health"] = true
L["Attached to Owner"] = true
L["Aura Designer"] = true
L["Aura Designer Alpha"] = true
L["Aura Designer is active alongside Buffs."] = true
-- The Aura Designer pitch on the Buff Bar page, shown only while AD is OFF — so it
-- is a first-contact line, and the one chance to say what AD actually is.
--
-- It replaces a version that opened "Want per-spell control?" and then listed four
-- DECORATIONS (expiry glyphs, duration bars, borders, sounds). Those are flavours of
-- one idea; they missed the thing that separates AD from a bar, which is that the
-- FRAME can respond, not just the icon row.
--
-- ⚠ Every claim here is deliberately checkable, because a promo banner that
-- oversells is worse than none:
--   recolour the health bar  -> the tint effect (tintWholeBar)
--   ring the frame           -> frame border effects
--   flash a corner icon      -> a placed indicator at a fixed anchor
--   play a sound             -> Sound Alerts
--   per filter               -> a filter can OWN an effect or sit in its trigger
--                               list ("@preset:"/"@custom:", 12.1 alpha 18)
--
-- ⚠ "Per spell, or per filter" is load-bearing and was verified, not assumed: the
-- layout-GROUP frame effects were reverted in that same batch, superseded by the
-- filter-as-trigger primitive. The per-filter claim is true through that route, not
-- through groups — if the filter route is ever dropped, this clause goes with it.
L["The buff bar shows auras. The Aura Designer makes the frame react to them — recolour the health bar, ring the frame, flash a corner icon, play a sound. Per spell, or per filter."] = true
L["The shape each line of frames takes. Rows run left to right, Columns run top to bottom."] = true
L["The shape each raid group takes. Columns stack the five players downward and run the groups across; Rows lay them out sideways and stack the groups down.\n\nThe 'Groups Before Wrap' setting below counts the GROUPS, not the players."] = true
L["Aura Duration Update Rate"] = true
L["Auras"] = true
L["Auras Alpha"] = true
L["Auto (Spec Default)"] = true
L["Auto Layouts"] = true
-- SINGULAR, and it exists alongside the plural above on purpose: the plural names the
-- PAGE, this names ONE layout, and it is only ever used as the kind suffix on a
-- layout's own name. Same split as Pinned / L["Pinned Frames"].
L["Auto Layout"] = true
L["Auto Layout \"%s\" is active"] = true
-- "<name> (<kind>)" for the template sharing tooltip's user list. A pinned set or an
-- auto layout is called whatever the player called it, so without the suffix the list
-- read "Also used by: test" and named neither the kind nor the page to find it on.
-- ⚠ Translators: both slots are filled at runtime -- %1 is the player's own name for
-- the thing and is never translated, %2 is the kind.
L["%s (%s)"] = true
L["Auto Layouts change your raid frames by content. Party frames are not affected."] = true
L["Auto Layouts is a Raid-only feature. Switch to Raid mode to configure automatic layout switching based on content type and group size."] = true
L["Auto Layouts module not loaded."] = true
L["Auto-add DPS"] = true
L["Auto-add Healers"] = true
L["Auto-add Tanks"] = true
L["Auto-detect (your class's buff)"] = true
L["Auto (use client language)"] = true
L["Auto-Populate"] = true
L["Auto-profile \"%s\" activated (%s, %d players)"] = true
L["Auto-profile deactivated (profile deleted)"] = true
L["Auto-profile deactivated, using global settings"] = true
L["Auto-Switch by Spec"] = true
L["Auto-switched to profile: %s"] = true
L["Auto-switching disabled"] = true
L["Automatically add players by role when they join your group."] = true
L["Automatic"] = true
L["Available Profiles"] = true
L["Back to Effects"] = true
L["Background"] = true
L["Background Alpha"] = true
L["Background Color"] = true
L["Background Fill"] = true
L["Background Mode"] = true
L["Background Only"] = true
L["Background Only: Normal solid background\nMissing Health Only: Shows colored bar where health is missing\nBoth: Shows both"] = true
L["Background Texture"] = true
L["Bar Color"] = true
L["Bar Height"] = true
L["Bar Style"] = true
L["Bar Width"] = true
L["Bars"] = true
L["Battle Shout (Warrior)"] = true
L["Battlegrounds"] = true
L["Below"] = true
L["Below Health Bar"] = true
L["Below Owner"] = true
L["Below Party"] = true
L["Below Raid"] = true
L["Binding Tooltips"] = true
L["Binds"] = true
L["BINDS"] = true
L["GLOBAL"] = true
L["Bleed / Enrage"] = true
L["Blend Mode"] = true
L["Blessing of the Bronze (Evoker)"] = true
L["Blizzard"] = true
L["Blizzard Frames"] = true
L["Blizzard party and raid frames are still showing"] = true
L["Blizzard party frames are still showing"] = true
L["Blizzard raid frames are still showing"] = true
L["Border"] = true
L["Border Alpha"] = true
L["Border Blend Mode"] = true
L["Blend Colors Smoothly"] = true
L["Border Color"] = true
L["Border Color Source"] = true
L["Border Inset"] = true
L["Border Offset X"] = true
L["Border Offset Y"] = true
L["Border Opacity"] = true
L["Border Shadow"] = true
L["Border Style"] = true
L["Border Texture"] = true
L["Border Thickness"] = true
L["Boss Debuffs"] = true
L["Boss, Role, and Priority debuffs stay visible even when their duration is over the threshold."] = true
L["Clock"] = true
L["Color this stop by each unit's own class."] = true
L["Classic"] = true
L["Classification"] = true
L["DF Smooth"] = true
L["DF Stops"] = true
L["Color by Time Remaining"] = true
L["Colors"] = true
L["Damager"] = true
L["DandersFrames now has Unit Frames: player, target, focus, pet and boss frames.\n\nWould you like to try them? Yes turns them on and reloads your UI. You can turn them on or off any time from the Modules page."] = true
L["Role"] = true
L["Role Colors"] = true
L["Role Debuffs"] = true
L["Static"] = true
L["Style"] = true
L["Blend"] = true
L["Disable"] = true
L["Gradient End Color"] = true
L["Gradient Start Color"] = true
L["Modulate"] = true
L["Modules"] = true
L["Modules page"] = true
L["Shadow Offset X"] = true
L["Shadow Offset Y"] = true
L["Shadow Size"] = true
L["Both"] = true
L["Bottom"] = true
L["Bottom Center"] = true
L["Bottom Edge"] = true
L["Bottom Left"] = true
L["Bottom Right"] = true
L["Bottom to Top"] = true
L["Buff Icon"] = true
L["Buff Tooltips"] = true
L["Buffs"] = true
L["Bug Fixes"] = true
L["Buffs are disabled. Aura Designer is managing your auras."] = true
L["Buffs from your own class, and only when you cast them."] = true
L["Buffs to Check (Manual Mode)"] = true
L["Built-in filters can't be renamed or deleted."] = true
L["By Power Type"] = true
L["Cancel Fade on Dispellable Debuff"] = true
L["Cannot delete Default profile."] = true
-- Orphaned: test mode is no longer REFUSED while unlocked, it just leaves up the
-- frames unlock still needs. Superseded by "Test frames stay visible while frames
-- are unlocked...". Kept until the locale audit sweeps orphans across all locales.
L["Cannot Edit"] = true
L["Cannot enter test mode during combat."] = true
L["Cannot toggle arena mode during combat"] = true
L["Cannot toggle test mode during combat."] = true
L["Cannot unlock frames during combat."] = true
L["Cannot use this action in combat."] = true
L["CC effects like stuns, roots, and incapacitates."] = true
L["Center"] = true
L["Center Left"] = true
L["Center Right"] = true
L["Center (Horizontal)"] = true
L["Center Mode"] = true
L["Center (Vertical)"] = true
L["Center of Group"] = true
L["Choose which groups to display."] = true
L["Click-casting changes require a UI reload to take effect.\n\nReload now?"] = true
L["Click-casting conflicts with %s"] = true
L["Click-casting conflicts with another addon"] = true
L["Class"] = true
L["Class Color"] = true
L["Class Color Alpha"] = true
L["Class Colors"] = true
L["Class Filter"] = true
L["Class Priority"] = true
L["Clear All"] = true
L["Clear Log"] = true
L["Click to edit"] = true
L["Change this layout's name, or the player range that activates it."] = true
L["Click to sync Party & Raid %s settings.\nChanges in one mode will automatically apply to the other."] = true
L["Click %sEdit Settings%s on a profile to customise it. This takes you to the settings tabs with an editing banner at the top. While editing, any setting you change is stored as an override for that profile only."] = true
L["Click %sExit Editing%s when done. Your overrides are saved to the profile. If you change a setting back to match global, the override is automatically removed."] = true
L["Click-cast profile: %s"] = true
L["Clip Health Bar"] = true
L["Close"] = true
L["Collapse All"] = true
L["Color"] = true
L["Color by Dispel Type"] = true
L["Color by Time"] = true
L["Color Mode"] = true
L["Color Picker"] = true
L["Color shown when in combat to indicate the handle is locked."] = true
L["Colors page"] = true
L["Colours for each dispel type, used by the dispel overlay and the debuff-icon border (when Color by Dispel Type is on). Reset restores the game's colours."] = true
L["Columns"] = true
L["Columns Grow From"] = true
L["Combat"] = true
L["Combat Color"] = true
L["Combat Limitation: Players who join during combat appear when combat ends."] = true
L["Combat Limitation: Players who join your group during combat appear when combat ends."] = true
L["Combat Limitation: With Hide from Main Frames on, players who join during combat appear when combat ends."] = true
L["Coming in a later update."] = true
L["Coming soon"] = true
L["Console"] = true
L["Consumables"] = true
L["Container"] = true
L["Content"] = true
L["Content type filters configured in Party tab."] = true
L["Content Types"] = true
L["Content:"] = true
L["Controls how multiple defensive icons are arranged."] = true
L["Copied %d settings from %s to %s."] = true
L["Copied settings from %s to %s."] = true
L["Copies these settings from %s to %s."] = true
L["Copy %s Settings"] = true
L["Copy %s settings from %s to %s?"] = true
L["Copy %s settings to %s?"] = true
L["Copy all settings between Party and Raid modes."] = true
L["Copy Layout"] = true
L["Copy Profile"] = true
L["Copy Settings"] = true
L["Copy To"] = true
L["Copy this string to share this filter. It will import as a custom filter."] = true
L["Copy this string to share this filter:"] = true
L["Copy to Clipboard"] = true
L["Copy to Party"] = true
L["Copy to Raid"] = true
L["Corners Only"] = true
L["Create Empty"] = true
L["Create Filter"] = true
L["Create Layout"] = true
L["Create layouts below for different player ranges within each content type. Layouts only store settings that %sdiffer%s from your global settings — everything else is inherited automatically."] = true
L["Create New Profile"] = true
L["Create separate frame groups to pin specific players like tanks, healers, or key raid members, or to track NPC frames. Add players using the Members tab."] = true
L["Created new profile: %s"] = true
L["Crowd Control"] = true
L["Current HP"] = true
L["Current Power"] = true
L["Current Profile"] = true
L["CURRENT STATUS"] = true
L["Curse"] = true
L["Cursor"] = true
L["Cycle Next CC Profile"] = true
L["Cycle Next Profile"] = true
L["Custom Buff Filters"] = true
L["Custom Color"] = true
L["Custom Dead Background"] = true
L["Custom Health Color"] = true
L["Custom Power Color"] = true
L["Custom Spell ID"] = true
L["Custom Static Text"] = true
L["Custom Text"] = true
L["Customize class colors used throughout DandersFrames. Changes apply to health bars, name text, borders, and all other class-colored elements."] = true
L["Customize duration colors on the %s."] = true
L["Customize resource bar colors per power type. Shared across party and raid frames."] = true
L["Cut"] = true
L["Auto-Profile Overrides"] = true
L["DandersMover is disabled. Re-enable it in the AddOns list, or turn on Enable Permanent Mover under Frame options for a basic drag handle."] = true
L["Darken Amount"] = true
L["Darken Behind Gradient"] = true
L["Dashed Border"] = true
L["Dead"] = true
L["Dead / Offline / Ghost"] = true
L["Dead / Offline / Ghost / AFK"] = true
L["Dead Background Color"] = true
L["Dead/Offline Fading"] = true
L["Death Knight"] = true
L["Debuff Icon"] = true
L["Debuff Tooltips"] = true
L["Debuffs"] = true
L["Debuffs applied by dungeon and raid bosses."] = true
L["Debuffs Blizzard flags as high priority."] = true
L["Debuffs Blizzard flags as important for your role."] = true
L["Debuffs that can be dispelled. Use the dropdown below to choose which dispels count."] = true
L["Debuffs that can be dispelled. Which dispels count is set just below."] = true
L["Debug"] = true
L["Debug Log Export (Filtered)"] = true
L["Debug Log Export (part %d of %d)"] = true
L["Next Part"] = true
L["Debug console module not loaded."] = true
L["Debug logging %s"] = true
L["Debug logging is on"] = true
L["Decimal Places"] = true
L["Default"] = true
L["Default (Slot Order)"] = true
L["Defensive Filters"] = true
L["Defensive Icon"] = true
L["Defensive Icon Alpha"] = true
L["Defensive Icon Tooltips"] = true
L["Delete Binding"] = true
L["Delete Current Profile"] = true
L["Delete filter \"%s\"? It will also be removed from every profile that uses it."] = true
L["Delete Filter"] = true
L["Delete Layout"] = true
L["Delete Macro"] = true
L["Delete Profile"] = true
L["Delete Template"] = true
L["Delete layout \"%s\"?"] = true
L["Deleted profile: %s"] = true
L["Demon Hunter"] = true
L["Detailed"] = true
L["Dialog"] = true
L["Direction"] = true
L["Disable in Combat"] = true
L["disabled"] = true
L["Disabling or enabling the Blizzard frames requires a UI reload to take full effect.\n\nReload now?"] = true
L["Disease"] = true
L["Dispel Overlay"] = true
L["Dispel Overlay Alpha"] = true
L["Dispel Text"] = true
L["Dispel Type Colors"] = true
L["Dispel Type"] = true
L["debuffs your current spec can remove."] = true
L["every debuff that can be dispelled, including ones you can't remove."] = true
L["Never light the overlay for Magic debuffs."] = true
L["Never light the overlay for Curse debuffs."] = true
L["Never light the overlay for Poison debuffs."] = true
L["NEW"] = true
L["Never light the overlay for Disease debuffs."] = true
L["Never light the overlay for Bleed effects, including a Dwarf's own Stoneform bleeds."] = true
L["From Any Player"] = true
L["Cast By You"] = true
L["Debuffs a player or their pet applied, including you: Sated, Forbearance and the like. Show adds them; Hide removes them."] = true
L["Debuffs you or your pet applied. Show adds them; Hide removes them."] = true
L["Debuffs no player or pet applied: from bosses, mobs and the environment. Show adds them; Hide removes them, leaving only player-cast debuffs."] = true
L["Important"] = true
L["Raid In Combat"] = true
L["Debuffs Blizzard flags as important (its IMPORTANT filter). Not the same set as the Highlight card, which marks boss, role and priority debuffs."] = true
L["By Me"] = true
L["Which debuffs the Dispellable row means."] = true
L["ones you can dispel."] = true
L["any debuff with a dispel type."] = true
L["Dispellable Debuffs"] = true
L["Discovered"] = true
L["Display"] = true
L["Display labels above or beside each raid group."] = true
L["Display Mode"] = true
L["Down"] = true
L["DPS"] = true
L["Drag to reorder groups. Top = first."] = true
L["Drag to reorder. Top = first."] = true
L["Druid"] = true
L["Dungeons"] = true
L["Duplicate Current"] = true
L["Duplicated profile '%s' to '%s'."] = true
L["Duration"] = true
L["Duration Bar"] = true
L["Duration Color"] = true
L["Duration Font"] = true
L["Duration Format"] = true
L["Duration in seconds for the Pull Timer quick action."] = true
L["Duration Scale"] = true
L["Duration Text"] = true
L["Echo to Chat"] = true
L["Edge Glow (All Sides)"] = true
L["Edit Layout"] = true
L["Edit Settings"] = true
L["Editing"] = true
L["Editing:"] = true
L["Edits apply there too."] = true
L["Also used by: %s"] = true
L["Templates can be used by Party, Raid, Auto Layouts and Pinned Frames."] = true
L["Element-Specific Alpha"] = true
L["Ellipsis"] = true
L["Enable AFK Icon"] = true
L["Enable Binding Tooltips"] = true
L["Enable Buff Tooltips"] = true
L["Enable Buffs"] = true
L["Enable Custom Sorting"] = true
L["Enable Dead Fade"] = true
L["Enable Debuff Tooltips"] = true
L["Enable Debug Logging"] = true
L["Enable Defensive Icon"] = true
L["Enable Defensive Icon Tooltips"] = true
L["Enable Dispel Overlay"] = true
L["Enable Duration Bar"] = true
L["Enable Element-Specific Alpha"] = true
L["Enable Frame Tooltips"] = true
L["Enable Group Labels"] = true
L["Enable Heal Prediction"] = true
L["Enable Health Threshold Fade"] = true
L["Enable Leader Icon"] = true
L["Enable Missing Buff Icon"] = true
L["Enable Party Frames"] = true
L["Enable Permanent Mover"] = true
L["Enable Personal Targeted Spells"] = true
L["Enable Pet Frames"] = true
L["Enable Phased Icon"] = true
L["Enable Ping Icon"] = true
L["Enable Raid Frames"] = true
L["Enable Raid Auto-Switching Layouts"] = true
L["Enable Raid Role Icon"] = true
L["Enable Target Marker Icon"] = true
L["Enable Ready Check Icon"] = true
L["Enable Resource Bar"] = true
L["Enable Resurrection Icon"] = true
L["Enable Resurrection Icon Tooltips"] = true
L["Enable Spec Auto-Switch"] = true
L["Enable BG Carrier Icon"] = true
L["Enable Summon Icon"] = true
L["Enable Targeted List"] = true
L["Enable Text Designer"] = true
L["Enable Vehicle Icon"] = true
L["enabled"] = true
L["Enabled: Players organized by raid groups (1-8).\nDisabled: All players in one flat grid."] = true
L["Enabling or disabling a frame mode requires a UI reload to take effect.\n\nReload now?"] = true
L["End"] = true
L["END"] = true
L["End of Group"] = true
L["Energy"] = true
L["Enter a layout name"] = true
L["Enter a profile name"] = true
L["Enter a valid spell ID."] = true
L["Enter any spell ID for range checking. Press Enter to apply. Leave empty to use dropdown selection."] = true
L["Errors Only"] = true
L["Evoker"] = true
L["Exit Editing"] = true
L["Exclamation Mark"] = true
L["Expand All"] = true
L["Expiring Threshold (%)"] = true
L["Expiring Threshold (seconds)"] = true
L["Expiration"] = true
-- Pandemic (12.1 PTR 8) — the refresh-window cue. Grouped rather than scattered
-- alphabetically because the collision strings only make sense read together, and a
-- translator needs to see that "Expiration" and "Pandemic" are two named features
-- being contrasted, not two ways of saying the same thing.
-- Aura Designer bar indicator: the per-side trim on Match Frame Width/Height.
L["Trims the matched size on every side. Use it to clear an Aura Designer border indicator, which the frame's own border inset does not know about. Negative values push the bar back out past the health bar's edge."] = true
L["Pandemic"] = true
L["Highlights an aura once you can refresh it without losing any of its remaining time. The game decides when that is, and it differs per spell — auras that can't be refreshed never light up."] = true
L["Highlights each icon once the aura can be refreshed without losing time."] = true
L["Home"] = true
L["This game build does not support refresh-window highlights."] = true
L["How far inside the icon edge the highlight sits. Negative values push it outward, so it rings the icon rather than sitting on it."] = true
L["Flash"] = true
L["Flash Speed"] = true
L["Pulses the highlight in and out instead of holding it steady."] = true
L["Expiration and Pandemic are both set to Tint. They cover the same area, so only one will ever be seen."] = true
L["Expiration and Pandemic both draw a border at this inset. Give one of them a different Inset to show both at once."] = true
-- CreateNote lead words (opts.prefix). "Note" is already defined above.
L["Tip"] = true
L["Warning"] = true
L["Export Failed"] = true
L["Export Filter"] = true
L["Export Profile"] = true
L["External"] = true
L["External Defensives"] = true
L["Externals First"] = true
L["Externals First: defensives cast on this player by others show first, their own last. Most Urgent: soonest to expire first."] = true
L["FD"] = true
L["Faction"] = true
L["Fade Out Duration"] = true
L["Fade When Out of Range"] = true
L["Fade frames or elements when a unit's health is above the set threshold (e.g. 100% or 80%)."] = true
L["Fade the Zs in and out. Off shows them still."] = true
L["Fading"] = true
L["Fill Direction"] = true
L["Filter"] = true
L["Filter Name"] = true
L["First Name"] = true
L["First Name + Last Initial"] = true
L["First Party Frame"] = true
L["First Raid Frame"] = true
L["First Unit"] = true
L["Fixed"] = true
L["Fixed at 20 players (Mythic)"] = true
L["Flat"] = true
L["Flat Grid Settings"] = true
L["Floating Bar"] = true
L["Floating Bar Anchor"] = true
L["Floating Bar Position"] = true
L["Focus"] = true
L["Font"] = true
L["Font Settings"] = true
L["Font used for this settings panel. Does not affect in-game frame text — use the Text Designer for those."] = true
L["Font settings for icons displayed as text (Summon, Res, AFK, etc.)"] = true
L["Font Size"] = true
L["Format"] = true
L["Frame"] = true
L["From Center"] = true
L["Frame Alpha (Above Threshold)"] = true
L["Frame Alpha (Out of Range)"] = true
L["Frame Display"] = true
L["Enable Frame Fade"] = true
L["Frame Fade"] = true
L["Frame Style"] = true
L["Frame Height"] = true
L["Frame Level"] = true
L["Frame Modes"] = true
L["Frame opacity when health is above the threshold."] = true
L["Frame Padding"] = true
L["Frame opacity while you are out of combat. The preview shows this value while you configure it."] = true
L["Frame Scale"] = true
L["Frame Size"] = true
L["Frame Spacing"] = true
L["Frame Type"] = true
L["Frame Tooltips"] = true
L["Frame Width"] = true
L["Frames & Layout"] = true
L["Frames are unlocked"] = true
L["Frames centered on screen."] = true
L["Frames Grow From"] = true
L["Frames locked."] = true
L["FrameSort addon detected. Enable to let FrameSort control frame ordering.\n\n%sExperimental:%s This feature is new and may not work perfectly in all scenarios. Please report any issues."] = true
L["FrameSort Integration"] = true
L["Full Frame"] = true
L["Full Name"] = true
L["Fully Combat Safe: Frames will update normally during combat."] = true
L["Fury"] = true
L["G1"] = true
L["Game Default"] = true
L["Gap"] = true
L["Generate Export String"] = true
L["Ghost"] = true
L["Gaining Aggro Text"] = true
L["Global Defaults"] = true
L["Fonts"] = true
L["Fonts, colors and integrations"] = true
L["Global Frame Fade"] = true
L["Glow"] = true
L["Glow (ADD)"] = true
L["Glow Alpha"] = true
L["Glow Color"] = true
L["Glow Style"] = true
L["Gradient"] = true
L["Gradient Direction"] = true
L["Gradient Color Alpha"] = true
L["Gradient Opacity"] = true
L["Gradient Position"] = true
L["Gradient Size"] = true
L["Grid Alignment"] = true
L["Grow"] = true
L["Group"] = true
L["Group %d Slot %d"] = true
L["Group %d Slot %d (header)"] = true
L["Groups of debuffs picked by category — boss, crowd control, dispellable and so on — rather than one spell at a time."] = true
L["Group 1"] = true
L["Group Display Order"] = true
L["Group Frames"] = true
L["Group Labels"] = true
L["Group Number"] = true
L["Group labels are not available in Flat Grid layout.\n\nEnable 'Use Group-Based Layout' in Frame settings\nto use group labels."] = true
L["Group labels are only available for raid frames.\n\nSwitch to Raid mode using the toggle at the top\nof the settings panel to configure group labels."] = true
L["Group Layout Settings"] = true
L["Group Position"] = true
L["Group Roster"] = true
L["Group Settings"] = true
L["Group Spacing"] = true
L["Group Visibility"] = true
L["Gap between one column of groups and the column beside it."] = true
L["Gap between one group and the next along the same row."] = true
L["Gap between one group and the next down the same column."] = true
L["Gap between one row of groups and the row below it."] = true
L["Group X Offset"] = true
L["Group Y Offset"] = true
L["Groups Anchor"] = true
L["Groups Before Wrap"] = true
L["Growth"] = true
L["Growth Direction"] = true
L["GUI reset to default size, scale, and position."] = true
L["Handle Color"] = true
L["Handle Height"] = true
L["Handle is invisible until you hover over it. Fades in and out smoothly."] = true
L["Handle Position"] = true
L["Handle Width"] = true
L["Heal Absorb"] = true
L["Heal Absorb Amount"] = true
L["Heal Prediction"] = true
L["Heal Prediction Color"] = true
L["Healer"] = true
L["Healers"] = true
L["Healing"] = true
L["Health Bar"] = true
L["Health Bar Alpha"] = true
L["Health Bar Color"] = true
L["Health Bar Texture"] = true
L["Health Gradient"] = true
L["Health Text"] = true
L["Health Text Anchor"] = true
L["Health Text Color"] = true
L["Health Threshold (%)"] = true
L["Health Threshold Fading"] = true
L["Health X Offset"] = true
L["Health Y Offset"] = true
L["Height"] = true
L["Hello, %s"] = true
L["Hidden"] = true
L["Has Aggro Text"] = true
L["Hide % Symbol"] = true
L["Hide Above (seconds)"] = true
L["Hide Above Threshold"] = true
L["Hide and Reload"] = true
L["Hide Long Buffs"] = true
L["Hide Long Debuffs"] = true
L["Hide debuffs whose total duration is longer than the threshold. Debuffs with no duration (permanent auras) are also hidden while this is on."] = true
L["Dispel Border Inset"] = true
L["Hide Longer Than (minutes)"] = true
L["Hide Longer Than (seconds)"] = true
L["Threshold Unit"] = true
L["Minutes"] = true
L["Hide debuffs with no duration, such as auras that last until cancelled. Hide Long Debuffs also hides these while it is on."] = true
L["Hiding %d"] = true
L["Any"] = true
L["a debuff shows if it fits any ticked Show row."] = true
L["it must fit every ticked Show row. Boss and Magic shows only magic boss debuffs; ticked dispel types count as one."] = true
L["It records extra data every session. Turn it off unless you are reporting a bug."] = true
L["Hide rows remove debuffs either way."] = true
L["Hide"] = true
L["Show every debuff. Tick Hide on a category to take it away."] = true
L["Blizzard Flags"] = true
L["Dispels"] = true
L["Who Cast It"] = true
L["Boss"] = true
L["Dispellable"] = true
L["Non-Player"] = true
L["Under %ds"] = true
L["Under %dm"] = true
L["Debuffs Blizzard flags to show on raid frames in combat."] = true
L["Magic debuffs, whoever can dispel them."] = true
L["Curse debuffs, whoever can dispel them."] = true
L["Poison debuffs, whoever can dispel them."] = true
L["Disease debuffs, whoever can dispel them."] = true
L["Dismiss"] = true
L["Bleed"] = true
L["Bleed effects."] = true
L["Hide Permanent Auras"] = true
L["Hide buffs whose total duration is longer than the threshold - e.g. hour-long food and flask buffs. Buffs with no duration (permanent auras) are also hidden while this is on."] = true
L["Hide buffs with no duration, such as auras that last until cancelled. Hide Long Buffs also hides these while it is on."] = true
L["Hide Blizzard Player Frame"] = true
L["Hides buffs that are already shown elsewhere — by an Aura Designer indicator, or on the Defensive Bar — so they don't appear twice."] = true
L["Hide Auras"] = true
L["Hide Cooldown Swipe"] = true
-- Filter/debuff group shape (Aura Designer group card). "Spell Icon" is what groups
-- have always rendered; "Solid Square" matches the placed square indicator's look.
L["Shape"] = true
L["Spell Icon"] = true
L["Solid Square"] = true
L["Square Color"] = true
-- Per-placement spell-ID narrowing (Aura Designer indicator card). Shown only when a
-- spell resolves to more than one ID, e.g. a buff that also applies its own absorb.
L["Tracked IDs"] = true
-- The zero state is spelled out because it looks identical to a hidden indicator, and the
-- eye is a separate control that this never touches.
L["Showing %d of %d effects. Untick any you don't want this indicator to show."] = true
L["Nothing ticked — this indicator will not show."] = true
L["Hide from Main Frames"] = true
L["Hide on Tanks"] = true
L["Removes this set's pinned members from your main party/raid frames so they appear only in the pinned set. Applies out of combat. Your frame sorting setting is preserved. Players who join during combat appear on the main frames when combat ends."] = true
L["Aura Designer Tooltips"] = true
L["Groups"] = true
L["Filter Groups and Debuff Groups. Their icons come from a filter rather than being placed one by one, so a tooltip is the only way to see what each one is."] = true
L["Icons and squares you placed yourself. You already chose these, so tooltips add less here."] = true
L["The Aura Designer bar."] = true
L["Hide Duplicate Buffs"] = true
L["Hide Duplicate Debuffs"] = true
L["Hides a category from the bar when an Aura Designer group shows all of it. If a group narrows a category (with Hide ticks, Hide Long Debuffs or Hide Permanent Auras), its debuffs can appear in both places."] = true
-- The Debuff Groups tab's own dedup switch, beside its debuff-row twin above: that one
-- keeps a group's debuffs off the main bar, this one keeps one debuff out of a second
-- group. Separate settings on purpose, so they read together here.
L["Hide Duplicates Between Groups"] = true
L["When a group shows all of a category, groups further down the list leave it out. A group that narrows a category (with Hide ticks, Hide Long Debuffs or Hide Permanent Auras) does not, so its debuffs can also appear in later groups. Turn off to let every matching group show them."] = true
L["Hide Duration on Permanent Auras"] = true
L["Hide in Combat"] = true
L["Hide Status Icons"] = true
L["Hide Casts Targeting You"] = true
L["Hide Out-of-Combat Casts"] = true
L["Hide Raid Buffs from Buff Bar"] = true
L["Hide Self from Party Frames"] = true
L["Hide when 0"] = true
L["Hides and unregisters all events on the default Blizzard party frames so they consume no performance."] = true
L["Hides and unregisters all events on the default Blizzard raid frames so they consume no performance."] = true
L["Hides the default Blizzard player portrait and health bar."] = true
L["Spirit of Redemption Fading"] = true
L["Fade Spirit of Redemption"] = true
L["Dims a priest's frame while they are in Spirit of Redemption, since heals cannot land on them."] = true
L["Frame Alpha (Spirit of Redemption)"] = true
L["How visible the frame stays while the priest is in Spirit of Redemption."] = true
L["Fade Color"] = true
L["Only in a Raid Group"] = true
L["Hides the Blizzard player frame only while you are in a raid group. In a party or solo it shows as normal."] = true
L["Player (in raid)"] = true
L["Hides the handle during combat. If disabled, the handle changes color to indicate it is locked."] = true
L["High Threat (Yellow)"] = true
L["Highest Threat (Orange)"] = true
L["Highlight"] = true
L["Highlight Animation"] = true
L["Highlight Color"] = true
L["Highlight Important Spells"] = true
L["Highlight the bar when the enemy is casting at you."] = true
L["Highlight Shadow"] = true
L["Highlights"] = true
L["Horizontal"] = true
L["Horizontal Spacing"] = true
L["Hover Applies To"] = true
L["Hover Highlight"] = true
L["Hovered Frame Only"] = true
L["How many groups sit in a column before a new column starts. At 8, every group shares one column."] = true
L["How many groups sit on a row before a new row starts. At 8, every group shares one row."] = true
L["HP Deficit"] = true
L["HP Percent"] = true
L["How it works"] = true
L["How often aura countdown text refreshes. Smooth updates ten times a second, Performance once a second. Normal keeps the standard rate."] = true
L["How often to check range (seconds). Lower = more responsive but higher CPU. Default: 0.5s"] = true
L["Hunter"] = true
L["I, II, III..."] = true
L["Icon Position"] = true
L["Icon Size"] = true
L["Icon Style"] = true
L["Icons"] = true
L["Icons Alpha"] = true
L["Icons Per Row"] = true
L["Identity & Roster"] = true
L["Import Current Text Settings"] = true
L["Import Filter"] = true
L["Import Profile"] = true
L["Import Selected"] = true
L["Import String"] = true
L["Import as Copy"] = true
L["Import/Export"] = true
L["Important Spells Only"] = true
L["Imported Profile"] = true
L["In Combat Frame Fade"] = true
L["In Range Text"] = true
L["In-Range / OOR Text"] = true
L["Incoming Heal"] = true
L["Inherited value: %s"] = true
L["Initials"] = true
L["Indicators"] = true
L["Info (All)"] = true
L["Insanity"] = true
L["Inside cards: %d per row"] = true
L["Inside dungeons, raids, arenas and battlegrounds the frames hold the in-combat opacity the whole visit — no fading out between pulls."] = true
L["Inset"] = true
L["Instanced / PvP"] = true
L["Integrations"] = true
L["Interrupted Flash Duration"] = true
L["Interruptible Color"] = true
L["Join a raid group (2-5 players works best)"] = true
L["Just Reload"] = true
L["Keep important debuffs"] = true
L["Keep when offline/left"] = true
L["Key Already Bound"] = true
L["Key Used Elsewhere"] = true
L["Players you add yourself (drag, the role buttons, or Add Offline Player) always stay pinned. This only affects members added automatically by role: leave it on to keep them after they go offline or leave the group, or off to drop them from the set."] = true
L["Language"] = true
L["Label (optional)"] = true
L["Label Color"] = true
L["Label Format"] = true
L["Label Name"] = true
L["Label Position"] = true
L["Last Party Frame"] = true
L["Last Raid Frame"] = true
L["Last Unit"] = true
L["Later"] = true
L["Layout"] = true
L["Layout Direction"] = true
L["Layout Mode"] = true
L["Layout Name"] = true
L["Layout:"] = true
L["Leader Icon"] = true
L["Level"] = true
L["Level (Difficulty Color)"] = true
L["Left"] = true
L["Left Click"] = true
L["Left Edge"] = true
L["Left of Health Bar"] = true
L["Left of Owner"] = true
L["Left of Party"] = true
L["Left of Raid"] = true
L["Left to Right"] = true
L["Line"] = true
L["Loading..."] = true
L["Lock"] = true
L["Lock them so they can't be dragged by accident."] = true
L["Locked by Auto Layout"] = true
-- Export-page preset button, resolved dynamically via L[p.name]. Its three
-- siblings (All / Layout / None) were declared; this one was not, so no locale
-- could ever translate it.
L["Look"] = true
L["Live Log"] = true
L["Log entries: %d"] = true
L["Logged Categories"] = true
L["Noisy category"] = true
L["This category can fill the log very quickly, burying the entries you are looking for."] = true
L["Turn it on only while reproducing the bug it relates to."] = true
L["Turn modules on or off on the %s."] = true
L["Turn Off"] = true
L["Turn off to keep this frame fully visible when the unit is out of range."] = true
L["Turn off what you don't use. A module that is off is not set up, and its icon leaves the rail."] = true
L["Lunar Power"] = true
L["Maelstrom"] = true
L["Mage"] = true
L["Magic"] = true
L["Mana"] = true
L["Manage"] = true
L["Manage Filters"] = true
L["Manage modules"] = true
L["Manage Profiles"] = true
L["Mark of the Wild (Druid)"] = true
L["Match Form"] = true
L["Match Health Bar Height"] = true
L["Match Health Bar Width"] = true
L["Keeps the resource bar exactly as long as the health bar, following the frame when it resizes. The matched size slider greys out while this is on; Thickness stays yours. Because the bar is pinned by its ends, the Anchor only takes effect along the other axis."] = true
L["Keeps the bar inside the frame border. Leave off to keep the bar as long as the health bar, overlapping the frame border where the two meet."] = true
L["Match Icon Size"] = true
L["Match Owner Height"] = true
L["Match Owner Width"] = true
L["Matched (not applied)"] = true
L["Max Bars"] = true
L["Max Buffs"] = true
L["Max Debuffs"] = true
-- ⚠ TWO FORMAT PLACEHOLDERS, IN ORDER: the number of category groups, then the resulting
-- ceiling (groups x the slider). A translation must keep both %d and their order.
L["The game applies this limit to each category separately. Your filters use %d categories, so up to %d debuffs can show at once."] = true
L["When My Buffs in the Aura Designer tracks a buff, your casts and other players' casts are limited separately, so up to %d buffs can show at once."] = true
L["Max HP"] = true
L["Max HP Reduction %"] = true
L["Max Icons"] = true
L["Max Length (0=off)"] = true
L["Max Log Entries"] = true
L["Clear Log After (Days, 0 = Never)"] = true
L["Max Name Length"] = true
L["Max Text Width"] = true
L["Medium"] = true
L["Minimal"] = true
L["Minimap"] = true
L["Minimum Log Level"] = true
L["Lines below this level are not recorded at all, so raising it keeps a long capture readable and stops chatter evicting the part you need. Lowering it again only affects what is logged from that point on."] = true
L["Missing Buff Alpha"] = true
L["Missing Buffs"] = true
L["Missing Health"] = true
L["Missing Health Alpha"] = true
L["Missing Health Color"] = true
L["Missing Health Gradient"] = true
L["Missing Health Only"] = true
L["Missing Health Texture"] = true
L["Missing textures"] = true
L["Melee DPS"] = true
L["Match ALL groups"] = true
L["Match ANY group"] = true
L["Mode"] = true
L["Modified"] = true
L["Monk"] = true
L["Monochrome"] = true
L["Monochrome Outline"] = true
L["Monochrome Thick Outline"] = true
L["Most Urgent"] = true
L["Movement"] = true
L["Moves the glow to the opposite side (no HP side instead of max HP side)."] = true
L["Moving frames needs it. Enable DandersMover in the AddOns list, then reload."] = true
L["Different color in pandemic window"] = true
L["Pandemic Color"] = true
L["Switches to a second color while the buff is inside its refresh window — the moment when recasting wastes none of the remaining time. The game sets this window per spell, so there is no threshold to choose. Buffs you cannot refresh never have one."] = true
L["Multiple effects color the background. Whichever buff is active shows; if several are active at once, the highest priority draws on top and translucent tints blend together."] = true
L["Multiple effects color the health bar. Whichever buff is active shows; if several are active at once, the highest priority draws on top and translucent tints blend together."] = true
L["My Auras First"] = true
L["My Buffs"] = true
L["My Group First"] = true
L["My Heals"] = true
L["My Heals Color"] = true
L["My Party Frame"] = true
L["My Raid Frame"] = true
L["Mythic"] = true
L["Mythic has fixed range"] = true
L["Name already exists"] = true
L["Name Anchor"] = true
L["Name Format"] = true
L["Name Text"] = true
L["Name Text Alpha"] = true
L["Name the duplicated filter:"] = true
L["Name the new filter:"] = true
L["Name X Offset"] = true
L["Name Y Offset"] = true
L["Newest First"] = true
L["No"] = true
L["No auto-profile is currently active or being edited."] = true
L["No changelog available."] = true
L["No data to export"] = true
L["No layout set. Using global settings."] = true
L["No matching text elements. Try a different filter or click '+ Add Text Element'."] = true
L["No text elements yet. Click '+ Add Text Element' to create one."] = true
L["Not available while this effect has more than one condition group."] = true
L["None"] = true
L["None active (using global settings)"] = true
L["Normal"] = true
L["Normal (BLEND)"] = true
L["Not in a raid group"] = true
L["not in database"] = true
-- 12.1 unsupported-version guard popup (Core.lua)
L["Unsupported Game Version"] = true
L["DandersFrames doesn't support this version of the game.\n\nThis build is made for World of Warcraft 12.1. Please install the version that matches your client from CurseForge or Wago."] = true
L["DandersMover is disabled"] = true
L["Cmd + Left Click unavailable on Mac"] = true
L["Font sizes are not changed. Adjust sizes in each element's page."] = true
L["Note"] = true
L["Notifications"] = true
L["Notify me when a newer version is available"] = true
L["OOR"] = true
L["Off"] = true
L["Offensive Cooldowns"] = true
L["Offline"] = true
L["OR"] = true
L["Offset X"] = true
L["Offset Y"] = true
L["Override Border"] = true
L["This built-in filter has been changed from its defaults."] = true
L["Oldest First"] = true
L["Only changed settings will be saved"] = true
L["Only My Buffs"] = true
L["Only show buffs that you cast. Applies to all buff filters."] = true
L["Hides the ambient spells idle NPCs cast while standing around: casts with no target, from an enemy that is not in combat. Casts aimed at you or a group member always show, so the opening cast of a pull is never hidden."] = true
L["Only show other players' casts of these buffs."] = true
L["Only show this effect for other players' casts of the buff."] = true
L["Only on My Frame"] = true
L["Only show this effect on your own frame. Use it for self-buffs such as Inner Fire."] = true
L["Only Show When Tanking"] = true
L["Open Settings"] = true
L["Only the active layout can be edited\nwhile auto layouts are running."] = true
L["Open Aura Designer"] = true
L["Open World"] = true
L["Orientation"] = true
L["Other"] = true
L["Other (%d)"] = true
L["Debuffs applied by enemies and the environment, never by a player or their pet. Use it to keep boss and trash effects while dropping player-cast clutter such as Sated or Forbearance."] = true
L["Others' Heals"] = true
L["Others' Heals Color"] = true
L["Opacity of every unit frame. Multiplies with the out-of-range and health fades."] = true
L["Open"] = true
L["Out of Combat Frame Fade"] = true
L["Out of combat, a frame under the mouse uses the in-combat opacity so you can still read and interact with it."] = true
L["Out of Range"] = true
L["Opacity"] = true
L["Out of Range Text"] = true
L["Outline"] = true
L["Overlaps with \"%s\""] = true
L["Overlaps with \"%s\" (%d-%d)"] = true
L["Overlay on Health"] = true
L["Overlay on Health: the whole shield is drawn over the health bar from its empty end.\nAttached (overflows): the shield fills the missing health and, with Overflow above 0, runs on past the end of the bar. Show Overshield Glow marks when it reaches the end.\nAttached (wraps back): the shield fills the missing health, and once it no longer fits the whole shield is drawn back over the health from the end of the bar.\nFloating Bar: a separate bar you place anywhere on the frame.\nOnly Attached (overflows) draws past the end of the bar."] = true
L["Overflow (%)"] = true
L["How far the shield may run past the end of the health bar, as a share of the bar's length. 0 keeps it inside the bar."] = true
L["How far incoming heals may run past the end of the health bar, as a share of the bar's length. 0 keeps them inside the bar."] = true
L["Overlay on Health: the heal absorb is drawn over the health bar from its start.\nAttached (into health): the heal absorb runs back from the end of the current health and never goes past zero.\nFloating Bar: a separate bar you place anywhere on the frame."] = true
L["Auto layouts can only change whether pinned frames are shown (Enable). All other pinned frame settings are shared across layouts."] = true
L["Override Details"] = true
L["Override the addon's display language. Auto follows your WoW client language. Translations are community-contributed and may be incomplete."] = true
L["Padding"] = true
L["Paladin"] = true
L["Parse String"] = true
L["Party"] = true
L["PARTY"] = true
L["Party & Raid %s settings are synced.\nClick to stop syncing."] = true
L["Party and raid frames: layout, bars, auras and indicators."] = true
L["Party Frames"] = true
L["Party frames are currently disabled. Changes here will apply after re-enabling Party in the General tab and reloading."] = true
L["Party frames are disabled. Enable them in General settings to use party test mode."] = true
L["Party Pinned %d"] = true
L["Party Slot %d"] = true
L["Party to Raid"] = true
L["Paste a filter string to import:"] = true
L["Performance"] = true
L["Permanent Mover"] = true
L["Persist (seconds)"] = true
L["Personal Targeted"] = true
L["Pet Buffs"] = true
L["Pet Frames"] = true
L["Pet frames are grouped together in a separate container."] = true
L["Pet frames are positioned relative to their owner's frame."] = true
L["Phased"] = true
L["Phased Icon"] = true
L["Pin"] = true
L["Ping Icon"] = true
L["Ping icons in raids need the hidden Blizzard raid frames running in the background. Reload to apply this.\n\nReload now?"] = true
L["Pinned"] = true
L["Pinned Frames"] = true
L["Pinned Units"] = true
L["Pixel-Perfect Scaling"] = true
L["Player Frames"] = true
L["Player Range"] = true
L["Player, target, target of target, focus, pet and boss frames."] = true
L["Players Grow From"] = true
L["Players Per Column"] = true
L["Players Per Row"] = true
L["Players stack horizontally, groups grow top-to-bottom."] = true
L["Players stack vertically, groups grow left-to-right."] = true
L["Please enter a profile name."] = true
L["Poison"] = true
L["Position"] = true
L["Power"] = true
L["Power %"] = true
L["Power Bar Alpha"] = true
L["Power Bar Color"] = true
L["Power Bar Height"] = true
L["Power Deficit"] = true
L["Power Externals"] = true
L["Power Type String"] = true
L["Power Word: Fortitude (Priest)"] = true
L["Pre-configure players before they join the group"] = true
L["Prefix"] = true
L["Template Name"] = true
L["Templates"] = true
L["Built-in filters are curated"] = true
L["Press Ctrl+A to select all, then Ctrl+C to copy"] = true
L["Press Ctrl+C to copy, then Escape to close"] = true
L["Priest"] = true
L["Priority Debuffs"] = true
L["Profile '%s' already exists."] = true
L["Profile \"%s\" has no overrides."] = true
L["Profile Actions"] = true
L["Profile imported successfully!"] = true
L["Profile Name"] = true
L["Profile not found"] = true
L["Profile:"] = true
L["Pull Timer"] = true
L["Pull Timer Duration"] = true
L["Purgeable"] = true
L["Quick Switch CC Profile"] = true
L["Quick Switch Profile"] = true
L["Pulse Overlay"] = true
L["Race"] = true
L["Racials"] = true
L["Rage"] = true
L["Raid"] = true
L["RAID"] = true
L["Raid Auto Layouts"] = true
L["Raid Buffs"] = true
L["Raid Cooldowns"] = true
L["Non-Player Debuffs"] = true
L["Raid Frames"] = true
L["Raid frames are currently disabled. Changes here will apply after re-enabling Raid in the General tab and reloading."] = true
L["Raid frames are disabled. Enable them in General settings to use raid test mode."] = true
L["Raid frames centered."] = true
L["Raid Group %d"] = true
L["Raid Group %d (header)"] = true
L["Raid Group Labels"] = true
L["Raid Layout Mode"] = true
L["Raid Pinned %d"] = true
L["Raid Role Icon (MT/MA)"] = true
L["Target Marker Icon"] = true
L["Raid Slot %d"] = true
L["Raid to Party"] = true
L["Raid: Group layout sorts within each group.\nFlat grid layout sorts all players together."] = true
L["Raids"] = true
L["Raids, battlegrounds (1-40)"] = true
L["Rank %d"] = true
L["Rare"] = true
L["Rare Elite"] = true
L["Ranged DPS"] = true
L["Range Check Interval"] = true
L["Range Check Spell"] = true
L["Ready Check"] = true
L["Ready Check Icon"] = true
L["Ready to copy"] = true
L["Rebuild the element list from your current built-in name, health, and status text. This replaces all existing Text Designer elements for this mode."] = true
L["Only All Debuffs shows every debuff: all the categories combined still miss some debuffs."] = true
L["Recovered %d raid settings from interrupted auto layout editing session."] = true
L["Red X"] = true
L["Redid: %s"] = true
L["Redo"] = true
L["Reduced Max Health"] = true
L["Refresh"] = true
L["Reload"] = true
L["Reload & Disable Blizzard Party"] = true
L["Reload & Disable Blizzard Raid"] = true
L["Reload & Enable Blizzard Party"] = true
L["Reload & Enable Blizzard Raid"] = true
L["Reload Later"] = true
L["Reload Now"] = true
L["Reload Required"] = true
L["Reload UI"] = true
L["Rendering"] = true
L["Remove"] = true
L["Remove Offline"] = true
L["Remove Pinned Set"] = true
L["Removes your player frame from the DandersFrames party display."] = true
L["Rename Profile"] = true
L["Rename filter:"] = true
L["Renders text with signed-distance-field smoothing for sharper edges at any size. Applies to None and Outline styles only (not Monochrome, Thick, or Shadow)."] = true
L["Replace Blizzard's color picker with the DandersFrames color picker for this addon."] = true
L["Reset %d %s settings to defaults."] = true
L["Reset %s settings on %s mode to defaults. Other settings are not affected."] = true
L["Reset %s settings to defaults. This cannot be undone."] = true
L["Reset %s settings to defaults?\n\n%s keeps its text: this frame gets its own template, and its text look is no longer linked.\n\nThis cannot be undone."] = true
L["Reset %s settings to defaults?\n\n%s\n\nThis cannot be undone."] = true
L["Reset %s settings to defaults?\n\nThis cannot be undone."] = true
L["Reset %s settings to defaults?\n\nThis only affects %s settings on the current %s mode. This cannot be undone."] = true
L["Reset: %s"] = true
L["Resolve"] = true
L["Restore this filter's spell list to its defaults. Other filters are not affected."] = true
L["Reset All to Default"] = true
L["Reset Border to Inherited"] = true
L["Reset Colors to Default"] = true
L["Reset current profile to defaults?\nEverything in it goes back to how a new profile starts, including Party, Raid, colours and auto layouts."] = true
L["Reset Page"] = true
L["Reset Position"] = true
L["Reset Profile to Defaults"] = true
L["Reset this setting to its global value."] = true
L["Reset to Default"] = true
L["Reset to Global"] = true
L["Reset to Global Order"] = true
L["Reset to inherited value"] = true
L["Resource Bar"] = true
L["Resource Colors"] = true
L["Rested Indicator"] = true
L["Resurrection"] = true
L["Resurrection Icon"] = true
L["Resurrection Icon Tooltips"] = true
L["Reverse Fill"] = true
L["Reverse Fill Direction"] = true
L["Reverse Order"] = true
L["Reverse Overlay Fill"] = true
L["Reverse Position"] = true
L["Reverse the sort direction."] = true
L["Right"] = true
L["Right Click"] = true
L["Right Edge"] = true
L["Right of Health Bar"] = true
L["Right of Owner"] = true
L["Right of Party"] = true
L["Right of Raid"] = true
L["Right to Left"] = true
L["Rings the buffs you can purge or steal from an enemy and shows them first."] = true
L["Rogue"] = true
L["Role Icon"] = true
L["Role Priority"] = true
L["Rounded Corners"] = true
L["Rows"] = true
L["Rows Grow From"] = true
L["Run Script"] = true
L["No script to run."] = true
L["Error: %s"] = true
L["Result: %s"] = true
L["Script executed successfully."] = true
L["Runtime: %s"] = true
L["Pain"] = true
L["Power Type"] = true
L["Runic Power"] = true
L["Runtime"] = true
L["Save Changes"] = true
L["Scale"] = true
L["Scale the settings window."] = true
L["Script Runner"] = true
L["Search fonts..."] = true
L["Search sounds..."] = true
L["Search textures..."] = true
L["See Also:"] = true
L["Select a destination"] = true
L["Select All Text"] = true
L["Select any tab"] = true
L["Select which spell to use for range checking. Auto will use your spec's default healing/friendly spell."] = true
L["Select..."] = true
L["Selection Highlight"] = true
L["Self"] = true
L["Self Position"] = true
L["Self-Target Color"] = true
L["Separate Combat Fade"] = true
L["Separate Melee & Ranged DPS"] = true
L["Separate Pet Group"] = true
L["Separator"] = true
L["Set a font and outline style, then click Apply to update ALL text elements."] = true
L["Set the per-dispel-type colours on the %s."] = true
L["Set up separately for each specialization."] = true
L["Settings"] = true
L["Settings Font"] = true
L["Settings Font Outline"] = true
L["Settings Panel Appearance"] = true
L["Shadow"] = true
L["Shadow Color"] = true
L["Shadow offset and colour are set in %s."] = true
L["Shadow Settings"] = true
L["Shadow X Offset"] = true
L["Shadow Y Offset"] = true
L["Shaman"] = true
L["Shared across all your specializations."] = true
L["Shields & Heals"] = true
L["Shift+Left Click"] = true
L["Shift+Right Click"] = true
L["Show"] = true
L["Show a pulsing yellow glow around the frame."] = true
L["Show as Text"] = true
L["Show Background"] = true
L["Show Border"] = true
L["Show Buffs"] = true
L["Show Cooldown Swipe"] = true
L["Show Debuffs"] = true
L["Dispel Symbol"] = true
L["Show Dispel Symbol"] = true
L["Symbol Size"] = true
L["Max Symbols"] = true
L["How many dispellable debuffs get their own symbol. 1 shows the one the overlay is showing."] = true
L["Symbol Opacity"] = true
L["Symbol Position"] = true
L["Show Dispel Text"] = true
L["Show DPS"] = true
L["Show Duration"] = true
L["Show every buff with no filtering."] = true
L["Show Arrow Prefix"] = true
L["Show Arrow Suffix"] = true
L["Show Gradient"] = true
L["Show Group Label"] = true
L["Show Healer"] = true
L["Show Heals From"] = true
L["Show health bars for player and party/raid member pets, anchored to their owner's frame. Pet frames hide when owner dies."] = true
L["Shows on a friendly party/raid member carrying a battleground objective (flag, orb). Only active inside battlegrounds."] = true
L["Show Health Percentage"] = true
L["Show Icon"] = true
L["Show Power Bar"] = true
L["Show in content types:"] = true
L["Show in Solo Mode"] = true
L["Show In-Combat Fade When Hovering"] = true
L["Show Interrupted Visual"] = true
L["Show Label"] = true
L["Show LFG Eye for Cross-Instance"] = true
L["Show Main Assist"] = true
L["Show Main Tank"] = true
L["Show Mana in Forms"] = true
L["Show Minimap Button"] = true
L["Show On Current Health Only"] = true
L["Show on Hover Only"] = true
L["Show Overheal"] = true
L["Show older releases"] = true
L["Show Overshield Glow"] = true
L["Show Party/Raid Side Menu"] = true
L["Show Offscreen Nameplates"] = true
L["Show rested indicators when in a rested area (inn, city)."] = true
L["Show Spell Name"] = true
L["Show Tank"] = true
L["Show Target Name"] = true
L["Show Untargeted Casts"] = true
L["Show the animated ZZZ icon on the player frame."] = true
L["Show the DF color picker when any addon opens a color picker."] = true
L["Show Timer"] = true
L["Click to show the full banner on the page again."] = true
L["Hide tip"] = true
L["Hide notice"] = true
L["Hide warning"] = true
L["It shrinks to an icon you can hover or click to bring back."] = true
L["It times every frame update. Turn it off unless you are measuring performance. Takes effect after a reload."] = true
L["Page Tips"] = true
L["Closed"] = true
L["Closed shows each tip as a small icon: hover it to read the tip, click it to open. Hidden removes tips entirely. Notices about what is happening now still show until you close them."] = true
L["Show X Mark"] = true
L["Shows a bar on each icon that drains with the aura's remaining time."] = true
L["Shows a glow at the end of the health bar when the absorb is bigger than the missing health."] = true
L["Shows a short letter code on each debuff for its dispel type — Ma for Magic, Po for Poison, and so on. Uses the game's own wording for your language."] = true
L["Shows a bar when an enemy is casting a spell targeting a party/raid member."] = true
L["Shows an icon when party members have a defensive cooldown active (Pain Suppression, Ironbark, etc.)."] = true
L["Shows effects that reduce incoming healing (like Necrotic stacks)."] = true
L["Shows icon when party members are missing raid buffs."] = true
L["Shows incoming targeted spells on YOU in the center of your screen."] = true
L["Shows the ping wheel & party management menu when Blizzard frames are disabled."] = true
L["Shows a group member's ping on the frame of the unit they pinged."] = true
L["Size"] = true
L["Size & Spacing"] = true
L["Size & Spacing From"] = true
L["Skyfury (Shaman)"] = true
L["Smooth"] = true
L["Smooth Bar Animation"] = true
L["Snaps sizes and borders to exact pixels for crisp rendering."] = true
L["Solid"] = true
L["Solid (BLEND)"] = true
L["Solid Border"] = true
L["Solo Mode"] = true
L["Solo mode %s"] = true
L["Solo Mode: Show your player frame when not in a group."] = true
L["Sort by Class (within role)"] = true
L["Sort Order"] = true
L["Sort party members by role, class, and name.\n\nSort order: Self Position > Role > Class > Name"] = true
L["Sort your own auras before other players'. Unavailable on Default (which already shows yours first) and on Order Applied (which keeps one fixed order)."] = true
L["Sorted with Group"] = true
L["Sorting"] = true
L["Spacing"] = true
L["Spacing X"] = true
L["Spacing Y"] = true
L["Star"] = true
L["Static (No Reorder)"] = true
L["Spark"] = true
L["Specialization data not available."] = true
L["Spell database may be outdated."] = true
L["Spell database: %s (build %d)"] = true
L["Spell ID"] = true
L["Spell IDs: %s"] = true
L["Split (Mine + Others)"] = true
L["Stack Count"] = true
L["Standalone"] = true
L["START"] = true
L["Start"] = true
L["Start of Group"] = true
L["Start: Above/left of groups.\nCenter: Middle of the group.\nEnd: Below/right of groups."] = true
L["Starts at"] = true
L["Icon Text Settings"] = true
L["Status"] = true
L["Status Text"] = true
L["Status Text Alpha"] = true
L["Suffix"] = true
L["Summon"] = true
L["Summon Icon"] = true
L["Switched to profile: %s"] = true
L["Sync"] = true
L["Sync %s settings?\n\nThis will copy current %s settings to %s and keep them in sync."] = true
L["Sync with %s"] = true
L["Sync: %s"] = true
L["Synced with %s"] = true
L["Synced: %s"] = true
L["Take Class Power off the rings to change this."] = true
L["Tank"] = true
L["Tank Cooldowns"] = true
L["Tanking (Red)"] = true
L["Tanking Text"] = true
L["Tanks"] = true
L["Target Name"] = true
L["Target Name Class Color"] = true
L["Targeted List"] = true
L["Targeted List is a Party-only feature. Switch to Party mode to configure."] = true
L["Targeted Spells"] = true
L["Test"] = true
L["Test Count"] = true
L["Test frames stay visible while frames are unlocked - they will hide when you lock."] = true
L["Test mode disabled."] = true
L["Test mode enabled."] = true
L["Test mode ended — entering combat."] = true
L["Test mode is on"] = true
L["Text"] = true
L["Text Alpha"] = true
L["Text Color"] = true
L["Justify H"] = true
L["Justify V"] = true
L["Middle"] = true
L["Text Designer"] = true
L["Text Designer Template"] = true
L["Text Designer is disabled"] = true
L["Text Elements"] = true
L["Text Format"] = true
L["Duration Position"] = true
L["Interrupt Text Position"] = true
L["Show Text"] = true
L["Spell Name Position"] = true
L["Target Name Position"] = true
L["Text Font"] = true
L["Text Group"] = true
L["Text Groups"] = true
L["Texts"] = true
L["Texture"] = true
L["That doesn't look like a filter string."] = true
L["That filter string is corrupt or incomplete."] = true
L["That filter string is too large."] = true
L["That's a click casting string. Import it from the Click Casting page instead."] = true
L["That's a profile string. Import it from the Profiles page instead."] = true
L["That's a setup wizard string, not a filter."] = true
L["These defaults apply to all text elements that haven't been individually customized."] = true
L["These frames are anchored to another frame, so dragging opens DandersMover instead."] = true
L["These indicators trigger no matter who casts the buff."] = true
L["These settings apply when using 'Shadow' outline style. Use larger offsets for more dramatic shadows."] = true
L["They show alongside DandersFrames. Hiding them takes a UI reload."] = true
L["Thick"] = true
L["Thick Outline"] = true
L["Thickness"] = true
L["Thin"] = true
L["This click-casting string was made on WoW Forever. Spells differ on retail, so it can't be imported here."] = true
L["This click-casting string was made on retail. Spells and ranks differ on WoW Forever, so it can't be imported here."] = true
L["This filter is empty."] = true
L["This filter was exported by a newer version of DandersFrames."] = true
L["This spell has %d spell IDs. Click to choose which ones to track."] = true
L["This will capture %s everywhere — even away from the frames — and replace its current action:"] = true
L["Threat & Range"] = true
L["Threat on Current Target"] = true
L["Threat Colors"] = true
L["Tier Set Auras"] = true
L["Time Remaining"] = true
L["Tint Color"] = true
L["Tint Opacity"] = true
L["Tip: for the crispest result at this resolution, set your UI Scale to %.4f — type /console UIScale %.4f to apply it (it may be below the in-game slider's minimum)."] = true
L["to customise\nthis profile's settings"] = true
L["To reposition: Unlock frames (/df unlock) and drag the mover."] = true
L["Toggle Solo Mode"] = true
L["Toggle Test Mode"] = true
L["Tooltips"] = true
L["Too many combinations (%d). Simplify the conditions."] = true
L["Top"] = true
L["Top Center"] = true
L["Top Left"] = true
L["Top Right"] = true
L["Top Edge"] = true
L["Top to Bottom"] = true
L["Total:"] = true
-- The Aura Designer row page's name for the block the card captions "TRIGGERED
-- BY". Sentence case, like every other row label on the page.
L["Trinkets & Items"] = true
L["Truncate Mode"] = true
L["Turn on Others Only for an effect to ignore your own casts."] = true
L["Turning a module on or off takes effect after a reload. Its settings are kept either way."] = true
L["Undid: %s"] = true
L["under %d%%"] = true
L["under %ds"] = true
L["Undo"] = true
L["Uninterruptible Color"] = true
L["Unit Frame"] = true
L["Unit Frame Sorting"] = true
L["Unit Frames"] = true
L["Unit Selection"] = true
L["Unlock this layout's frames to drag them. Changes save to this layout."] = true
L["Unlock to Move"] = true
L["Units at or above this health percent are faded."] = true
L["Units Per Column"] = true
L["Units Per Row"] = true
L["Unknown"] = true
L["Unknown error"] = true
L["Unknown Item"] = true
L["Unknown Spell"] = true
L["unknown ID"] = true
L["Unbind"] = true
L["Uncategorised Buffs"] = true
L["Unlock"] = true
L["Unchecked categories are not logged at all. Disable noisy categories before reproducing a bug to keep the buffer focused."] = true
L["Unlock Frames"] = true
L["Unnamed"] = true
L["Up"] = true
L["Update available"] = true
L["Usage: /df clearoverride <key|prefix|all>  (see /df debug overrides for keys)"] = true
L["No override matching \"%s\" on layout \"%s\"."] = true
L["Cleared %d override(s) from layout \"%s\":"] = true
L["Too many to show here."] = true
L["Use /df debug overrides for the full list — active layout, or Edit one to inspect it."] = true
L["Use In-Combat Fade In Instances"] = true
L["Use Class Color"] = true
L["Use Custom Colors"] = true
L["Use DF Color Picker"] = true
L["Use DF Color Picker for All Addons"] = true
L["Use Existing"] = true
L["Use FrameSort Addon"] = true
L["Use Group-Based Layout"] = true
L["Uses party frame settings/position"] = true
L["Utility"] = true
-- Login greeting. `/df resetgui` was dropped from it: anyone whose window is
-- offscreen goes looking, and `/df help` lists it. Opt-out lives in
-- Options > General > Notifications (GlobalDefaults.showLoginMessage).
L["v%s loaded. %s/df%s for settings, %s/df help%s for commands."] = true
L["Show the login message"] = true
L["The one-line greeting printed to chat when you log in. Takes effect at your next login."] = true
L["The preview frames are still showing."] = true
L["The profiler hook is on"] = true
L["Valid range"] = true
L["Vehicle"] = true
L["Vehicle Icon"] = true
L["Vertical"] = true
L["Vertical Spacing"] = true
L["Visibility"] = true
L["Warlock"] = true
L["Warning Ping"] = true
L["Warning Sign"] = true
L["Warnings + Errors"] = true
L["Warrior"] = true
L["Weight"] = true
L["What happens when your groups wrap onto more than one row. Needs Groups Anchor on a centre position.\n\nDefault: all groups stay centred together, so they shift sideways as the raid fills up.\n\nFixed: the first groups stay put, and extra groups appear to one side of them."] = true
L["What to Export"] = true
L["What to Import"] = true
L["What's new in %s"] = true
L["When auto-detect is OFF, select which raid buffs to monitor manually."] = true
L["When enabled, a spark at the end of the health bar shows when incoming heals would overheal."] = true
L["When enabled, the group you are in will always be displayed first."] = true
L["When you enter matching content, the layout's overrides are applied on top of your global settings. If no layout matches, global settings are used as-is."] = true
L["While editing, each setting shows its override status:"] = true
L["Which side of the power bar the mana bar sits on. On a bar that runs up and down, Above is its left side and Below its right."] = true
L["Width"] = true
L["Width, height, scale, spacing and border follow your Party or Raid frames — choose which below. Change any of them to override it for these frames; use the reset button beside an overridden setting to revert it. Auras are not affected: they come from the Aura Designer Template below, or from the group you are in when it is left on Inherit."] = true
L["Wrap Spacing"] = true
L["Will replace existing Mythic layout"] = true
L["World bosses, outdoor raids (1-40)"] = true
L["X Color"] = true
L["X Mark"] = true
L["X Size"] = true
L["Yellow=high, Orange=highest, Red=tanking."] = true
L["Yes"] = true
L["You're using %s. Running both may show two sets of frames, so turn one off."] = true
L["You already have a filter with that name. Name the imported filter:"] = true
L["You already have a filter with these spells: \"%s\". Import a separate copy anyway?"] = true
L["You can enable or disable the spells shown, but not add new ones. Create a custom filter to add your own."] = true
L["Your UI Scale is already pixel-perfect for this resolution."] = true
L["Z to A"] = true
L["Zoom Icon"] = true
L["%sGlobal: 80%s %s— Setting matches global, no override stored%s"] = true
L["%sModified%s %s— Setting differs from global. Click%s %sreset%s %sto revert.%s"] = true
L["• Text Designer (Name, Health, Status & custom text)\n• Buff Stack & Duration\n• Debuff Stack & Duration\n• Pet Frame Text\n• Targeted Spell Duration\n• Defensive Icon Duration\n• All Icon Text (Res, Summon, etc.)\n• Group Labels (Raid)\n• Targeted List\n• Personal Targeted Spell\n• Aura Designer Indicators\n• Pinned Frames"] = true
-- Popup.lua strings.
-- The WizardBuilder.lua orphans that used to sit in this block have been pruned with
-- the rest of the locale orphans. ⚠ The reason given for leaving them — "pruning them
-- is the same edit across all 11 locale files" — was WRONG: the 10 translated files
-- are 9-line packager stubs holding zero keys, so a key lives in enUS.lua only.
-- "Cancel", "Next", "None", "Party" and "Raid" survived the cut because they
-- have real readers (Popup.lua, ClickCasting/UI/BindingEditor.lua, DesignerPresets.lua).
-- "Back" was on that list in error — its only reader was the wizard runtime's step
-- navigation, which went with Popup.lua's trim, so the key is now gone too.
L["Name"] = true
L["Notice"] = true
L["Test Mode"] = true

L[" then "] = true
-- AuraDesigner/Options.lua strings
L[" filter"] = true
L[" filters"] = true
L[" indicator"] = true
L[" indicators"] = true
L["A bar that drains as it expires"] = true
L["ACTIVE INDICATORS"] = true
L["A condition group is empty and is being ignored."] = true
L["A row of icons that arranges itself as auras come and go."] = true
L["AND"] = true
L["Add Filter"] = true
L["Ambience"] = true
L["Aura Designer is disabled"] = true
L["Auto (%s)"] = true
L["Auto Layouts is disabled"] = true
L["Auto (detect spec)"] = true
L["Bar"] = true
L["Bar Texture"] = true
L["Blend %"] = true
L["Blizzard's debuff categories"] = true
L["CATEGORIES"] = true
L["COPY APPEARANCE FROM"] = true
L["Categories shown here are hidden from the main debuff bar automatically."] = true
L["Channel"] = true
L["Click"] = true
-- The Aura Designer row page's name for the block the card captions "COPY
-- APPEARANCE FROM". A row's label is a NAME, in sentence case like every other
-- one on the page; the caption inside it stays as it is.
L["Copy Settings to %s"] = true
L["Custom Sound Path"] = true
L["Customise"] = true
L["DEBUFF GROUPS"] = true
L["Debuff Group"] = true
L["Debuff rows are set up on the Debuffs tab."] = true
L["Default Frame Level"] = true
L["Default Icon Size"] = true
L["Default Scale"] = true
L["Desaturate When Missing"] = true
L["Disable Blizzard Party Frames"] = true
L["Disable Blizzard Raid Frames"] = true
L["Drag"] = true
L["Drop on an anchor point to move %s"] = true
L["Drop on an anchor point to place %s"] = true
L["Duration & stack display"] = true
L["Duration Anchor"] = true
L["Duration Text Color"] = true
L["Effects"] = true
L["Enable Aura Designer"] = true
L["Enable Sound Alert"] = true
L["Play when the buff is applied"] = true
L["Buff Dropped"] = true
L["Stack Gained"] = true
L["Enable Buff-Dropped Sound"] = true
L["Enable Stack-Gained Sound"] = true
L["Enable the checkbox above to use"] = true
L["FRAME PREVIEW"] = true
L["Fill Color"] = true
L["Filter Group"] = true
L["Filters"] = true
L["Follows one of your filters"] = true
L["GROUP NAME"] = true
L["GROWTH"] = true
L["Give this aura its own border"] = true
L["Global"] = true
L["HP"] = true
L["Health"] = true
L["Hide Duration Above Threshold"] = true
L["Hide Icon (Text Only)"] = true
L["Icon"] = true
L["Icon size, scale & border"] = true
L["Import Buffs Tab Defaults"] = true
L["Import from Buffs Tab"] = true
L["Import your existing Buffs tab settings as defaults for all auras. Compatible settings will be applied automatically."] = true
L["Imported!"] = true
L["IMPROVED"] = true
-- Chat confirmations for the Aura Designer's keep-or-replace question: it writes the Buff
-- Bar's own Show Buffs setting, which lives on another page, so the answer has to say so.
-- Sits beside "Keep Buffs" / "Replace Buffs", the buttons that produce it.
L["Buffs kept alongside Aura Designer."] = true
L["Buffs turned off — Aura Designer is replacing them."] = true
L["Keep Buffs"] = true
L["LINKED FILTERS"] = true
L["Layout Group"] = true
L["Layout Groups"] = true
L["MEMBERS"] = true
L["Match Frame Height"] = true
L["Match Frame Width"] = true
L["Master"] = true
L["Music"] = true
L["Name Text Color"] = true
L["No %s effects configured."] = true
L["No categories selected"] = true
L["No filters available"] = true
L["No filters linked yet"] = true
L["No groups yet. Click '+ Add Group' to create one."] = true
L["No items yet"] = true
L["No members yet"] = true
L["No trackable spells found for this spec.\n\nYou can select a different spec using the dropdown above."] = true
L["Not available for Debuffs. Use Layout Groups instead."] = true
L["PLACEMENT"] = true
L["Per-aura overrides"] = true
L["Percent"] = true
L["Place %s at %s"] = true
L["Placement"] = true
L["Position & anchors"] = true
L["Position managed by: %s"] = true
L["Preview Scale"] = true
L["How large the mock frame is drawn here. Changes nothing in game."] = true
L["Preview Sound"] = true
L["Priority"] = true
L["DF Pulsate"] = true
L["DF Dash"] = true
L["DF Chase"] = true
L["DF Proc"] = true
L["DF Flash"] = true
L["DF Pixel"] = true
-- No "DF " prefix on purpose: that prefix marks a DF-owned reimplementation, and this
-- one really is the game's own widget (Blizzard_SharedXML/MarchingAnts, 12.1.5) — the
-- same border their raid-frame dispel option draws.
L["Marching Ants"] = true
-- Caster name (12.1.5 SetCasterName). "Include Realm Name" rather than "Show Realm":
-- the name is already showing, the question is whether the realm is appended to it.
L["Caster Name"] = true
-- Shown (and used as the Enable tooltip) when every spell behind an aura is a MEASURED
-- no-refresh-window. Names the way out on purpose: the failure this prevents is a healer
-- wanting "warn me before this drops", finding it under Pandemic rather than Expiration,
-- and configuring a cue that can never fire.
L["This aura has no refresh window, so a pandemic highlight would never appear. Use Expiration to warn when it is about to run out."] = true
L["Show Caster Name"] = true
L["Include Realm Name"] = true
L["Color by Class"] = true
L["Hide Intro Flash"] = true
L["Animation Color"] = true
L["Animation Frequency"] = true
L["Animation Inset"] = true
L["Animation Offset X"] = true
L["Animation Offset Y"] = true
L["Animations run per-border and may impact FPS in larger raids. Use sparingly on high-priority alerts."] = true
L["Animation Blend Mode"] = true
L["Animation Length"] = true
L["Animation Particles"] = true
L["Animation Scale"] = true
L["Animation Thickness"] = true
-- ★★ HOW THE EFFECT'S COLOUR MIXES WITH WHAT IS BEHIND IT. Krathe, 2026-09-10: "if I've set
-- it to red it will show orange when over a yellow border... I'm sure we used to offer up a
-- blend mode for animation?" We never did -- L["Border Blend Mode"] governs the border's own
-- EDGES, not the effect over them, which is an easy pair to read as one control.
-- ⚠ THE TOOLTIP NAMES HIS EXACT SYMPTOM, because that is the sentence that tells someone
-- looking at an orange effect they picked red for which control they are looking for.
-- ⚠ "Default" IS A REAL OPTION, not a placeholder: each effect had its own hardcoded mode
-- (DF Chase and DF Proc additive, the rest not), and Default is how a profile keeps it.
-- The value labels reuse L["Blend"] / L["Add"] / L["Modulate"] / L["Disable"] / L["Default"].
L["How the effect's colour mixes with what is behind it. Add brightens whatever it crosses, so a red effect reads orange over a yellow border — it is what makes a glow glow. Blend draws the colour exactly as picked. Default keeps this effect's original look."] = true
L["Border Animation"] = true
L["Blink"] = true
L["Corner Length"] = true
L["Replace"] = true
L["Replace Buffs"] = true
L["Remove this condition group."] = true
L["Remove this stop"] = true
L["Reset"] = true
L["Reset All Aura Configs"] = true
L["Right-click"] = true
-- ⚠ L["Seconds"] is the Color by Time scale tab ONLY. It briefly also labelled a
-- no-roll-up duration format; that format was dropped before shipping, so do not read
-- this key as a Duration Format label — those are Standard / Units / Timer below.
L["Seconds"] = true
L["Standard"] = true
L["Timer"] = true
L["Units"] = true
-- ⚠ Contains a literal %. Safe only because option labels are displayed verbatim
-- (SetText) and never passed through format(). Do not start formatting them.
L["Units + %"] = true
L["Select"] = true
L["Select a filter"] = true
L["Select a spell"] = true
L["Select indicator..."] = true
L["Select trigger for %s"] = true
L["Show Stacks"] = true
L["Show When Missing"] = true
L["Size & Orientation"] = true
L["Sound"] = true
L["Sound Alert"] = true
L["Sound alerts only work when you are in a group."] = true
L["Sound alerts play when anyone gains this buff, including your own casts."] = true
L["Sound Alerts"] = true
L["Sound Effects"] = true
L["Spec:"] = true
L["Spell Group"] = true
L["Spells you choose yourself"] = true
L["Square"] = true
L["Stack Anchor"] = true
L["Stack Font"] = true
L["Stack Outline"] = true
L["Stack Scale"] = true
L["Stack Text"] = true
L["Stack Text Color"] = true
L["Standard Buffs"] = true
L["Standard buff visibility is managed on the Buff Bar page."] = true
L["TRIGGERED BY"] = true
L["This aura's border always shows. Priority still applies to its other effects."] = true
L["Threshold Mode"] = true
L["Timing"] = true
L["Tint"] = true
L["Tint Entire Bar"] = true
L["Type"] = true
L["Volume"] = true
L["Would you like to keep standard buff icons alongside\nAura Designer, or let it fully replace them?"] = true
L["a placed indicator to remove it from the frame"] = true
L["a placed indicator to reposition it on the frame"] = true
L["A filter cannot drive this effect."] = true
L["A small coloured square"] = true
L["ADD A DEBUFF GROUP"] = true
L["ADD A LAYOUT GROUP"] = true
L["ADD AN INDICATOR"] = true
L["Add to my frames"] = true
L["Any look, driven by one spell"] = true
L["an indicator on the frame to expand its settings"] = true
L["Choose an aura first."] = true
L["HOW SHOULD IT SHOW?"] = true
L["item"] = true
L["items"] = true
L["No effects configured yet.\nAdd one from a spell or a filter above."] = true
L["No effects configured yet.\nPick a style above to get started."] = true
L["No sound file selected. Choose a sound from the dropdown or enter a custom path."] = true
L["Next"] = true
L["Not for filters"] = true
L["Not needed"] = true
L["Outlines the whole frame"] = true
L["Pick a look above."] = true
L["Plays a sound. Nothing changes on the frame."] = true
L["Ready to add"] = true
L["Recolours the frame background"] = true
L["Recolours the health bar"] = true
L["Recolours the health numbers"] = true
L["Recolours the player's name"] = true
L["Sound file could not be played: %s"] = true

L["The new profile changes which frame modes are enabled. A UI reload is required to apply this.\n\nReload now?"] = true
L["The same frame changes, driven by a whole filter"] = true
L["The spell's own artwork"] = true
L["This effect changes the whole frame."] = true
L["WHERE?"] = true
L["WHICH AURA?"] = true
L["Which corner of the frame area the groups start from, and which way they fill. The area is always sized for all eight groups, so the unused space falls on the opposite side."] = true
L["WHICH KIND OF GROUP?"] = true
-- The Text Designer's filter glyph says the same thing about its own list. Kept
-- BESIDE its twin rather than filed under the Text Designer, so a translator sees
-- the pair together and cannot render one of them differently by accident.
L["Which incoming heals the bar shows: all sources, only yours, or only from others."] = true
L["Which end of a group its players fill from. A group with fewer than five players leaves its empty space at the opposite end."] = true
L["While in a raid group you can only edit the active layout. Leave the raid group to edit other layouts."] = true

-- Nicknames
L["%d overridden"] = true
L["%d received"] = true
L["%d rules"] = true
L["1 received"] = true
L["1 rule"] = true
L["Accept from"] = true
L["Add Nickname"] = true
L["Add from"] = true
L["Add from:"] = true
L["Added"] = true
L["Addon nicknames conflict"] = true
L["All nicknames"] = true
L["Angle  <name>"] = true
L["Apply to"] = true
L["Asterisk  name*"] = true
L["Auto-share on group join"] = true
L["B.net"] = true
L["Blocked"] = true
L["Blocked by you"] = true
L["Blocked: contained formatting codes"] = true
L["Blocked: contains a filtered word"] = true
L["Blocked: empty"] = true
L["Blocked: too long"] = true
L["Both %s and %s are set to show nicknames on your frames.\n\nWhich one should decide the names shown here?"] = true
L["Brackets  [name]"] = true
L["Character / text"] = true
L["Contains"] = true
L["Contains: matches any character whose name contains this text."] = true
L["Enable Nicknames"] = true
L["Ends with"] = true
L["Ends with: matches any character whose name ends with this text."] = true
L["Exact name"] = true
L["Exact: matches only this character. Add a realm as Name-Realm."] = true
L["Favourite"] = true
L["Friends"] = true
L["Guild"] = true
L["Mark nicknames"] = true
L["Marker"] = true
L["Marker style"] = true
L["Match"] = true
L["My added"] = true
L["Name Precedence"] = true
L["Names on frames decided by"] = true
L["Needs re-link"] = true
L["Never"] = true
L["Nickname"] = true
L["Nickname Settings"] = true
L["Nicknames"] = true
L["Nicknames are account-wide — shared across every character and profile, on both Party and Raid."] = true
L["No B.net friends found."] = true
L["No characters found."] = true
L["No group members found."] = true
L["No nickname rules yet. Add one above."] = true
L["No nicknames received yet."] = true
L["Northern Sky Raid Tools can also show nicknames on DandersFrames frames. Choose which one decides the names shown here."] = true
L["Off: this aura shares the frame's single border. If two auras both want it, the higher Priority one shows."] = true
L["On: it draws its own border alongside the others. Give them different Insets so they nest instead of covering each other."] = true
L["Overlapping rule"] = true
L["Overlaps with rule(s) %s. For names they share, the rule higher in the list wins."] = true
L["Overridden"] = true
L["Parentheses  (name)"] = true
L["Raid/Party"] = true
L["Received Nicknames"] = true
L["Received only"] = true
L["Replace character names with custom nicknames on party and raid frames."] = true
L["Request"] = true
L["Rule #%d (%s) is higher in the list and already matches these names, so this rule never applies. Move it above #%d to use it."] = true
L["Rules are checked top to bottom — the first one that matches a name wins. Drag a row by its grip to change priority."] = true
L["Saved for your current specialization. Match Form follows your form: Energy in Cat Form, Rage in Bear Form. Mana keeps the bar on mana in every form."] = true
L["Saved Nicknames"] = true
L["Share now"] = true
L["Share via"] = true
L["Sharing & Sync"] = true
L["Source"] = true
L["Starts with"] = true
L["Starts with: matches any character whose name begins with this text."] = true
L["This Battle.net friend could not be matched after an update. Remove this rule and add them again."] = true
L["This only changes who controls names on DandersFrames frames - you can change it later in Nicknames settings."] = true
L["Use %s nicknames"] = true
L["You are not in a guild."] = true
L["Your click-casting bindings came from WoW Forever. They have been put aside because spells differ on retail, and come back if you use them on WoW Forever again."] = true
L["Your modules"] = true
L["Your click-casting bindings came from retail. They have been put aside because spells and ranks differ on WoW Forever, and come back if you use them on retail again."] = true
L["Your nickname (broadcast)"] = true

-- Localization gap fixes (community zhTW pass): strings previously hardcoded in English
-- Test Mode panel
L["Aggro"] = true
L["Animate Health"] = true
L["Animate Targeted List"] = true
L["Bars & Overlays"] = true
L["Click to copy texture path"] = true
L["Click to open settings"] = true
L["Disable Test Mode"] = true
L["Enable Test Mode"] = true
L["Frame Count"] = true
L["Full"] = true
L["Full changelog"] = true
L["Indicators & Icons"] = true
L["Missing Buff"] = true
L["Selection"] = true
L["Show Auras"] = true
L["Show Pets"] = true
-- Pinned frames
L["Pinned %d"] = true
-- Grid layout dropdown
L["Wrap"] = true
-- The filter-selection groups. ONE string, shown by both the Buff Bar page and the
-- Defensive Icon page: since selection moved out of Aura Filters, those two groups
-- do the same job for two different consumers, and stating the combine rule twice
-- is how the two wordings drift apart.
--
-- ⚠ "Selected", not "enabled" — the addon's word for a checked box is select /
-- unselect throughout. This replaced an "Enabled filters are combined…" variant
-- that only the Defensive Icon used.
L["Selected filters are combined — a buff matching any of them is shown."] = true

-- The live total under the Buff Bar's filter list, and that page's only feedback
-- above the frame level: everything else there says what you switched ON, and
-- nothing said what it adds up to. The Filter Designer's tab strip used to carry
-- this number and lost it when the tabs went.
--
-- ⚠ Counts distinct AURAS (records), not spell IDs — one record can carry several,
-- so an id-based count reports roughly triple. See R:CountSelection.
--
-- ⚠ "every buff" covers three different unbounded cases: All Buffs on, nothing
-- selected at all (the bar falls back to everything), and Uncategorised Buffs,
-- which admits auras the registry has never seen. None has a total, and inventing
-- one would be worse than saying so.
L["Tracking %d auras."] = true
L["Tracking every buff."] = true

-- Header for the same two groups. The Defensive Icon's is L["Defensive Filters"];
-- this is the buff bar's.
L["Buff Filters"] = true

-- The Debuff Bar page's own group. It deliberately does NOT share the buff wording
-- above, and has no Manage Filters button, because these are not filters in the
-- registry sense at all: membership is Blizzard's and cannot be edited, added to or
-- duplicated. Saying so in the group's own subtitle is what stops a reader carrying
-- the buff mental model across — which is exactly what the old shared tab strip
-- invited them to do.
L["Debuff Filters"] = true
L["These categories are Blizzard's and cannot be edited."] = true

-- Text Designer
L["Preview placeholder (visual mockup)"] = true

-- GUI rework localization pass: widget labels + ClickCasting chat messages
L["+%d triggers"] = true
L["Group %d"] = true
L["Changelog"] = true
L["Tank Icon Path"] = true
L["Healer Icon Path"] = true
L["DPS Icon Path"] = true
L["Pending Text"] = true
L["Accepted Text"] = true
L["Declined Text"] = true
L["Carrier Text"] = true
L["Casting Text"] = true
L["Tank Text"] = true
L["Assist Text"] = true
L["Copy Party settings to Raid?\n\nThis will overwrite all Raid settings with your current Party settings."] = true
L["Copy Raid settings to Party?\n\nThis will overwrite all Party settings with your current Raid settings."] = true
L["Please set a binding key first."] = true
L["That binding already exists."] = true
L["Item already in list"] = true
L["Cannot switch profiles during combat"] = true
L["Empty import string"] = true
L["Invalid format (expected !DFC1! or DF01: header)"] = true
L["Failed to decode import data"] = true
L["Invalid profile data"] = true
L["Import cancelled"] = true
L["Imported profile: %s"] = true
L["Note: Some imported spells may not work with your current class/spec"] = true
L["Conflict warning disabled. Both addons will remain enabled."] = true
L["You can re-enable this warning by typing: /df debug cc resetconflict"] = true
L["Blizzard click-casting profile reset to default."] = true
L["Please enter a macro name"] = true
L["Please enter macro text"] = true
L["Macro text exceeds 255 characters"] = true
L["Please enter a spell name"] = true
L["Imported %d macro(s). "] = true
L["Updated %d macro(s)."] = true
L["All macros already imported."] = true


-- GUI rework: complete localization coverage for touched files
L["' profile."] = true
L["'?\n\nThis will copy your current settings, then apply the selected import categories on top."] = true
L["(Empty)"] = true
L["+ Drop Item"] = true
L["..."] = true
L["%d icons, drawn from Google Material Symbols (Apache 2.0)"] = true
L["%d more"] = true
L["Add Trigger"] = true
L["Add aura"] = true
L["Assist"] = true
L["Blue"] = true
L["Character Imports"] = true
L["Clear Assignment"] = true
L["Click icon to copy path • Icons are white and can be tinted with SetVertexColor()"] = true
L["Click to assign a profile that activates"] = true
L["Click to assign a specific profile"] = true
L["Click to change assignment"] = true
L["Click-Cast Profiles"] = true
L["Command + Left Click bindings do not work on macOS. "] = true
L["Consumables (Drag items here)"] = true
L["Control"] = true
L["Copied: "] = true
L["Create a simple macro without opening the full editor."] = true
L["Create new profile '"] = true
L["Custom Macros"] = true
L["Custom name, health and status text"] = true
L["Customize role colors used by any border whose Color Source is set to Role. Applies to Tank, Healer, and Damager assignments."] = true
L["Delete binding for %s?"] = true
L["Disable this if you want to use the same profile"] = true
L["Equipment Slots"] = true
L["Follow"] = true
L["General Imports"] = true
L["Global: "] = true
L["Gray"] = true
L["Green"] = true
L["Harmful"] = true
L["Helpful"] = true
L["Hide In Combat"] = true
L["Import settings into current profile?\n\n"] = true
L["In Text mode the timer joins the status text and uses its font, colour and position."] = true
L["Inherit"] = true
L["Instanced/PvP"] = true
L["LAYOUT GROUPS"] = true
L["Mac Limitation"] = true
L["Macro: "] = true
L["Material Icons Preview"] = true
L["Shared UI kit"] = true
L["Menu"] = true
L["Middle Click"] = true
L["Mouse 4"] = true
L["Mouse 5"] = true
L["Mouse 6"] = true
L["Mouse 7"] = true
L["Mouse 8"] = true
L["Multiple bindings on the same key may not work as expected. Save anyway?"] = true
L["Open Menu"] = true
L["Option (Alt)"] = true
L["Orange"] = true
L["Paste string above, then Parse"] = true
L["Paths are relative to your WoW folder and must start with Interface\\. Pasting a full path works — anything before 'Interface' is stripped. Leave empty for DF Icons."] = true
L["Purple"] = true
L["Racial"] = true
L["Recommendation:"] = true
L["Red"] = true
L["Save Anyway"] = true
L["Scroll Down"] = true
L["Scroll Up"] = true
L["Search every setting..."] = true
L["Set Focus"] = true
L["Specialization"] = true
L["Sync with Raid"] = true
L["The binding will be saved, but it will not trigger in-game."] = true
L["Theme Color:"] = true
L["This is a World of Warcraft client limitation, not an addon bug."] = true
L["Timer Text"] = true
L["Timer Color"] = true
L["Timer Offset X"] = true
L["Timer Offset Y"] = true
L["Tip: Check 'Create New Profile' to import without affecting your current settings."] = true
L["Use "] = true
L["WARNING: This will permanently overwrite settings in your '"] = true
L["White"] = true
L["Yellow"] = true
L["[Char]"] = true
L["[Cus]"] = true
L["[Gen]"] = true
L["[Party]"] = true
L["[Raid]"] = true
L["created when you switch to a talent loadout that"] = true
L["doesn't have a profile assigned."] = true
L["for all your loadouts."] = true
L["instead of Command for left click modifiers."] = true
L["is already bound to:"] = true
L["It is changing %d settings on your raid frames."] = true
L["or "] = true
L["when switching to this spec"] = true

-- Color by Time: one shared ramp per unit (tabbed Colours-page editor + legend,
-- per-indicator expiry unit)
L["Border & Tint"] = true
L["Set per indicator. Can't blend colors — always steps."] = true
L["Shared by all duration text."] = true
L["How this renders"] = true
L["steps"] = true
L["The expiry border and tint always step between colors."] = true
-- Unit segments on a threshold toggle. Single glyphs, but still localised: the
-- seconds abbreviation is language-dependent even where the percent sign is not.
-- Each segment tooltips its full name (L["Seconds"] / L["Percent"]).
L["s"] = true
L["%"] = true


-- ============================================================
-- COLOR PICKER (GUI/ColorPicker.lua)
-- Class names in the Class tab are NOT here: they resolve from the
-- client's own LOCALIZED_CLASS_NAMES_MALE. The R/G/B/A% channel letters
-- stay untranslated (they are the standard colour-model abbreviations).
-- ============================================================
L["Circle"] = true
L["Click 'Save' to add current color"] = true
L["Color already saved"] = true
L["Color deleted: %s"] = true
L["Color picker hook installed"] = true
L["Color picker hook removed"] = true
L["Color saved: %s"] = true
L["Colors appear here when you apply them"] = true
L["Copy hex to clipboard"] = true
L["DandersFrames Color Picker"] = true
L["Failed to install hook (already hooked or API not available)"] = true
L["Hex"] = true
L["Maximum saved colors reached (%d)"] = true
L["No recent colors yet"] = true
L["No saved colors yet"] = true
L["Okay"] = true
L["Press Ctrl+C to copy:"] = true
L["Recent"] = true
L["Saved"] = true
L["Tracing is in the debug console - enable the COLORPICKER category."] = true

-- ============================================================
-- SETTING TOOLTIPS (the curated set — only where the label alone
-- cannot carry the setting; see GUI:AttachTooltip). Long by design:
-- a tooltip that restates the label is worse than none.
-- ============================================================
L["How fast the effect runs. On DF Dash this is how quickly the dashes march around the edge, and 0 holds them still. On the others it is the pulse rate, where 0 means the effect's own default speed."] = true
L["How many separate lights travel around the border. More reads as busier and costs a little more to draw."] = true
L["How long each moving segment is. Short values read as darting sparks, long ones as a sweeping tail."] = true
L["How heavy the moving effect is. Separate from Border Thickness — the animation draws on its own layer, so it can be thicker or thinner than the border underneath."] = true
-- %s three times over = the effect names, which are the dropdown's OWN labels
-- (L["DF Chase"] / L["DF Proc"] / L["DF Flash"], defined above) rather than English
-- baked into the sentence — so this reorders like any other sentence.
L["How large the effect draws. On %s, the size of each sparkle; on %s and %s, how far the glow reaches beyond the border."] = true
L["Moves the effect in or out from the edge, independently of the border. Push it outward to make a glow spill past the frame."] = true
L["These effects open with a one-off burst before settling into their loop. Turn this on to skip the burst and go straight to the loop."] = true
-- Replaces the line above on an aura-icon border card, where the intro can never
-- play and the checkbox is permanently greyed. Sits beside its twin so a translator
-- sees the pair.
L["Aura icons can't play the intro flash, so the effect always starts on its loop. Only the frame-level border can show the intro."] = true
L["How far the effect runs along each edge from the corner before stopping. Small values leave four short brackets instead of a full outline."] = true
L["Where the border colour comes from. Static uses the colour below; Class and Role read it from the unit, so the border tells you who you are looking at without reading the name."] = true
L["Pulls the border inward (positive) or pushes it outward (negative) from the edge. Thickness is how heavy the line is, Inset is how far in it sits, Offset slides the whole border sideways."] = true
L["How the border colour mixes with whatever is behind it. Blend is normal. Add brightens and is what makes a colour glow. Modulate darkens. Disable ignores opacity entirely and draws the colour flat."] = true
L["Which part of the element the text is pinned to. Offset X and Y then nudge it from there."] = true
L["How the text sits inside its own box, once Anchor has decided where that box goes. Only visible on text wide enough to have slack — Anchor is what moves it around the element."] = true
L["What the tooltip attaches to. Game Default hands it back to Blizzard's own placement; Cursor follows the mouse; Unit Frame pins it to the frame you are hovering."] = true
L["Which point of the thing above the tooltip hangs from. Greyed out under Game Default, because Blizzard is placing it."] = true
L["What the tooltip attaches to. Aura tooltips are drawn by the game and can only attach to the icon or follow the cursor."] = true
L["Which point of the icon the tooltip hangs from. Under Cursor, it picks which side of the cursor the tooltip opens on."] = true
L["Attached puts each pet beside its owner's frame, so you read them together. Separate Pet Group collects every pet into one block you can place anywhere. The rest of this page changes to match your choice."] = true
L["Which side of your party or raid frames the whole pet block sits on. Use the offsets below to nudge it from there."] = true
L["Sizes each pet frame to its owner's, so the pair stays aligned when you resize the unit frames. The Width slider below greys out while this is on."] = true
L["Sizes each pet frame to its owner's, so the pair stays aligned when you resize the unit frames. The Height slider below greys out while this is on."] = true
L["Power Type gives each resource its own game colour — blue mana, yellow energy, red rage. Class colours every bar by the unit's class instead, and Custom uses one fixed colour for everyone."] = true
L["Watches whichever raid buff your own class provides, and follows you when you change character. Turn it off to pick the buffs to watch by hand below."] = true
L["Stops the raid buffs tracked here from also taking up a slot in the normal buff row, so the missing-buff icon is the only place they appear."] = true
L["Only highlight threat while YOU are tanking. As a healer or damage dealer the highlight stays off entirely."] = true
L["Skip the highlight on tanks in your group — they are supposed to have threat, so lighting them up is noise. Everyone else still shows."] = true
L["Where the coloured wash sits on the frame. Full covers the whole bar; the edge options leave the middle clear so you can still read health and text underneath."] = true
L["Keeps the wash inside the filled part of the health bar, so it shrinks as the unit takes damage instead of covering the empty section too."] = true
L["Where the dispel display sits against the other frame elements. Raise it to draw over absorbs and heal prediction, lower it to sit beneath them. Show On Current Health Only ignores this and always stays below them."] = true
L["Dims the frame underneath the wash so the dispel colour reads cleanly over a bright class colour or a busy health bar."] = true

-- ============================================================
-- SETTING TOOLTIPS (the curated set — only where the label alone
-- cannot carry the setting; see GUI:AttachTooltip). Long by design:
-- a tooltip that restates the label is worse than none.
-- ============================================================
L["How far inside the icon edge the reveal sits. Negative values push it outward, so it rings the icon rather than sitting on it."] = true
L["How far the dispel-type ring sits inside the icon edge. Negative values push it outward into a halo around the icon instead."] = true
L["How far inside the frame edge the highlight sits. Negative values push it outward, so it rings the frame instead of hugging it — useful when the highlight would otherwise sit under auras or text."] = true
L["How far inside the frame edge the dispel border sits. Negative values push it outward, ringing the frame rather than hugging it."] = true

-- ============================================================
-- SETTING TOOLTIPS: Unit Frames pages (same rules as the curated sets above).
-- Alphabetical within the block.
-- ============================================================
L["Added to the frame's height. 0 makes the portrait as tall as the frame, negative values shrink it and positive values grow it."] = true
L["Class and Spec Icons have nothing to show for an NPC, so choose what NPCs show instead."] = true
L["Class uses your class colour, Power Type uses the game's own colour for that resource, and Custom uses one colour you pick."] = true
L["Colour for charged combo points, which some Rogue talents create."] = true
L["Fill colour used while your interrupt is still on cooldown. Needs Show Kick-Ready Mark on."] = true
L["Frees the cast bar from the frame so you can place it anywhere with the mover. Off keeps it just above or below the frame."] = true
L["Frees the class power from the frame so you can place it anywhere with the mover. Off keeps it just above or below the frame."] = true
L["Hides the game's own cast bar for your character. Until you change it, this follows your DandersFrames player cast bar and hides while that is on."] = true
L["How many boss frames sit in a line before the next one starts a new line. With Up or Down growth, each new line is a column beside the first."] = true
L["Keeps the detached bar pinned to its frame's edge, so it moves when the frame moves. Off leaves it where you put it on screen."] = true
L["Moves the power bar out of the frame with its own size, onto the point of the frame's edge you pick below."] = true
L["Pips shows one block per point. Single Bar shows one bar that fills up."] = true
L["Puts a glow round the bar when the game marks the spell as important, usually one worth interrupting or avoiding."] = true
L["Shades the end of the bar by your current network delay. You can queue your next spell once the fill reaches the shaded part."] = true
L["Shows a Brewmaster's staggered damage as a bar that turns from green to yellow to red as it grows. Off shows nothing on a Brewmaster."] = true
L["Shows a Death Knight's six runes, each refilling on its own. Off shows nothing on a Death Knight."] = true
L["The Text Designer template this frame uses while its style is Bars. Each style keeps its own, so switching style also switches the text layout."] = true
L["The Text Designer template this frame uses while its style is Ring. Each style keeps its own, so switching style also switches the text layout."] = true
L["While your interrupt is on cooldown, a mark shows where in the enemy's cast it comes back. If the mark is before the end, you can still interrupt in time."] = true
L["Who draws this frame. DandersFrames draws its own, Blizzard keeps the game's frame, and Hidden shows neither. Takes a reload."] = true

-- ============================================================
-- SETTING TOOLTIPS: raid layout, moving, sorting and pinned frames
-- (Frame, Sorting and Pinned Frames pages). Alphabetical within the block.
-- ============================================================
L["Adds a handle beside your frames that stays on screen while they are locked. Drag it to move the frames, or click it to run the actions set below."] = true
L["Lays the raid out as separate groups 1 to 8. Turn it off to put everyone in one grid that wraps after a set number of players and sorts the whole raid together."] = true
L["Lets the FrameSort addon decide the order of your frames, for party and raid alike. The sorting options on this page are hidden while it is on."] = true
L["Player Frames shows the group members you choose. Friendly Boss NPCs shows friendly encounter NPCs instead, such as an ally you must keep alive during a boss fight."] = true
L["Space between the edge of the frame and its health bar on every side, so the frame background shows as a margin around the bar."] = true
L["Splits damage dealers into melee and ranged, so each gets its own place in Role Priority. Your own spec is read directly, but other players are judged by class, so melee specs of hybrid classes such as Feral or Enhancement count as ranged."] = true
L["Uses one opacity out of combat and another in combat, in place of the single Global Frame Fade."] = true
L["What clicking the handle this way does: Quick Switch opens a list of profiles to pick from, and Cycle Next moves straight to the next one. In combat only Open Settings, Reload UI, Ready Check and Pull Timer work."] = true
L["Where the grid sits inside the space kept for a full 40-player raid when fewer players are shown. Center keeps it in the middle, and the other options push it to that edge."] = true
L["Where your own frame goes. Always First or Always Last keeps you at that end, and Sorted with Group places you by the same rules as everyone else."] = true
L["Which Aura Designer template sets the auras on these frames. Inherit uses the one your party or raid frames use, named in brackets."] = true
L["Which edge the first row starts at. New rows are added towards the other edge as the raid fills."] = true
L["Which of your frame setups, party or raid, these frames copy their width, height, scale, spacing and border from. Change any of them below to override it for these frames only."] = true
L["Which side the first column starts at. New columns are added towards the other side as the raid fills."] = true
L["Which Text Designer template sets the text on these frames. Inherit uses the one your party or raid frames use, named in brackets."] = true

-- ============================================================
-- SETTING TOOLTIPS: aura bars (Buff Bar, Debuff Bar, Defensive Icon, Dispel
-- Overlay and the shared border animation / pandemic controls). Alphabetical within the block.
-- ============================================================
L["Adds a moving effect to the border to draw the eye, such as a blink, a glow or sparkles running round it. Pick None to keep the border still."] = true
L["Glow brightens what is underneath so the colour shines, and shows best over dark bars. Solid lays the colour on top exactly as picked, which reads better over bright class colours."] = true
L["How far the wash reaches in from the frame edge, as a share of the frame. Has no effect on Full Frame, which always covers the whole bar."] = true
L["How long one pulse out and back takes, in seconds. Higher values pulse more slowly."] = true
L["Keeps the duration text hidden until the time left drops below the seconds set under it, so only auras close to running out show a number. Not available with the Percent format."] = true
L["Static uses your Texture and Bar Color. The other modes replace those and colour the bar from green to red as the aura runs out: DF Smooth blends between the colours, DF Stops changes in four clear steps, and Classic fades evenly along the whole bar."] = true
L["The order icons appear in. Default keeps the game's own order with your auras first, Time Remaining puts the ones about to run out first, Alphabetical sorts by name, and Order Applied keeps each aura where it first landed so icons never jump around."] = true

-- ============================================================
-- SETTING TOOLTIPS: targeted spells (Targeted List and Personal Targeted
-- Spells). Alphabetical within the block.
-- ============================================================
L["Also lists casts with no target, such as ground effects and area spells. With this off, only casts aimed at someone in your group appear."] = true
L["Applies a ready-made look in one go, setting bar size, spacing, icon, which text shows, border, background opacity and font size. You can still change any of them afterwards."] = true
L["Only shows casts the game itself marks as important, usually ones worth interrupting or avoiding, and hides the rest."] = true
L["Puts a < after the target's name, like an arrow pointing back at them."] = true
L["Puts a > before the target's name, like an arrow pointing at them."] = true
L["The order the bars appear in. Newest First puts the latest cast first, Oldest First keeps the earliest first, and Static gives each cast a fixed spot so bars never move, which can leave gaps as casts end."] = true
L["The widest this text can be before it is cut short. 0 uses the full width of the bar."] = true

-- ============================================================
-- SETTING TOOLTIPS: display and indicators (Fading, Tooltips, Highlights,
-- Icons). Alphabetical within the block.
-- ============================================================
L["Brings a faded frame back to full view while that player has a debuff you can dispel, so the fade never hides it. Only works while the Dispel Overlay is turned on."] = true
L["Fades each part of an out-of-range frame by its own amount instead of the whole frame at once. Useful for keeping names readable while the health bar dims."] = true
L["How a player with threat is shown. Health Bar Color tints their health bar by threat level instead of drawing a border or glow, and Hidden turns it off."] = true
L["How long the ready check result stays on the frames after the check ends. 0 clears it as soon as the check finishes."] = true
L["Used when an enemy is attacking the player but someone else has more threat on it, so it may soon switch targets."] = true
L["When a player is in a separate group from you, such as a dungeon finder group, shows the dungeon finder eye instead of the usual phased icon."] = true
L["When you hover a frame, shows a list of your click-casting bindings, so you can check what each click or key will cast."] = true

-- ============================================================
-- SETTING TOOLTIPS: bars (Absorbs, Heal Prediction, Health Bar). Alphabetical
-- within the block.
-- ============================================================
L["How the bar's colour mixes with the health bar under it. Normal draws the colour as picked. Additive brightens what it covers for a glowing look, and shows best over dark bars."] = true
L["How the reduced section's colour mixes with what is under it. Blend draws the colour as picked, Add brightens it into a glow, and Modulate darkens what is underneath."] = true
L["Shortens the health bar so it stops where the reduced section begins, instead of drawing the reduced section over the end of it."] = true

-- ============================================================
-- FILTER MEMBERSHIP
-- No strings here, and that is the answer rather than an omission. A buff
-- filter's spell rows spent four rounds hunting for a verb — Enable/Disable,
-- Included/Excluded, Tracked/Untracked, and a checkbox on the row's left — and
-- what they landed on was a checkbox in the row's RIGHT-hand control slot, which
-- needs no verb at all.
--   * Enable/Disable claimed authority the control lacks (the filter may be off).
--   * Included/Excluded disagreed with the header count.
--   * Tracked/Untracked was accurate but needed an 80px button on sixty rows.
--   * Show/Hide and Show/Skip belong to the BLACKLIST, which keeps them.
--   * On/Off is the FILTER switch's vocabulary, in the left list and status line.
--   * A box on the LEFT put every heavy element on one side of the row.
-- "tracked" survives once, as a noun, in the header count below.
-- ============================================================

-- Left-list row tooltips on the merged Filters page. The rows that carry these
-- are tick-only (no spell list of their own), so the tooltip is where their
-- explanation lives.
L["Buffs that belong to none of the filters above."] = true

-- Merged Filters page: the status line above the spell list. It answers ONE
-- question -- where does this filter apply -- with ONE polarity. "On" lists the
-- places; "Off" means nowhere at all. The earlier phrasing put a negative and a
-- positive in the same sentence ("Off · Party buff bar · also Defensive Icon")
-- and read as though the filter were off in both. %s is a comma-joined list, so
-- a translator must keep it as one slot.
-- ☠ A USED-BY readout, not a switch readout. It opened with the filter's own on/off
-- state while the switch lived on this page; the switch is now on each consumer's
-- page, so there is no single "on" to report and the honest question is which
-- consumers are using this filter right now. All three are equals in the list — the
-- buff bar is no longer the state with the others trailing as "also".
--
-- ⚠ "Not used yet", never "Off". Nothing on this page turned it off, so an
-- off-state would describe a switch the reader cannot see from here.
L["Used by: %s"] = true
L["Not used yet — pick it on a page that shows auras"] = true
L["Each display picks its own filters on its own page — the Buff Bar, the Defensive Icon, and Aura Designer groups. This line lists the ones using it now, across both Party and Raid."] = true

-- ☠ ONE CONSUMER, ONE MODE. The status line covers BOTH modes, because the Filter
-- Designer is not a party-or-raid page: preset overrides are per profile, custom
-- filters are per account. A consumer using this filter in both modes prints its
-- bare name; this string is only used when the two DISAGREE.
--
-- Naming a mode therefore means "watch out, these differ" — which is why the common,
-- symmetric case deliberately says nothing. Printing "(Party, Raid)" every time
-- would spend the noisiest text on the least surprising fact, in a line that already
-- has no room to spare.
L["%s (%s only)"] = true

-- The two aura BAR pages, renamed from "Buffs" / "Debuffs". Each page owns its
-- bar's appearance and placement; Aura Filters owns the contents. Under the old
-- names, "Buffs" was the obvious place to look for buff filtering and was the one
-- page that could not do it.
--
-- ⚠ ONE string each, shared by the sidebar row, every See Also, the Copy button
-- and the Aura Filters banner link. They must all read the same or the link stops
-- looking like it goes where it goes. L["Buffs"] / L["Debuffs"] still exist and
-- still mean the aura KIND (group headers, spell-picker categories) — do not merge
-- them with these.
L["Buff Bar"] = true
L["Debuff Bar"] = true

-- The filter library page, renamed from "Aura Filters" once selection moved out to
-- the bars. Two reasons, both about what the page now IS:
--   * it no longer picks anything, it only DESIGNS filters — and its page id has
--     been auras_filterdesigner all along, so the label finally matches it;
--   * it is BUFFS ONLY. "Aura Filters" implied debuffs lived there too; they never
--     really did, and the Blizzard debuff categories are on the Debuff Bar page now.
L["Filter Designer"] = true

-- The Debuff Bar's hide-list, renamed back from "Optional Debuffs".
--
-- ☠ SELECT TO HIDE. This is the one checkbox in the addon whose tick does not mean
-- "show this" — the box IS the blacklist entry, so ticking it hides the debuff. The
-- previous name and polarity kept the addon's usual meaning at the cost of a list
-- called a blacklist whose ticks meant the opposite of blacklisting. Krathe's call,
-- 2026-08-10: name it what it is, and let the tick match the name.
--
-- Every catalog entry now ships ticked (see PartyDefaults.debuffBlacklist).
L["Debuff Blacklist"] = true
L["Select a debuff to hide it from this bar. These are the only debuffs the game lets us hide."] = true

-- The caption above the filter name in the right-hand pane. It names the KIND of
-- thing selected rather than just saying "editing", because the two kinds differ in
-- what you may do to them and in how far the change reaches — a built-in filter's
-- edits are per PROFILE, a custom filter is per ACCOUNT. The left-hand section
-- headers say the same two words, so this ties a selected row to its group.
--
-- ⚠ No caption at all on Optional Debuffs: that is Blizzard's list, not one of
-- ours, so there is no filter kind to name.
L["Editing built-in filter"] = true
L["Editing custom filter"] = true

-- Hover lines for the two tab counts. They exist because the numbers count
-- DIFFERENT things — auras on one tab, categories on the other — which is a
-- consequence of the two tabs being different systems, and no bare number can say
-- so on its own.

-- The consumer chip row across the top of the Aura Filters page: what is drawing on
-- the filter library right now. Counts FILTERS, not auras — the tab strip below
-- already carries the aura total, and two numbers on one screen that look
-- comparable and are not is worse than one.
--
-- ⚠ "Not in use" rather than "0 filters". Zero reads as a quantity and invites the
-- reader to wonder what went wrong; this is a state, and for the Aura Designer chip
-- it is the most useful thing the page can say to somebody who has never opened it.
-- ⚠ The chips SWAP with the Buffs/Debuffs tab, so there are three counters, not
-- one with a noun argument: a "%d %s" sentence would take the plural rule away from
-- the translator. Filters on the buff side; categories and Aura Designer debuff
-- groups on the debuff side.
-- The BAND ARM puts the same three consumers behind a popout row instead of on
-- the page: at every width the window can be, three chips sharing that band
-- ellipsise their own counts away. This is the label on that row. Its SUMMARY is
-- the names of the consumers in use, joined — and "Not in use" below doubles as
-- the empty state there, rather than a second way of saying nothing uses this.
L["Not in use"] = true
L["1 filter"] = true
L["%d filters"] = true
-- All Buffs overrides the selection entirely, so a filter count would be true and
-- misleading at the same time.
L["All buffs"] = true
-- Chip hovers. Between them they carry the fact that each consumer picks its filters
-- in a DIFFERENT place, which is the part of this system with no single answer.
L["The Buff Bar picks its own filters, on its own page."] = true
L["The Defensive Icon picks its own filters, on its own page."] = true
L["Aura Designer filter groups and effects can use any of these filters."] = true
-- The debuff-tab pair. The Defensive Icon has no chip on that side because it has
-- no debuff side at all — its selection is buff filters only.

-- The REVERSE links: the consumer pages naming where their contents are decided.
-- The Aura Filters page has always pointed outward at its consumers; nothing
-- pointed back, so somebody who noticed a missing buff on the page named after the
-- thing they were looking at had no route to the page that decides it.
--
-- ⚠ The Buff Bar names its filters and the Debuff Bar does not, on purpose:
-- debuffs are not filters. What reaches that bar is Blizzard's fixed categories,
-- so its line says "categories" and offers only the route.
-- The same route out of an Aura Designer filter group, which can link and unlink a
-- filter but cannot change what is inside one.
--
-- ⚠ That caption link now reads L["Manage Filters"] -- the Buff Bar's own string, for
-- the identical trip -- because it opens the LIBRARY and cannot edit anything in
-- particular. Editing ONE filter is the pencil's job, below. Two links on one card
-- both claiming to edit, where only one can, is what this replaced.
--
-- Tooltip on that pencil, which now sits on every place the Aura Designer NAMES a
-- filter: a linked-filter chip in a filter group, and a trigger tag whose subject is
-- a filter rather than a spell. Both are icon-only, so this string is the only thing
-- identifying them. "this filter", not "filter": it opens the one beside it.
L["Edit this filter"] = true
-- ⚠ The DESCRIPTION half, and it is not optional. A house tooltip is a title plus a
-- line saying what happens; these two shipped title-only for one revision and drew a
-- lone bold word, which on an icon-only control just names the glyph back at you
-- (Krathe, 2026-08-10). Anything added to CreateGlyphButton needs both halves.
--
-- Says where it goes AND what you can do there, because "edit" on a control that
-- navigates is otherwise ambiguous -- it could mean rename, or edit in place.
L["Opens it in the Filter Designer, where you can change which auras it holds."] = true
-- The corner button on the two filter cards. Those cards create something that will
-- USE a filter, so the description has to say this leaves for the library rather than
-- configuring the card in front of you.
L["Build and edit your buff filters in the Filter Designer."] = true
-- Caption rows breaking the Auras sidebar into groups: one page produces reusable
-- filters and displays nothing itself, five pages are places auras appear, and the
-- Aura Designer builds displays of its own.
--
-- ⚠ These replaced "WHAT TO SHOW" / "WHERE TO SHOW IT", which encoded a what/where
-- split that no longer exists. Moving selection out to the consumers means the
-- display pages decide WHAT as well as where — so the honest distinction is not
-- what-versus-where, it is SOURCE versus CONSUMERS. Krathe spotted the captions
-- outliving their own model, 2026-08-10.
--
-- ⚠ Three parallel nouns, deliberately. A caption row reads as STRUCTURE only while
-- all of its entries are the same part of speech and the same weight; mixed verbs
-- and phrases read as more content competing with the page rows beneath them.
--
-- ⚠ They also no longer try to TEACH the model. The banner, the consumer chips and
-- the How-this-works popup all explain it; a fourth voice in the sidebar was one too
-- many, and it is the one with the least room to be accurate.
--
-- ⚠ WRITTEN uppercase, not upper-cased at runtime. string.upper on a localised
-- string is wrong in several languages and mangles non-ASCII outright, so the
-- casing has to be a translator's decision — which means it belongs in the string.
-- A translator whose language does not shout headers can simply not shout.
--
-- ⚠ L["ADVANCED"] is its own entry and NOT the existing L["Advanced"]. That one is
-- a real section header on other pages; forcing it uppercase to save a string here
-- would shout at every one of them. The same applies to L["FILTERS"], which is not
-- the old sentence-case L["Filters"] that headed the filter list.
--
-- ⚠ Short — they sit in a 220px nav column at 9px under a category row they must
-- not compete with. None of these is longer than eight characters.
L["FILTERS"] = true
L["DISPLAYS"] = true
L["ADVANCED"] = true

-- Heads the filter list on BOTH tabs, paired with "Custom Buff Filters" on the Buffs
-- tab. It replaces a bare "Filters", which repeated the Buffs/Debuffs tab strip
-- directly above it and distinguished nothing.
--
-- ⚠ It names where a filter CAME FROM, not what selecting it does. That sentence is
-- in the page banner below and nowhere else — do not "improve" this into a
-- description of the checkbox.
--
-- ⚠ Sentence case. A design mock showed letter-spaced uppercase; WoW FontStrings
-- cannot letter-space, and upper-casing a localised header is a translator's
-- decision, not ours. Translators: match the weight of your own "Custom Buff
-- Filters" — the two are peers.
L["Built-In Filters"] = true

-- The Buffs tab's banner, and the load-bearing text on this page: since the headers
-- became group names, this is the ONLY place that says what selecting a filter does.
--
-- Three beats, in the order a newcomer needs them — what a filter is, what you may do
-- to one, what selecting it does. The predecessor opened on the freedom ("You have
-- full control over buff filters"), which answers a question the reader has not
-- reached: they do not yet know what the thing is.
--
-- ⚠ "below" is a real reference to the list underneath the banner. If this page is
-- ever re-laid-out, this word has to be re-checked.
--
-- ⚠ Krathe's wording, 2026-08-09. Kept close on purpose: "auras" over "spells" is
-- his call even though the pane opposite counts in spells.
--
-- ⚠ All three %s are page LINKS, in reading order: Buff Bar, Defensive Icon, Aura
-- Designer. Keep them bare destination names — an article glued on in translation
-- lands inside the underline. Languages that must reorder them can, as long as all
-- three survive. All three are the LINKED PAGES' own names (L["Buff Bar"] etc), so
-- translating a page name translates its links with it.
-- ⚠ Opens "BUFF filters", not "Filters" — the page is buffs-only, and a bare
-- "Filters" implied it covered debuffs too. Krathe's call, 2026-08-10.
--
-- ⚠ FOUR %s, all page LINKS, in reading order: Buff Bar, Defensive Icon, Aura
-- Designer, Debuff Bar.
--
-- ⚠ DEBUFFS ARE FILTERS — Blizzard's, which is exactly why they cannot be edited.
-- An earlier draft of this said "debuffs are not filters", which is wrong and reads
-- as though the debuff bar were unfiltered. What is true is that we do not AUTHOR
-- those filters, so they are picked rather than designed, and picked on their own
-- page. Krathe's correction, 2026-08-10.
--
-- Carries the DEFINITION in the em-dash appositive. The predecessor was this same
-- sentence without it ("This page designs BUFF filters."), which names the activity
-- to someone who does not yet know what the noun is -- the reader has to already
-- understand "filter" for that to land. "lists of the buffs you want to see" is the
-- beat that was missing; the rest is unchanged. Krathe's call, 2026-08-10.
--
-- ⚠ SIX %s and they are two different kinds -- 1 and 5 are coloured emphasis (the
-- buff/debuff category colours), 2, 3, 4 and 6 are page links. Order is fixed:
-- Buff Filters, Buff Bar, Defensive Icon, Aura Designer, Debuff Filters, Debuff Bar.
-- The call site at FilterRegistry/UI/Options.lua documents which is which.
--
-- ⚠ Translators: %1 and %5 arrive as noun PHRASES already coloured, and they are the
-- literal names of the groups on the Buff Bar / Debuff Bar pages -- keep them as the
-- subject of their clauses. Do not add an article inside a %s.
--
-- ⚠ "or in %s", NOT "or in an %s group". The banner lists three DESTINATIONS and the
-- other two are bare page names -- wrapping the third in "an ... group" made it the
-- odd one out and described the Aura Designer's internals in a sentence that is only
-- telling you where to go. ("from scratch" went at the same time: "build your own"
-- already says it.) Krathe, 2026-08-10.
L["This page designs %s — lists of the buffs you want to see. Change what is in our built-in ones, or build your own. Then pick the ones you want on the %s, the %s, or in %s. %s are Blizzard's — they can't be edited, and you pick those on the %s page."] = true
-- The Debuffs tab's banner — one string covering the whole tab, because the tab has
-- exactly one selectable row (the Blacklist; the categories are switches, not
-- selections). So it says both what the debuff filters are, and how the one editable
-- thing works, including the unselect-to-hide polarity nobody can guess.

-- Buffs / Debuffs pages: the ordering + duration box that moved off Aura Filters.
L["Order & Limits"] = true

-- Status line + its hover tooltip. Three different scopes, which is why the line
-- stays short and the explanation lives on hover: which filters are SELECTED is per
-- MODE, a built-in
-- filter's spells are per PROFILE (both modes), custom filter spells are per
-- ACCOUNT (every profile). Mistaking one for another is what makes filters look
-- broken after a Party/Raid switch.
L["Where this applies"] = true
-- ⚠ No "use Copy or Sync above" any more: this page's Copy/Sync/Reset owns nothing,
-- because selection is not stored here. The Copy and Sync that matter now live on
-- the display pages, so pointing at this page's buttons would send the reader to
-- controls that cannot do it.
L["Which filters a display uses is per mode, so Party and Raid keep separate choices. What a filter CONTAINS is not per mode: editing its spells changes both."] = true
L["Which filters a display uses is per mode, so Party and Raid keep separate choices. A custom filter's spells are shared by every profile on the account."] = true


-- Important Debuffs (Debuffs page). Boss/role and priority debuffs already render
-- as their own aura groups and already lead the row; these style them so they also
-- LOOK different without moving to a separate placement.
L["Makes boss, role and priority debuffs stand out in the normal debuff row."] = true
L["Highlight Important Debuffs"] = true
L["Boss, role and priority debuffs already sort to the front of the row. This also makes them larger and marks them, so they read at a glance without needing their own placement."] = true
L["Size Step"] = true
L["How much larger an important debuff renders. 1.00 keeps it the same size as the rest of the row."] = true
L["Show Corner Marker"] = true
L["A small marker on the corner of the icon. It survives being shrunk better than a colour change, and it does not compete with the dispel border."] = true
L["Marker Size"] = true
L["Marker Corner"] = true
L["Marker Offset X"] = true
L["Marker Offset Y"] = true
L["Marker Color"] = true
L["Marker Symbol Color"] = true

-- Changed-settings ledger (Profiles > Changed Settings). Alphabetical within the
-- block. ⚠ "Off" is NOT here -- it already exists above and the ledger reuses it;
-- "On" had no entry, which is why only half the pair is new.
L["%d settings differ from defaults"] = true
L["Building the list of settings..."] = true
L["Changed Settings"] = true
L["Copy as Text"] = true
L["Everything is at its defaults."] = true
L["Not everything is listed: a few controls and ordered lists are not tracked here."] = true
L["On"] = true
L["Showing %s settings in the current profile. Click a row to jump to the setting."] = true
L["Showing the settings on the Global tab: account-wide ones, and those shared by Party and Raid. Click a row to jump to the setting."] = true
L["This list can't be built during combat."] = true

-- The yellow "changed from default" dot beside a setting's name: its hover
-- tooltip and hold-to-reset hint. Alphabetical within the block. "On", "Off"
-- and "None" are reused from above.
L["Changed from default"] = true
-- Settings page group headers (the card groups).
L["Frames"] = true
L["Interface"] = true
L["Unit Colors"] = true
L["Aura Colors"] = true
L["Range"] = true
L["Unit State"] = true
L["Group Roles"] = true
L["Markers"] = true
L["Targeting"] = true
L["Threat"] = true
L["Changed in this section"] = true
L["Interrupted Visual"] = true
L["%d changed from default"] = true
L["%d set by this auto layout"] = true
L["%d set by the active auto layout"] = true
L["This page has settings the layout changes."] = true
L["A page in this category has settings the layout changes."] = true
L["Layout: %s"] = true
L["This layout moves the frames."] = true
L["This layout changes the order. Use the reset button to go back to your global order."] = true
L["Use the reset button to go back to your global value."] = true
L["Set for this pinned set"] = true
L["Global: %s"] = true
L["This layout: %s"] = true
L["Set by this auto layout"] = true
L["Set by the active auto layout"] = true
L["Click and hold to reset to your global value"] = true
L["Click and hold to reset to the default"] = true
L["To change this, edit the layout in Auto Layouts."] = true
L["Current: %s"] = true
L["Default: %s"] = true

-- Runtime user-visible strings that were hardcoded to English (2026-08-03 pass).
-- These are seen in normal play, not in the settings panel.
-- Resurrection icon tooltip (Frames/StatusIcons.lua):
L["Resurrection Incoming"] = true
L["Resurrection Pending"] = true
L["A resurrection is being cast on this player."] = true
L["Waiting for this player to accept the resurrection."] = true
-- Targeted List bar, shown on a live interrupt (Features/TargetedSpells.lua):
L["Interrupted: %s"] = true
-- Minimap / DataBroker tooltip (Core.lua):
-- ⚠ The action halves are NOT declared here: the tooltip reuses the existing
-- L["Open Settings"] and L["Toggle Solo Mode"]. Sentence-case twins of both were added
-- here and have been removed -- two keys for one string is a translation trap, since a
-- locale can fill one and silently miss the other. Only the colon-suffixed labels below
-- are unique to this tooltip.
L["Left-Click:"] = true
L["Right-Click:"] = true

-- Power Infusion Helper — its OWN page as of 2026-09-08 (Auras > Power Infusion Helper,
-- priest only). It used to be a block inside the Aura Designer whose card flipped between
-- "Add the helper" and "Remove the helper"; it is an enable tick now, so those two strings
-- and the removal caption that went with them are gone rather than left for translators to
-- work on text nobody will ever see.
--
-- The page's NAV ENTRY. Title case, because nav labels are title case everywhere in this
-- addon — and a separate string rather than a case transform of anything, since in a locale
-- where case is not a presentation choice a transform is wrong in both places.
L["Power Infusion Helper"] = true
-- ⚠ ONE VERB APART FROM THE DESIGNER'S OWN "Enable Aura Designer", on purpose: two features
-- that turn on the same way should read the same way.
L["Enable Power Infusion Helper"] = true
-- The pool tab's tooltip, beside My Buffs / Debuffs / Any Buff. Three lines like its
-- neighbours: what the pool is for, how you work it, and the spec-scope fact they all state.
L["Who is worth casting Power Infusion on, and how that shows on the frame."] = true
L["Set up its Triggers, then add effects the same way as any other pool."] = true
-- The sentence under the tick — the only place the feature explains itself, and it stays on
-- screen while the tick is OFF, which is exactly when someone needs to read it.
L["Shows who is worth infusing, and goes dark while your Power Infusion is on cooldown."] = true
-- ⚠ The helper's surface menu reuses the addon's existing L["Square"] and the frame-level
-- labels; it needs no names of its own. It briefly had a "Power Infusion icon" string when
-- Icon was the surviving placed surface -- that was reversed the same afternoon (the helper
-- highlights that someone popped a cooldown; it does not track WHICH one, so a per-buff
-- icon promised detail the feature never delivers) and the string went with it.
-- ★★ THE PANEL'S TWO HALVES, in the order the feature is reasoned about: decide what COUNTS
-- as worth infusing, then decide how it gets SHOWN. "What to Show" was the old heading for
-- the second half and led the panel -- the answer before the question -- which is why it read
-- as a pile of settings. Retired 2026-09-08 along with "Never Show On", whose two role ticks
-- are inside Triggers now.
-- ⚠ "Triggers" is this panel's own heading and needs no qualifier: the page it lives on is
-- already named Power Infusion Helper. L["Indicators"] is the addon's existing key, reused.
L["Triggers"] = true
-- ★ The Effects tab's add row, and the per-effect remove beside each one. A signal can hold
-- several surfaces now (border AND health bar AND a square), so both of these repeat.
-- ⚠ "Remove %s" TAKES THE SURFACE'S OWN NAME -- "Remove Border", "Remove Health Bar" -- and
-- that is not decoration: with several effects listed, a bare "Remove" would sit beside three
-- rows looking identical and the user could not tell which one it acted on.
-- ☠ THE HELPER'S PRIVATE EFFECTS TAB IS GONE (2026-09-09) AND SEVEN KEYS WENT WITH IT:
-- its own "ADD AN EFFECT" heading, the two route cards that asked WHICH SIGNAL, their
-- descriptions, its empty-state line, and the surface dropdown's swap label. The Effects
-- tab is the DESIGNER'S now -- same heading, same tiles, same effect cards -- and there is
-- no signal to choose: everything added is "worth infusing".
-- Clash warnings. Shown only on the three surfaces that take a single winner, and each names
-- the remedy that already exists rather than describing the problem.
-- The offender is NAMED: "something else colours the border" sends someone hunting through
-- their own effects list, where a name turns the warning into an instruction. %s is that name,
-- or the "%s and %d more" form when several contend.
-- The second %s is L["Give this aura its own border"] -- the checkbox's own label key rides
-- as a placeholder so a translator renders it once and the sentence can never drift from the
-- control it points at.
L["%s already colours the border. Only one can show — tick '%s' on one of them, or move this signal somewhere else."] = true
L["%s already colours this text. Only one can show — raise this signal's priority, or move it somewhere else."] = true
L["%s and %d more"] = true
L["Another effect"] = true
-- Shared settings. These live on the helper, not on each effect: they are statements about
-- who you would infuse, and there is only one answer per player. They sit on the Triggers TAB
-- -- excluding a role is a statement about what counts, not about how it is drawn -- so the
-- old "Never Show On" heading went with the regroup.
-- ⚠ THE BOX IS "Roles" AND THE TAB IS "Triggers" (Krathe, 2026-09-09). It was Triggers for
-- both, so the tab opened with a box repeating its own name -- which says nothing, while the
-- thing it could have said (this box is the ROLE filter) went unsaid.
L["Roles"] = true
L["Groups without assigned roles show everyone."] = true
-- ★★ THE NAMED-PLAYER ALLOWLIST. "In guild groups it would be useful to only have the PI
-- alert for the DPS you know who should be getting PI instead of every DPS in the raid who
-- uses a CD" (Krathe, 2026-09-10).
-- ☠ THE NOTE IS LOAD-BEARING, NOT DECORATION. Every other control on this tab narrows by being
-- ticked ON; this one narrows by having anything in it AT ALL -- so an empty picker looks like
-- a filter that has been switched off when it means the exact opposite. One sentence is the
-- difference between a default and an apparent fault.
L["Players"] = true
-- ★★ THE COOLDOWN-ICON GROUP'S OWN SOURCES. Krathe, 2026-09-10: "we should let people
-- toggle cooldowns and the sub filters on/off so they can pick from any of the 4... it might
-- be the case they want to trigger from a trinket but only show a CD etc." Triggers answers
-- WHEN the helper fires; this answers WHAT the row of icons then shows.
-- ⚠ THE FOOTER IS A STATE READOUT, NOT A CAPTION. Four ticks matching the Triggers tab look
-- identical whether they are INHERITING it or were set by hand to the same thing, and the
-- difference is whether a later change over there still reaches this group. So one line says
-- which, and the button is the way back to following.
-- L["Show"], L["Trinkets"], L["Potions"], L["Racials"] and L["Class Cooldowns"] are reused.
L["SHOW"] = true
L["Class Cooldowns"] = true
L["Following the Triggers tab. Changing one of these stops that."] = true
L["Follow Triggers"] = true
-- ★★ THE ALLOWLIST'S OWN SWITCH (2026-09-11), and the note shrank to make room for it.
-- ⚠ RETIRED: L["Empty means everyone. Add players here to watch only them."]. Its first
-- sentence described a rule that has moved into the tick's tooltip, where it belongs now that
-- emptiness is no longer what decides anything.
-- ⚠ "ONLY WATCH THESE PLAYERS" reads correctly in both positions -- ticked it is the rule,
-- unticked it is the rule you are not using -- which a label like "Use player list" does not:
-- that one names a mechanism and leaves the reader to work out its effect.
L["Add players here to watch only them."] = true
L["Only watch these players"] = true
-- ⚠ OFF FIRST, because off is the state this switch was asked for: Krathe, 2026-09-11, wants
-- to keep a raid team written down and stop applying it on a pug night. The promise that the
-- list survives is the whole point, so it is the sentence that leads.
-- ⚠ THE EMPTY-LIST RULE SITS ON THE ON LINE, which is the only state it can apply in.
L["Off: the helper watches everyone. Your list is kept for next time."] = true
L["On: only the players listed below. An empty list still means everyone."] = true
-- The compact picker's row button, which toggles. Both states are spelled out because the
-- glyph alone (a chevron, or a tick) says which state you are IN and not what a click does.
L["Click to watch this player."] = true
L["Click-cast bindings for every frame."] = true
L["Click to stop watching this player."] = true
-- ⚠ ASKED POSITIVELY, like every other tick on the panel. It was "Hide the helper while your
-- Power Infusion is on cooldown" -- the one control in a box of enables that turned a
-- SUPPRESSION on, which made the box read inconsistently. The stored value is unchanged and
-- still defaults to gating, so this ships UNTICKED and nobody's saved choice changed meaning.
-- ⚠ ...AND THEN SHORTENED. It spelled the whole rule out on the row and wrapped doing it;
-- the rule moved to the tooltip below. What the LABEL has to carry is WHICH cooldown is meant
-- -- this box is otherwise full of other people's -- so it names the spell outright, where
-- "Show while on cooldown" would have read as the tracked one. Krathe's wording, verbatim,
-- capital C included: a label he typed is a label he can find again.
L["Show when Power Infusion is on Cooldown"] = true
-- ⚠ "EFFECTS", NOT "MARKERS". This panel's own word is the one the Effects tab and ACTIVE
-- INDICATORS use; "marker" belongs to the raid target icon and the dispel corner mark, which
-- are other features. Krathe, 2026-09-10: "markers? it should be effects and the wording
-- itself is not very clear on the tooltip rethink it."
-- ⚠ ONE LINE PER STATE, each a plain sentence, off first because off is the default. What
-- these replace stated a consequence of the rule ("so you are never pointed at someone you
-- cannot infuse") before finishing the rule itself.
-- ⚠ The label says "on Cooldown", so these say "off cooldown" / "on cooldown" back rather
-- than reaching for "ready" -- one idea, one word for it.
L["Off: the helper's effects only appear while your Power Infusion is off cooldown."] = true
L["On: they appear even while it is on cooldown."] = true
-- ★ SHOW IN COMBAT ONLY, beside the cooldown gate and independent of it: both conditions
-- have to pass, and the tooltip says so rather than leaving the reader to work out how two
-- conditions on one feature combine. Off first, as above, because off is the default.
L["Off: the helper works wherever you are."] = true
L["On: nothing shows until you are in combat. Independent of the cooldown setting above -- both have to pass."] = true
-- Only watch. Classes rather than specs because the spell data records a class and nothing
-- finer; the row links out to the editor that does go spell by spell, so the limit is not
-- a dead end.
-- ★ THE BASELINE BOX: the class ticks, the note, and the button that edits the list they
-- narrow. Its count rides the header because the source has no row of its own.
L["Classes and Cooldowns"] = true
-- ⚠ A BUTTON, NOT A PENCIL. The pencils sit on the Additional Filters ROWS, beside the
-- tick that includes each source; this box has no source row -- the class ticks are the
-- control -- so a full-width button reads as belonging to the box rather than to whichever
-- row it happened to be nearest. Krathe, 2026-09-10.
L["Edit Cooldowns"] = true
L["Classes"] = true
L["Untick a class to stop watching its cooldowns."] = true
-- Sound. The helper owns this entry outright: the generic effects list refuses to show sound
-- on a filter-owned record, so it offers no row and no delete button for it either.
-- ⚠ THE TICK IS LABELLED "Enable" AND EXPLAINS ITSELF IN A TOOLTIP. Its label was the whole
-- sentence below, under a box already captioned Sound Alert -- the feature stated twice, and
-- wrapping to two lines to do it. Krathe: "too verbose, make it Enable with a tooltip
-- explaining what it does in better english." L["Enable"] and L["Sound Alert"] already exist.
L["Plays your chosen sound when a group member's cooldown makes them worth infusing."] = true
L["Only plays while the helper is showing."] = true
-- Show When Missing's greyed-out reason on a helper effect (Indicators.lua GateSWM): the
-- missing-mode render path is the one place the helper's cooldown gate cannot reach.
L["Not available on a Power Infusion Helper signal."] = true
-- ★ THE FOUR TRIGGER SOURCES, one row each with its count and a link to its own list.
-- ⚠ THE ROWS REPLACED A SINGLE BUTTON AND A NOTE explaining that three of the four were
-- not really editable -- Krathe: "the note below the link to edit the cooldown list is
-- silly, the additional filters can also be edited, this really is an unclear mess." They
-- ARE editable now (pihAmplifierIDs honours each preset's ticks and the copy is re-taken
-- on every visit), so each row simply offers the way in and the panel says nothing.
-- ⚠ THE FOURTH SOURCE IS NOT HERE. Class cooldowns live in the "Classes and Cooldowns"
-- box with the ticks that narrow them and the button that edits them -- that box is the
-- baseline, and these three are what you add to it.
-- ⚠ The counts are appended to these labels at render time and need no translating.
L["Additional Filters"] = true
L["Edit this list"] = true
L["Open it in the Filter Designer."] = true
-- The three sources in Additional Filters. Each tick puts that source's spells into the ONE
-- list the helper matches on, so ticking Trinkets makes a trinket proc fire whatever effects
-- have been added on the Effects tab.
-- ⚠ L["Cooldowns"] WENT WITH ITS ROW. The fourth source has no tick of its own any more --
-- the class ticks are its control, so it is named by the "Classes and Cooldowns" header
-- instead. See P.PIH_CooldownCounts for why a tick there was redundant AND harmful.
L["Trinkets"] = true
L["Potions"] = true
-- The helper's add block, which stands where the designer's three scope cards stand on every
-- other pool: there is no spell to choose here (the cooldown list IS the spell), so the tile
-- grid is the whole flow.
-- ⚠ THE ICON TILE NEEDS ITS OWN DESCRIPTION. The shared one reads "The spell's own artwork",
-- which is true in the designer and false here. Its key is gone: the answer stopped being
-- "pinned to Power Infusion" the moment the tile grew a second step, and it is now the
-- three-way description a few lines down.
-- ★ THE HELPER'S ADD GRID. Two steps for the icon -- which KIND of indicator, then which
-- ICON -- because the three icon answers are as different from each other as an icon is from
-- a square, and every other choice on that grid is made by looking at a thumbnail.
-- ★★ THREE ANSWERS BEHIND ONE TILE, on two axes: HOW MANY (one effect, or one per
-- cooldown they have up) and WHAT PICTURE (always Power Infusion, or the buff they used).
-- "Cooldown Icons" is the GROUP and used to stand on the main grid beside Border and Square,
-- which put a container among a row of effects -- see pihBuildAddTiles for why that mismatch
-- is what made it confusing rather than merely untidy.
L["Which icon?"] = true
L["Power Infusion"] = true
L["The same picture on everyone worth infusing."] = true
L["Their cooldown"] = true
L["The buff they actually used — one of them, if several are up at once."] = true
L["Power Infusion, their cooldown, or one per cooldown they have up."] = true
L["Cooldown Icons"] = true
L["One icon per cooldown they have up, each showing its own."] = true
-- ⚠ THE SECOND LINE OF A GREYED TILE'S TOOLTIP, and it has to say where the thing WENT --
-- these tiles are greyed rather than removed precisely because a tile that vanished when you
-- clicked it told nobody anything.
-- ⚠ ONE MESSAGE FOR ALL THREE. The two single-icon tiles briefly shared a different one
-- ("the card below switches which picture it shows") because adding either spent both; they
-- are two independent effects now -- Krathe asked for the pair -- so each greys on its own and
-- the honest instruction is the same as the group's: remove it from the list below.
L["Already added. Remove it from the list below to change it."] = true
-- The cooldown-icon group's collapsed summary, in place of the filter count every other group
-- shows. Its list is the cooldown list, which the Triggers tab owns -- so trinkets, potions
-- and racials reach it automatically as they are ticked there, with no second control here
-- that could disagree. The number is the list's own enabled total, so it moves when they do.
L["%d spells, from your Triggers"] = true
L["%d texture files couldn't be found, so a stock texture is shown instead. Reinstall or re-enable the addon that provides them."] = true
-- ⚠ AND THE PLAIN COUNT, for a group that has been given its own SHOW set. Saying "from your
-- Triggers" on a group that no longer follows them would be the header contradicting the block
-- directly beneath it, which says it has stopped following.
-- ★ THE ICON'S TWO CHOICES on the Power Infusion Helper's pool. The picture is pinned to
-- Power Infusion by default -- "infuse this player" -- and can be swapped for the buff they
-- actually used. The caveat in the first tooltip is real and not a hedge: a placed icon
-- renders ONE slot, so with a cooldown and a trinket up together the engine's pick is not
-- ours to make. The second tick is the answer to that, and names the case it is for.
L["Show the triggering cooldown's icon"] = true
L["Off: the Power Infusion icon, on everyone worth infusing. On: the buff they actually used — one of them, if several are up at once."] = true
-- ★★ THE ICON'S FOUR SOURCES, matching the Cooldown Icons group's SHOW block. These replace
-- one tick ("Ignore trinkets, potions and racials") that muted all three amplifiers at once:
-- same mechanism, per source. Krathe, 2026-09-10: "yes build the icon block the same".
-- ⚠ SUBTRACTIVE, AND THE FOOTER SAYS SO. A placed effect is keyed by ONE filter reference,
-- so it can show less than Triggers watches and never more -- showing more needs a filter of
-- its own, which is what the group is for. A source Triggers has off is GREYED rather than
-- hidden, with its own reason, or the two cards would disagree about how many sources exist.
-- L["Class Cooldowns"], L["Trinkets"], L["Potions"] and L["Racials"] are reused.
L["This icon only. It can show less than the Triggers tab watches, never more."] = true
L["Switch this on under Triggers first — the helper is not watching it."] = true
L["Every indicator is already in use. Remove one below to add it again."] = true
-- The stub page behind the nav row, reached by the settings SEARCH rather than by clicking
-- the row -- which links straight to the designer's Power Infusion Helper tab.
-- Shown under a signal that has no colour and no icons -- a state the panel can reach and
-- could not previously explain. Names both remedies; the second form is for a signal with no
-- icons row of its own, where the menu is the only door.
-- Row labels, so a signal names itself in the effects list rather than reading as its
-- spell list. Resolved at render from the mark; never stored.
-- ⚠ THE FIRST ONE NAMES THE FEATURE, NOT THE TRIGGER. It was "PI Helper — Big cooldown",
-- which is what fires the effect rather than what the effect IS -- the same words on every
-- row, where the row's own identity should be. The effect's TYPE is already on the row as a
-- coloured badge (Icon, Border, Square), so the text does not repeat it.
L["PI Helper"] = true
-- ⚠ THE TWO ICONS ARE NAMED; NOTHING ELSE IS. Every other helper effect is unique on the
-- signal, so its type BADGE distinguishes it and a suffix would print the same word twice on
-- one row. The two icons differ only in their artwork and the badge says "Icon" for both --
-- so since the pair became addable at once, two rows in ACTIVE INDICATORS read identically.
-- Krathe, 2026-09-10: "a placed PI icon should show as PI Helper - PI Icon / Icon / Icons,
-- right now only the last actually shows." ("Icons" is the GROUP, whose name is stored data.)
L["PI Helper — PI Icon"] = true
L["PI Helper — Icon"] = true
L["PI Helper — Already has active Power Infusion"] = true
-- WoW Forever support (2026-09-26): the empty spell database, missing-buff icons being
-- off there, and profiles moving between retail and Forever (Core\FlavorCorrection.lua).
L["%d spell IDs that don't exist on WoW Forever were left out of the import."] = true
L["Aura Designer settings in this import came from a different version of the game and were reset, because spell IDs differ between versions."] = true
L["No built-in spell list on WoW Forever yet. Create a custom filter, then add spells by ID."] = true
L["Profiles From Another Game Version"] = true
L["Some of your profiles came from retail. Their Aura Designer setup has been put aside because spell IDs differ on WoW Forever, and comes back if you use them on retail again.\n\nWoW Forever has no built-in spell list yet: create a custom filter in the Filter Designer and add spells by ID."] = true
L["Some of your profiles came from WoW Forever. Their Aura Designer setup has been put aside because spell IDs differ on retail, and comes back if you use them on WoW Forever again."] = true
-- Settings card summaries: the short words a shut card prints in its corner.
-- "%s only" and "%s hidden" take one or more frame names ("Party", "Party · Raid").
L["%s only"] = true
L["%s hidden"] = true
L["%s shown"] = true
L["%d custom"] = true
L["Sized as %s"] = true
L["All Addons"] = true
L["All Content"] = true
L["All Spells"] = true
L["Auto"] = true
L["Login Message"] = true
L["Pixel-Perfect"] = true
L["Player"] = true
L["Shown"] = true
L["Side Menu"] = true
L["Updates"] = true

-- Texture layers (DandersFrames_Options/GUI/TextureLayerControls.lua)
L["Advanced: stack up to two more textures on this bar. Unticking restores the plain bar and keeps these settings."] = true
L["Auto (texture's own)"] = true
L["Bevel"] = true
L["Both Directions"] = true
L["Changed from preset"] = true
L["Click and hold to reset to the preset"] = true
L["Diagonal Pattern + Gloss"] = true
L["Diagonal Pattern"] = true
L["Dots Pattern"] = true
L["Fills in the layers below with a ready-made look, which you can then adjust. It does not change the bar's own texture or colour."] = true
L["Fit to Bar"] = true
L["FIX"] = true
L["Gloss"] = true
L["Grid Pattern"] = true
L["How big one repeat of the texture is drawn. Auto uses the texture's own preset size; Fit to Bar makes one repeat as thick as the bar; Custom sets it in pixels."] = true
L["How the texture repeats. Auto uses the texture's own setting (DandersFrames' patterned textures repeat, everything else stretches); Off stretches it to fit; the others repeat it in those directions."] = true
L["Layer 2: Pattern"] = true
L["Layer 3: Shading"] = true
L["Leans the texture's stripes the other way."] = true
L["Mirror"] = true
L["Multiply (MOD)"] = true
L["Off (Stretch)"] = true
L["Preset: %s"] = true
L["Presets"] = true
L["Preview"] = true
L["Show All Textures"] = true
L["Texture Layers"] = true
L["The list starts with only the textures made for this layer. Tick to choose from every bar texture you have, including other addons'."] = true
L["Tile Size"] = true
L["Tile"] = true
L["Tube"] = true
-- Profiles rail item: Manage (rename), Spec & Character, Click Casting and the
-- Import / Export paste box that routes every string type.
L["Click casting is not available."] = true
L["Click-Cast Profile"] = true
L["Click-cast profiles are managed on the Profiles page."] = true
L["Click-cast profiles are saved per class and switch with your talent loadout. They are separate from the profiles on the Manage page."] = true
L["Everything on this page is saved for this character only."] = true
L["Exports your active click-cast profile: %s"] = true
L["Filter imported: %s. Find it in the Filter Designer."] = true
L["Filter: %s"] = true
L["Other characters using this profile switch to Default at their next login."] = true
L["Parse a string first."] = true
L["Paste a string first."] = true
L["Paste any DandersFrames string: a profile, a click-cast profile or a filter."] = true
L["Pick a filter first."] = true
L["Profile"] = true
L["Profiles include both Party and Raid settings. Use the 'Export for' and 'Import for' checkboxes to choose which mode's settings are included."] = true
L["Rename Current Profile"] = true
L["Renamed profile '%s' to '%s'."] = true
L["Setup wizard strings are no longer supported."] = true
L["Spec & Character"] = true
L["That doesn't look like a DandersFrames string."] = true
L["That filter can't be exported."] = true
L["The Default profile can't be renamed."] = true
L["This character uses the profile: %s"] = true
-- Unit frames: Visibility page, preview
L["Have a Hostile Target"] = true
L["Have a Target"] = true
L["Hide When"] = true
L["In a Group"] = true
L["In a Pet Battle"] = true
L["In a Vehicle"] = true
L["In an Instance"] = true
L["In Combat"] = true
L["Mounted"] = true
L["Out of Combat"] = true
L["Show When"] = true
L["Skyriding"] = true
L["Solo"] = true
L["Untick Always to choose conditions. Any ticked condition shows the frame."] = true
-- Modules page: a module's Reset button and its warning (GUI/Pages/ModulesPage.lua,
-- the resets in GUI/ModuleRegistry.lua, Core/Profile.lua and ClickCasting/Profiles.lua).
L["%s reset to defaults in profile %s."] = true
L["All bindings, custom macros and saved consumables in the profile, and its options"] = true
L["All party and raid frame settings, including positions, pinned frames, auto layouts and synced sections"] = true
L["Finish editing the auto layout first."] = true
L["Not reset: %s"] = true
L["Only the current click-casting profile, %s, is reset. Your other click-casting profiles are untouched."] = true
L["Only the current profile, %s, is reset. Your other profiles are untouched."] = true
L["Reset %s?"] = true
L["The Party and Raid Aura Designer and Text Designer setups"] = true
L["These go back to their defaults:"] = true
L["This cannot be undone."] = true
L["To keep a copy, export it first: %s > %s."] = true
L["whether click-casting is on, and the settings every click-casting profile shares"] = true
L["whether Party and Raid are on, settings on the Global page, and designer presets saved under other names"] = true
-- Unit frames: the Modules page's Reset (DandersFrames_Options/UnitFrames/Pages.lua, UFO.Reset).
L["All unit frame settings and positions, including the Unit Frames Settings page"] = true
L["Linked frames, back to just the default Player and Target link"] = true
L["The Unit Frames and Unit Frames (Small) text templates are rebuilt, so edits to them are lost"] = true
L["whether Unit Frames is on, and text templates under other names"] = true
-- Unit frames: the units test mode and its panel (DandersFrames_Options/UnitFrames/TestMode.lua).
L["Elite"] = true
L["Fixed Health"] = true
L["Raid Target Icon"] = true
L["toggle the unit frames test mode panel"] = true
L["Unit Frames is not loaded."] = true
-- Unit frames: the Resting icon's glow (DandersFrames_Options/UnitFrames/Pages.lua).
L["Draw the glow around the portrait too when it sits beside the frame."] = true
L["Include Portrait"] = true
L["Show a soft gold glow around the outside of the frame."] = true
-- Missing Buffs: the WoW Forever class buffs card (DandersFrames_Options/GUI/Pages/Indicators.lua).
L["Class Buffs (WoW Forever)"] = true
L["Also checked with auto-detect on, for the buffs your class can cast."] = true
L["Divine Spirit (Priest)"] = true
L["Thorns (Druid)"] = true
L["Thorns on Tanks Only"] = true
L["Blessing of Salvation (Paladin)"] = true
L["Never checked on tanks. Off by default: on some game versions Salvation replaces your other blessing on that player."] = true
L["Paladin Blessing"] = true
L["Tank Blessing"] = true
L["Healer Blessing"] = true
L["DPS Blessing"] = true
L["Blessing of Might"] = true
L["Blessing of Wisdom"] = true
L["Blessing of Kings"] = true
L["A paladin is reminded about their own blessing, so several paladins each cover everyone. If you don't know the chosen blessing, Kings is used."] = true
-- WoW Forever Pet Happiness (DandersFrames/Features/PetHappiness.lua, the unit frames pet page).
-- The tooltip lines are fallbacks for Blizzard's own global strings; L["Content"], L["Both"] and L["Off"] are reused.
L["A happy pet keeps its normal colors."] = true
L["A small arrow on the face's corner while your pet is losing (or gaining) loyalty."] = true
L["Color by Pet Happiness"] = true
L["Diet"] = true
L["Diet: %s"] = true
L["Fish"] = true
L["Gaining loyalty"] = true
L["Happiness"] = true
L["Happiness (Color)"] = true
L["Happy"] = true
L["Hide While Happy"] = true
L["Hover the face to see your pet's damage, loyalty, diet, training points and experience."] = true
L["Losing loyalty"] = true
L["Losing Only"] = true
L["Loyalty Arrow"] = true
L["Loyalty Level"] = true
L["Loyalty Level %d"] = true
L["Loyalty Trend"] = true
L["Meat"] = true
L["Only When Not Happy"] = true
L["Outside Bottom"] = true
L["Outside Left"] = true
L["Outside Right"] = true
L["Outside Top"] = true
L["Pet Damage %"] = true
L["Pet Happiness"] = true
L["Pet is doing %d%% damage"] = true
L["Pet XP"] = true
L["Pet XP %"] = true
L["Set the Pet Happiness colors on the %s."] = true
L["Show the face only when your pet is content or unhappy. Test mode always shows it."] = true
L["Show Tooltip"] = true
L["Show whether your hunter pet is happy, content or unhappy, beside the pet frame."] = true
L["The colors your hunter pet's frame takes when it is happy, content or unhappy, wherever Color by Pet Happiness is on."] = true
L["To color the health bar too, pick Pet Happiness as its color."] = true
L["Training Points"] = true
L["Training Points: %d"] = true
L["Unhappy"] = true
L["XP: %s / %s"] = true

-- Click-casting frame scopes (Binding Editor)
L["%s are turned off on the Modules page."] = true
L["%s is hidden by its Frame Source."] = true
L["%s uses Blizzard's frame, so Other Frames covers it."] = true
L["Blizzard's frames (player, target, focus, pet, boss, arena), other addons' unit frames, and nameplates."] = true
L["The DandersFrames unit frames: player, target, focus, pet, boss and the rest."] = true
L["Your party and raid frames, including pinned, arena and group pet frames."] = true

-- Frame Fade at 0%, Health Fade's reveal, the unhappy-pet reveal (Fading page) and the
-- unit frames' Resting visibility condition. L["Party"] and L["Raid"] are reused.
L["At 0% the frame is invisible but can still be clicked, hovered and click-cast."] = true
L["Below the threshold the frame ignores Frame Fade and shows at full opacity, or at your In Combat Frame Fade with Separate Combat Fade on. Use it to hide healthy frames out of combat but still see anyone who is hurt."] = true
L["Resting"] = true
L["Show Below Threshold Through Frame Fade"] = true
L["Show When Pet Is Not Happy"] = true
L["Shows your pet's frame through Frame Fade while it is Content or Unhappy."] = true
L["Without Separate Combat Fade, the frame shows at full opacity instead."] = true
-- Settings search: the note over a page the side menu's filter found nothing on.
L["Nothing on this page matches."] = true
-- Pinned Frames page: note while pinned frames are paused for PvP.
L["Pinned frames are paused in arenas and battlegrounds. Untick Disable in PvP to use them here."] = true
--@end-do-not-package@
