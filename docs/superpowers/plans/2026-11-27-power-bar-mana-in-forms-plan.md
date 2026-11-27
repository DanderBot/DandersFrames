# Power bar: "Match Form / Mana" per spec — plan

Status: PLAN ONLY, awaiting Danders' approval. Nothing edited.
Size: **Medium** (one shared resolver, ~8 call sites, one dropdown on a shared page, defaults/export/locale, tests). No new files.

Ask (Discord): a druid wants mana on the power bar while in Cat/Bear. Danders picked the cheap version: a per-spec dropdown on the power bar, not a second thin mana bar.

---

## 1. Where it applies

**The player's own power bar, on both sides:**
- Unit frames `player` frame (`DandersFrames_UnitFrames`).
- The player's own frame in party/raid (group frames), and pinned frames that show the player.

Why both: the resource bar page is **one shared page**. Group frames build it in `DandersFrames_Options/GUI/Pages/Auras.lua` (Settings card at ~2760); the UF Resource Bar page reuses the same builder and only bolts on its Detached card (`DandersFrames_Options/UnitFrames/Pages.lua:1274-1278`, `UFO.ExtraCards`). A control in the shared Settings card appears on both for free. Both runtime paths also share `DF:UpdatePower` / `DF:GetResourceBarColor`. Building it once covers both, which satisfies the both-sides rule.

**Not other units** (party druid, target, focus). Reasons:
- Blizzard never shows another unit's off-form mana. The secondary-mana bar is player-only. `Blizzard_UnitFrame/Mainline/UnitFrame.lua:524` gates it on `frameType == "Player" and state == "player"`. The only other host is the personal nameplate bar (`Blizzard_NamePlates/Blizzard_ClassNameplateBar_AlternatePower.xml`). Party/raid compact frames show display power only.
- `UnitPower` takes any unit plus a `powerType` (`_Reference/api-extracted/12.1.0.68569/.../unitdocumentation.lua:2610-2625`), so the call won't error. It's also `SecretWhenUnitPowerRestricted`. **Unverified:** I believe the server only sends display power for other players, so `UnitPower("party1", Enum.PowerType.Mana)` on a Cat druid would read stale or 0. I couldn't confirm that from source. A 10-second probe in a group would settle it: `/dump UnitPower("party1", 0), UnitPowerMax("party1", 0)` with a Cat druid in party1.
- The setting is per **spec**, which only means something for the player. Another druid's spec isn't readable through a public API (`DF:GetUnitRole` note, `DandersFrames/Frames/Bars.lua:94-101`).

So the rule is "applies when the unit is the player", tested with `DF.UnitIsUnit(unit, "player")` plus the existing secret guard (same shape as `Frames/Bars.lua:55-63`). That also covers the player's `raidN` frame and a target/focus frame that happens to show yourself.

## 2. Which specs get the choice

DF's bar already follows `UnitPowerType`, so the only useful override is **"always Mana"**. Specs where that changes anything:

| Class | Spec (specID) | Default label | Alt label |
|---|---|---|---|
| Druid | Balance 102, Feral 103, Guardian 104, Restoration 105 | Match Form | Mana |
| Priest | Shadow 258 | Insanity | Mana |
| Shaman | Elemental 262 | Maelstrom | Mana |

Dropped from EllesmereUI's table on purpose:
- **Balance "Astral Power in every form"**: our bar can't show Astral Power in Cat (it isn't the display power). Default plus Mana covers the request.
- **Augmentation Evoker "Ebon Might"**: that's an aura timer, not a power type. DF's bar is already mana for Aug, so there's no choice to offer.
- Mistweaver, Holy/Disc, Resto Shaman and similar are already mana in every state, so there's nothing to choose.

These match Blizzard's own pairs (`Blizzard_UnitFrame/Mainline/AlternatePowerBar.lua:2-14`: Druid LunarPower, Priest Insanity, Shaman Maelstrom → Mana). We add Feral/Guardian/Resto druid because forms change their power too.

Labels (no new power-name strings, same pattern as the Resource Colors list at `Auras.lua:2688-2697`):
- Mana: `_G.MANA or L["Mana"]` (enUS.lua:1674)
- Insanity: `_G.INSANITY or L["Insanity"]` (1610)
- Maelstrom: `_G.MAELSTROM or L["Maelstrom"]` (1671)
- Match Form: **new** `L["Match Form"]`
- Dropdown label: reuse `L["Power Type"]` (2014)
- Tooltip: **new**, one string, e.g. "Saved for your current specialization. Match Form follows your form: Energy in Cat Form, Rage in Bear Form. Mana keeps the bar on mana in every form."

## 3. Storage

- Key: `resourceBarPowerBySpec`, a table `{ [specID] = "MANA" }`. Missing or nil means Match Form. Raw token, never localized.
- Default `resourceBarPowerBySpec = {}` in `DF.PartyDefaults` (`DandersFrames/Config.lua`). RaidDefaults is generated from it (PR #201). UF needs **no** entry in `DandersFrames_UnitFrames/Defaults.lua`: the UF chain falls through to PartyDefaults and deep-copies table defaults into the stored table on first read (`DandersFrames_UnitFrames/Core.lua:161-182`), so the shared default can't be mutated. To verify while building: the group-side migration also deep-copies a table default (it should; other table defaults exist).
- Per mode, like every other `resourceBar*` key. Party, raid and the UF player each hold their own choice. That's consistent but means a druid sets it in up to three places. **Open question A** below.
- Export: add `"resourceBarPowerBySpec"` to the resource bar list in `DandersFrames_Options/Core/ExportCategories.lua` (~225). Numeric spec keys go through LibSerialize fine. Importing on another class is harmless because unknown spec keys are never read.
- WoW Forever key: see §5.

## 4. Runtime

**Today:** the bar reads the display power with no `powerType` argument.
- `DF:UpdatePower`: `DandersFrames/Frames/Update.lua:1165-1207` (power events, `UNIT_DISPLAYPOWER` from `Frames/Headers.lua:8476` for groups and `DandersFrames_UnitFrames/Units.lua:192-196` for UF)
- Full update: `Frames/Update.lua:812-838`
- Resource bar helpers: `Frames/Bars.lua:420-424`, `458-466`
- UF rings: `DandersFrames_UnitFrames/Rings.lua:1168-1170` (preview at 1209)
- Colour: `DF:GetResourceBarColor`, `DandersFrames/Core.lua:2305-2343` (`UnitPowerType` at 2335)
- Text Designer: `LiveSource:GetPowerCurrent / GetPowerPercent / GetPowerDeficit / GetPowerTypeString`, `DandersFrames/TextDesigner/DataSource.lua:331-372`
- Spec change: already coalesced into `DF:UpdateAllFrames` (`Core.lua:8194-8215`, player-only)

**Change: one resolver, every reader asks it.**
```
DF:GetBarPowerType(unit, db) -> powerType (number) or nil, powerToken or nil
```
- nil means "use the display power", today's call with no argument, so nothing changes for anyone who hasn't picked Mana.
- Returns `Enum.PowerType.Mana, "MANA"` only when: the unit is the player (secret-guarded), the player's class/spec is in the §2 table, and `db.resourceBarPowerBySpec[specKey] == "MANA"`.
- Spec key cached and refreshed on the existing spec-change refresh, so the hot path is one table read.

Call sites pass the result straight into the native calls: `UnitPower(unit, pt)`, `UnitPowerMax(unit, pt)`, `UnitPowerPercent(unit, pt, ...)`, `UnitPowerMissing(unit, pt)`. Colour: `GetResourceBarColor` gets the token via its existing `powerTokenOverride` parameter, or resolves it internally. Internal is better, so the ~6 callers can't forget. In CLASS and CUSTOM modes the colour is unchanged; only POWER_TYPE mode turns mana-blue.

Text Designer: the `power` text follows the bar (same resolver), so "45%" means mana when the bar shows mana. `GetPowerTypeString` returns "Mana" too. **Open question B.**

**Secret values:** no new comparisons. We only add an argument to the same native calls and hand the results to `SetMinMaxValues`/`SetValue`/`SetFormattedText` as today. The existing `type(power) ~= "number"` guard stays. The resolver branches only on non-secret data: class, spec, the db, and `UnitIsUnit` with the guard.

**Events:** nothing new. Mana ticks in Cat Form fire `UNIT_POWER_UPDATE`/`UNIT_MAXPOWER` for the player, and neither dispatcher filters on the power-token argument. `UNIT_DISPLAYPOWER` still re-runs (harmless). To check in game: that `UNIT_POWER_UPDATE` really fires for mana regen while the display power is Energy. I expect it does (EllesmereUI relies on it), but it's unverified.

**Visibility:** `DF:ShouldShowResourceBar` (`Frames/Bars.lua:47`) has no "hide when empty" rule, so nothing to change. Class filter and role filter are unaffected.

**UF refresh after spec change:** confirm `DF:UpdateAllFrames` reaches UF frames. If not, add a `UF` refresh call to the same coalesced block.

## 5. WoW Forever (interface 16001)

- Makes sense for **druids only**. Forms exist and mana is the caster resource. There's no Shadow/Elemental resource, and one generic spec per class (`Core.lua:2156`).
- Key: no meaningful spec, so use one fixed key, e.g. `resourceBarPowerBySpec.FOREVER = "MANA"`. It's a string key, so it can't collide with retail spec IDs (EllesmereUI does the same with `foreverDruid`). Gate on `DF.IS_FOREVER`.
- Labels: Match Form / Mana.
- `UnitPower("player", 0)` in Cat Form works on classic-era clients (EllesmereUI's ForeverDruidMana reads it). Unverified on our Forever install; one `/dump` in Cat Form confirms it.

## 6. UI

- In the shared resource bar **Settings** card (`BuildResourceSettingsGroup`, `Auras.lua` ~2760), after the enable and role options.
- `GUI:CreateDropdown(parent, L["Power Type"], options, nil, nil, changed, customGet, customSet)`. Custom get/set is the existing pattern (`Frames.lua:1536-1560`). It reads and writes `db.resourceBarPowerBySpec[currentSpecKey]`, and writing "match" stores **nil** so the table stays sparse.
- Options built per class/spec at draw time: `{ MATCH = <default label>, MANA = _G.MANA or L["Mana"], _order = {...} }`.
- `hideOn` when the player's current spec isn't in §2, so non-casters never see it. The existing page gate greys it when the bar is off.
- Refresh on `PLAYER_SPECIALIZATION_CHANGED` while the page is open (re-run `refreshStates` so the value and visibility follow the new spec), or accept a stale value until the page is reopened. I lean towards wiring it.
- Locale: `L["Match Form"]` and the tooltip go in the enUS `--@do-not-package@` block, alphabetical. **enUS re-import on CurseForge is owed afterwards** (the 2026-08-17 rule).
- Search: regenerate the prebuilt search index before release (memory: `project_search_prebuilt_index`).

## 7. Tests, changelog, risks

**Tests** (`Tools/mover-tests/`, run via `run.py`):
- New `test_power_bar_mana_override.lua` for the resolver:
  - non-player unit → nil
  - player with an empty table → nil
  - druid each spec with MANA → Mana
  - Shadow/Elemental with MANA → Mana
  - Holy/Warrior with a stale MANA key → nil
  - Forever druid key
  - secret `UnitIsUnit` → nil, no throw
- Extend `test_resourcebar_page_builders.lua`: the dropdown exists, hides for a warrior, and writing "match" clears the key.
- Extend `test_uf_live.lua` or `test_resourcebar_standalone.lua`: the UF player bar reads `UnitPower("player", 0)` when overridden.
- Remember these are source-shape and builder tests. They don't prove the page loads in game (memory: `project_source_shape_tests_blind`). An in-game druid check is the real gate.

**CHANGELOG** (under the current `main` alpha section):
- "(Resource Bar) New Power Type option for druids, Shadow priests and Elemental shamans: keep your power bar on mana in every form. Saved per specialization, under Resource Bar > Settings."

**Risks / open questions:**
- **A. Per mode vs one shared choice.** Per-mode matches every other resource bar key and needs no special casing. But a druid picks Mana once and expects it everywhere. Alternative: one profile-root table like `DF.db.powerColors` (`Auras.lua:2675`) that both sides read. That's cleaner for users, but it's the one resource key that ignores party/raid/UF splits, and the UF chain doesn't read the DF profile root today. **Recommend per-mode**; confirm.
- **B. Text Designer follows the bar?** Recommend yes. Otherwise the text says Energy while the bar says Mana.
- **C. Other units:** player-only, pending the one-line probe in §1 if you want it confirmed.
- Spec index vs spec ID: key by **spec ID**, never the `GetSpecialization()` index. Index 3 is Guardian, Shadow and Augmentation at once; EllesmereUI hit exactly this.
- Pinned frame of the player in a raid: covered by `UnitIsUnit`. A target frame showing yourself also flips to mana. That's arguably right, and harmless.
- Test mode: group test frames use fake units and keep their mock colour. The UF player preview uses the live player (`Rings.lua:1209`), so it shows the choice. Acceptable.
