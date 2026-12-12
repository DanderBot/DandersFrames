local addonName, DF = ...

-- Expose as global for other files and external access
DandersFrames = DF

-- ============================================================
-- MELEE / RANGED CLASSIFICATION — ONE TABLE, THREE FORMER COPIES
-- ============================================================
-- Used by "Separate Melee & Ranged DPS". Only consulted when role == DAMAGER, so
-- the tank specs listed below are inert and kept only so the set reads complete.
--
-- ☠ THIS EXISTED THREE TIMES AND THE COPIES DISAGREED, one of them live:
--   * Frames/Headers.lua  (live party + grouped raid) -- omitted PALADIN from the
--     class fallback AND [255] Survival Hunter from the spec table
--   * Features/FlatRaidFrames.lua (live flat raid)    -- had both
--   * Features/Sort.lua   (test preview)              -- had both, under a comment
--     claiming it "matches live fallback". It did not.
-- So a Ret Paladin whose spec was not yet inspected sorted MELEE in the preview and
-- in flat raid, and RANGED in live party and grouped raid. A Survival Hunter split
-- the same way. Headers was the outlier and the wrong one: a Paladin DAMAGER is
-- Retribution, which is melee.
DF.MELEE_SPECS = {
    [250] = true, [251] = true, [252] = true,   -- Death Knight (Blood/Frost/Unholy)
    [577] = true, [581] = true,                 -- Demon Hunter (Havoc/Vengeance)
    [103] = true,                               -- Druid    Feral
    [255] = true,                               -- Hunter   Survival
    [269] = true,                               -- Monk     Windwalker
    [70]  = true,                               -- Paladin  Retribution
    [259] = true, [260] = true, [261] = true,   -- Rogue
    [263] = true,                               -- Shaman   Enhancement
    [71]  = true, [72]  = true,                 -- Warrior  Arms/Fury
}

-- Class fallback for a DAMAGER whose spec is not known yet: only classes whose
-- damage spec is ALWAYS melee.
DF.MELEE_CLASSES = {
    DEATHKNIGHT = true, DEMONHUNTER = true, ROGUE = true, WARRIOR = true, PALADIN = true,
}

-- ============================================================
-- SHARED MEDIA SUPPORT
-- ============================================================

-- Helper function to get LibSharedMedia (fetched fresh each time to handle late-loading)
-- Cache the SharedMedia reference like MPlusTimer does
local LSM_Cached = nil
local function GetLSM()
    if not LSM_Cached then
        LSM_Cached = LibStub and LibStub("LibSharedMedia-3.0", true)
    end
    return LSM_Cached
end

-- Register our custom fonts and textures with SharedMedia
local function RegisterCustomMedia()
    local LSM = GetLSM()
    if not LSM then return end
    
    -- Register custom fonts (langmask covers all locales so fonts work on all clients)
    local ALL_LOCALES = LSM.LOCALE_BIT_western + LSM.LOCALE_BIT_koKR + LSM.LOCALE_BIT_ruRU + LSM.LOCALE_BIT_zhCN + LSM.LOCALE_BIT_zhTW
    LSM:Register(LSM.MediaType.FONT, "DF Expressway", "Interface\\AddOns\\DandersFrames\\Fonts\\Expressway.ttf", ALL_LOCALES)
    LSM:Register(LSM.MediaType.FONT, "DF Roboto SemiBold", "Interface\\AddOns\\DandersFrames\\Fonts\\Roboto-SemiBold.ttf", ALL_LOCALES)
    LSM:Register(LSM.MediaType.FONT, "DF Roboto Bold", "Interface\\AddOns\\DandersFrames\\Fonts\\Roboto-Bold.ttf", ALL_LOCALES)
    -- Monospaced (tabular) Roboto for timer/countdown text: equal-width digits so a
    -- counting-down number does not shift left/right as the digit values change.
    LSM:Register(LSM.MediaType.FONT, "DF Roboto Mono SemiBold", "Interface\\AddOns\\DandersFrames\\Fonts\\RobotoMono-SemiBold.ttf", ALL_LOCALES)
    LSM:Register(LSM.MediaType.FONT, "DF Roboto Mono Bold", "Interface\\AddOns\\DandersFrames\\Fonts\\RobotoMono-Bold.ttf", ALL_LOCALES)
    
    -- Register custom statusbar textures
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Flat", "Interface\\Buttons\\WHITE8x8")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Gradient H", "Interface\\AddOns\\DandersFrames\\Media\\DF_Gradient_H")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Gradient V", "Interface\\AddOns\\DandersFrames\\Media\\DF_Gradient_V")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Gradient H Rev", "Interface\\AddOns\\DandersFrames\\Media\\DF_Gradient_H_Rev")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Gradient V Rev", "Interface\\AddOns\\DandersFrames\\Media\\DF_Gradient_V_Rev")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Stripes", "Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Stripes Soft", "Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes_Soft")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Stripes Soft Wide", "Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes_Soft_Wide")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Stripes Sparse", "Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes_Sparse")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Stripes Medium", "Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes_Medium")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Stripes Dense", "Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes_Dense")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Stripes Very Dense", "Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes_Very_Dense")

    -- ☠ TWO things here are deliberately unlike every registration above.
    -- 1. It is a PNG, and PNG paths MUST carry the ".png" extension — the
    --    extensionless form only resolves for .blp/.tga. (PNG loose files have
    --    been supported since 10.0.7.)
    -- 2. It TILES rather than stretching — see DF.TILED_BAR_TEXTURES in Core.lua,
    --    which is keyed by this exact string. Renaming the file or dropping the
    --    extension here silently turns the tiling off.
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Absorb V1", "Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V1.png")

    -- The wider absorb patterns. Same art family, differing only in stripe gap;
    -- see DF.TILED_BAR_TEXTURES in Core.lua, which is keyed by these exact paths
    -- and pairs each with a rotated companion for vertical frames.
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Absorb V1 Medium", "Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V1_Medium.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Absorb V1 Wide", "Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V1_Wide.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Absorb V1 Wider", "Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V1_Wider.png")

    -- The V2 family — glyph tiles. "+" is intended for shields and "-" for heal
    -- absorbs, but both are ordinary statusbar textures and appear in every bar
    -- dropdown: LSM has no notion of a per-setting media list, so the intent lives
    -- in the NAME rather than in any restriction.
    -- Neither takes a vertical companion; see SYMBOL_TILES in Core.lua, where each
    -- is exempt for a different reason.
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Absorb V2 Plus Small", "Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V2_Plus_Small.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Absorb V2 Plus Medium", "Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V2_Plus_Medium.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Absorb V2 Plus Large", "Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V2_Plus_Large.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Absorb V2 Minus Small", "Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V2_Minus_Small.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Absorb V2 Minus Medium", "Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V2_Minus_Medium.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Absorb V2 Minus Large", "Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V2_Minus_Large.png")

    -- Texture-layer masks: white, so the layer's own colour tints them. Patterns
    -- tile both ways; shading tiles along the bar and stretches across it (see
    -- LAYER_PATTERN_TILES / LAYER_SHADE_TILES in Core.lua).
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Layer Diagonal", "Interface\\AddOns\\DandersFrames\\Media\\DF_Layer_Diagonal.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Layer Diagonal HD", "Interface\\AddOns\\DandersFrames\\Media\\DF_Layer_Diagonal_HD.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Layer Dots", "Interface\\AddOns\\DandersFrames\\Media\\DF_Layer_Dots.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Layer Grid", "Interface\\AddOns\\DandersFrames\\Media\\DF_Layer_Grid.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Layer Checker", "Interface\\AddOns\\DandersFrames\\Media\\DF_Layer_Checker.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Layer Shade Top", "Interface\\AddOns\\DandersFrames\\Media\\DF_Layer_Shade_Top.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Layer Shade Bottom", "Interface\\AddOns\\DandersFrames\\Media\\DF_Layer_Shade_Bottom.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Layer Shade Bevel", "Interface\\AddOns\\DandersFrames\\Media\\DF_Layer_Shade_Bevel.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Layer Shade Tube", "Interface\\AddOns\\DandersFrames\\Media\\DF_Layer_Shade_Tube.png")

    -- Pattern masks for the texture layers (white, tinted by the layer colour).
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Pattern Biohazard V1", "Interface\\AddOns\\DandersFrames\\Media\\DF_Pattern_Biohazard_V1.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Pattern Heart V1", "Interface\\AddOns\\DandersFrames\\Media\\DF_Pattern_Heart_V1.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Pattern Heart V2", "Interface\\AddOns\\DandersFrames\\Media\\DF_Pattern_Heart_V2.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Pattern Minus B V1", "Interface\\AddOns\\DandersFrames\\Media\\DF_Pattern_Minus_B_V1.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Pattern Plus B V1", "Interface\\AddOns\\DandersFrames\\Media\\DF_Pattern_Plus_B_V1.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Pattern Plus B V2", "Interface\\AddOns\\DandersFrames\\Media\\DF_Pattern_Plus_B_V2.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Pattern Plus BG V1", "Interface\\AddOns\\DandersFrames\\Media\\DF_Pattern_Plus_BG_V1.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Pattern Radioactive V1", "Interface\\AddOns\\DandersFrames\\Media\\DF_Pattern_Radioactive_V1.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Pattern Shield V1", "Interface\\AddOns\\DandersFrames\\Media\\DF_Pattern_Shield_V1.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Pattern Star V1", "Interface\\AddOns\\DandersFrames\\Media\\DF_Pattern_Star_V1.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Pattern X B V1", "Interface\\AddOns\\DandersFrames\\Media\\DF_Pattern_X_B_V1.png")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Pattern X B V2", "Interface\\AddOns\\DandersFrames\\Media\\DF_Pattern_X_B_V2.png")

    -- Health bar textures
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Smooth", "Interface\\AddOns\\DandersFrames\\Media\\DF_Smooth")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Glossy", "Interface\\AddOns\\DandersFrames\\Media\\DF_Glossy")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Matte", "Interface\\AddOns\\DandersFrames\\Media\\DF_Matte")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Glass", "Interface\\AddOns\\DandersFrames\\Media\\DF_Glass")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Soft", "Interface\\AddOns\\DandersFrames\\Media\\DF_Soft")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Beveled", "Interface\\AddOns\\DandersFrames\\Media\\DF_Beveled")
    LSM:Register(LSM.MediaType.STATUSBAR, "DF Minimalist", "Interface\\AddOns\\DandersFrames\\Media\\DF_Minimalist")

    -- Frame border textures (edgeFiles for the Texture border style)
    LSM:Register(LSM.MediaType.BORDER, "DF Glow", "Interface\\AddOns\\DandersFrames\\Media\\DF_Glow")
    LSM:Register(LSM.MediaType.BORDER, "DF Bevel", "Interface\\AddOns\\DandersFrames\\Media\\DF_Bevel")
    LSM:Register(LSM.MediaType.BORDER, "DF Inset", "Interface\\AddOns\\DandersFrames\\Media\\DF_Inset")
    LSM:Register(LSM.MediaType.BORDER, "DF Double", "Interface\\AddOns\\DandersFrames\\Media\\DF_Double")

    -- Register callback to clear font cache when new fonts are added
    LSM:RegisterCallback("LibSharedMedia_Registered", function(_, mediaType)
        if mediaType == LSM.MediaType.FONT then
            if DF.ClearFontCache then
                DF:ClearFontCache()
            end
        end
    end)
end

-- Try to register now, and also schedule for later in case LSM loads after us
RegisterCustomMedia()

-- Also try after ADDON_LOADED in case SharedMedia addons load later
local registrationFrame = CreateFrame("Frame")
registrationFrame:RegisterEvent("ADDON_LOADED")
registrationFrame:SetScript("OnEvent", function(self, event, loadedAddon)
    -- Try to register our media whenever any addon loads (in case it's SharedMedia)
    RegisterCustomMedia()
    -- Once LSM is available, we're done - stop listening
    local LSM = GetLSM()
    if LSM then
        self:UnregisterAllEvents()
    end
end)

-- Store reference for other modules (use getter function)
DF.GetLSM = GetLSM

-- ============================================================
-- FONTS & TEXTURES (SharedMedia integration)
-- ============================================================

-- Fallback fonts if SharedMedia not available
DF.SharedFonts = {
    ["Fonts\\FRIZQT__.TTF"] = "Friz Quadrata TT",
    ["Fonts\\ARIALN.TTF"] = "Arial Narrow",
    ["Fonts\\skurri.ttf"] = "Skurri",
    ["Fonts\\MORPHEUS.TTF"] = "Morpheus",
    ["Interface\\AddOns\\DandersFrames\\Fonts\\Expressway.ttf"] = "DF Expressway",
    ["Interface\\AddOns\\DandersFrames\\Fonts\\Roboto-SemiBold.ttf"] = "DF Roboto SemiBold",
    ["Interface\\AddOns\\DandersFrames\\Fonts\\Roboto-Bold.ttf"] = "DF Roboto Bold",
}

-- ============================================================
-- SHIPPED MEDIA MANIFEST
-- ============================================================
-- ☠ GENERATED from DandersFrames/Media/. Regenerate whenever art is added, renamed or
-- removed -- a stale manifest is worse than none, because it makes the healing below
-- confidently wrong in both directions.
--
-- WHY THIS EXISTS, rather than asking C_UIFileAsset.IsKnownFile: that API answers from a
-- loose-file index the client builds at LAUNCH, so a file renamed under a running client
-- still reads as known after a /reload (textures render green with no fallback and no
-- warning). That is our real-world case -- an addon update renames files under a running
-- client -- and for OUR OWN media we know what we ship: the manifest is authoritative from
-- the first frame and cannot go stale mid-session.
-- The API is still used for THIRD-PARTY paths, where it is the only signal available and
-- where being wrong is harmless (see DF:SafeSetStatusBarTexture).
local SHIPPED_MEDIA_FILES = {
    "Classic_Curve.tga",
    "DF_Absorb_V1.png",
    "DF_Absorb_V1_Medium.png",
    "DF_Absorb_V1_Medium_Mirror.png",
    "DF_Absorb_V1_Medium_Mirror_Vert.png",
    "DF_Absorb_V1_Medium_Vert.png",
    "DF_Absorb_V1_Mirror.png",
    "DF_Absorb_V1_Mirror_Vert.png",
    "DF_Absorb_V1_Vert.png",
    "DF_Absorb_V1_Wide.png",
    "DF_Absorb_V1_Wide_Mirror.png",
    "DF_Absorb_V1_Wide_Mirror_Vert.png",
    "DF_Absorb_V1_Wide_Vert.png",
    "DF_Absorb_V1_Wider.png",
    "DF_Absorb_V1_Wider_Mirror.png",
    "DF_Absorb_V1_Wider_Mirror_Vert.png",
    "DF_Absorb_V1_Wider_Vert.png",
    "DF_Absorb_V2_Minus_Large.png",
    "DF_Absorb_V2_Minus_Medium.png",
    "DF_Absorb_V2_Minus_Small.png",
    "DF_Absorb_V2_Plus_Large.png",
    "DF_Absorb_V2_Plus_Medium.png",
    "DF_Absorb_V2_Plus_Small.png",
    "DF_AlertBadge.tga",
    "DF_AlertMark.tga",
    "DF_Bevel.tga",
    "DF_Beveled.tga",
    "DF_ColorWheel.tga",
    "DF_Curve_Smooth.tga",
    "DF_Curve_Stops.tga",
    "DF_Double.tga",
    "DF_DPS.tga",
    "DF_ExpireBorder.tga",
    "DF_ExpireBorder_Fill.tga",
    "DF_ExpireBorder_Thick.tga",
    "DF_ExpireBorder_Thin.tga",
    "DF_Glass.tga",
    "DF_Glossy.tga",
    "DF_Glow.tga",
    "DF_Gradient_H.tga",
    "DF_Gradient_H_Rev.tga",
    "DF_Gradient_V.tga",
    "DF_Gradient_V_Rev.tga",
    "DF_Healer.tga",
    "DF_Icon.tga",
    "DF_Inset.tga",
    "DF_Layer_Checker.png",
    "DF_Layer_Diagonal.png",
    "DF_Layer_Diagonal_HD.png",
    "DF_Layer_Diagonal_HD_Mirror.png",
    "DF_Layer_Diagonal_HD_Mirror_Vert.png",
    "DF_Layer_Diagonal_HD_Vert.png",
    "DF_Layer_Diagonal_Mirror.png",
    "DF_Layer_Diagonal_Mirror_Vert.png",
    "DF_Layer_Diagonal_Vert.png",
    "DF_Layer_Dots.png",
    "DF_Layer_Grid.png",
    "DF_Layer_Shade_Bevel.png",
    "DF_Layer_Shade_Bevel_Vert.png",
    "DF_Layer_Shade_Bottom.png",
    "DF_Layer_Shade_Bottom_Vert.png",
    "DF_Layer_Shade_Top.png",
    "DF_Layer_Shade_Top_Vert.png",
    "DF_Layer_Shade_Tube.png",
    "DF_Layer_Shade_Tube_Vert.png",
    "DF_Matte.tga",
    "DF_Minimalist.tga",
    "DF_OuterGlow.tga",
    "DF_Pattern_Biohazard_V1.png",
    "DF_Pattern_Heart_V1.png",
    "DF_Pattern_Heart_V2.png",
    "DF_Pattern_Minus_B_V1.png",
    "DF_Pattern_Plus_B_V1.png",
    "DF_Pattern_Plus_B_V2.png",
    "DF_Pattern_Plus_BG_V1.png",
    "DF_Pattern_Radioactive_V1.png",
    "DF_Pattern_Shield_V1.png",
    "DF_Pattern_Star_V1.png",
    "DF_Pattern_X_B_V1.png",
    "DF_Pattern_X_B_V2.png",
    "DF_Ring.tga",
    "DF_Smooth.tga",
    "DF_Soft.tga",
    "DF_SquareBorder.tga",
    "DF_SquareRing.tga",
    "DF_Stripes.tga",
    "DF_Stripes_Dense.tga",
    "DF_Stripes_Medium.tga",
    "DF_Stripes_Soft.tga",
    "DF_Stripes_Soft_Wide.tga",
    "DF_Stripes_Sparse.tga",
    "DF_Stripes_Very_Dense.tga",
    "DF_Tank.tga",
    "Icons\\add.png",
    "Icons\\check.png",
    "Icons\\chevron_right.png",
    "Icons\\close.png",
    "Icons\\content_copy.png",
    "Icons\\delete.png",
    "Icons\\dot.png",
    "Icons\\download.png",
    "Icons\\edit.png",
    "Icons\\edit_square.png",
    "Icons\\expand_more.png",
    "Icons\\filter_alt.png",
    "Icons\\filter_list.png",
    "Icons\\info.png",
    "Icons\\keyboard.png",
    "Icons\\lock.png",
    "Icons\\lock_open.png",
    "Icons\\menu.png",
    "Icons\\mouse.png",
    "Icons\\notes.png",
    "Icons\\preview.png",
    "Icons\\preview_off.png",
    "Icons\\refresh.png",
    "Icons\\remove.png",
    "Icons\\reorder.png",
    "Icons\\save.png",
    "Icons\\search.png",
    "Icons\\settings.png",
    "Icons\\star.png",
    "Icons\\sync.png",
    "Icons\\sync_disabled.png",
    "Icons\\upload.png",
    "Icons\\visibility.png",
    "Icons\\visibility_off.png",
    "Icons\\warning.png",
    "Icons\\widget_small.png",
}

-- Lookup keyed BOTH ways: with the extension (how .png must be referenced) and
-- without (how .tga/.blp conventionally are). Lowercased — WoW paths are
-- case-insensitive and profiles hold whatever case was typed.
-- Reverse of DF.TILED_VERTICAL_COMPANION, populated in Core.lua beside it. Lets
-- DF:ResolveBarTexture normalise BACK to the base before deciding, which is what
-- makes resolution idempotent -- see the note there.
DF.TILED_COMPANION_BASE = {}

DF.SHIPPED_MEDIA = {}
-- Extensionless key -> the real on-disk filename. This turns the extensionless form
-- profiles store ("...\\Media\\DF_Stripes") back into "df_stripes.tga", which is the
-- shape C_UIFileAsset.IsKnownFile is known to answer for. Without it the disk check
-- has to be skipped for every .tga we ship, which is most of our art.
DF.SHIPPED_MEDIA_FILENAME = {}
for _, name in ipairs(SHIPPED_MEDIA_FILES) do
    local lower = name:lower()
    local stem = lower:gsub("%.%w+$", "")
    DF.SHIPPED_MEDIA[lower] = true
    DF.SHIPPED_MEDIA[stem] = true
    DF.SHIPPED_MEDIA_FILENAME[stem] = lower
end

-- Fallback textures if SharedMedia not available
DF.SharedTextures = {
    ["Solid"] = "Solid (No Texture)",  -- Special option for solid color backgrounds
    ["Interface\\TargetingFrame\\UI-StatusBar"] = "Blizzard",
    ["Interface\\Buttons\\WHITE8x8"] = "Flat",
    ["Interface\\RaidFrame\\Raid-Bar-Hp-Fill"] = "Raid",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Gradient_H"] = "DF Gradient H",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Gradient_V"] = "DF Gradient V",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes"] = "DF Stripes",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes_Soft"] = "DF Stripes Soft",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes_Soft_Wide"] = "DF Stripes Soft Wide",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes_Sparse"] = "DF Stripes Sparse",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes_Medium"] = "DF Stripes Medium",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes_Dense"] = "DF Stripes Dense",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes_Very_Dense"] = "DF Stripes Very Dense",
    -- .png extension is REQUIRED in these paths; see the registrations above.
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V1.png"] = "DF Absorb V1",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V1_Medium.png"] = "DF Absorb V1 Medium",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V1_Wide.png"] = "DF Absorb V1 Wide",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V1_Wider.png"] = "DF Absorb V1 Wider",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V2_Plus_Small.png"] = "DF Absorb V2 Plus Small",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V2_Plus_Medium.png"] = "DF Absorb V2 Plus Medium",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V2_Plus_Large.png"] = "DF Absorb V2 Plus Large",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V2_Minus_Small.png"] = "DF Absorb V2 Minus Small",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V2_Minus_Medium.png"] = "DF Absorb V2 Minus Medium",
    ["Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V2_Minus_Large.png"] = "DF Absorb V2 Minus Large",
}

-- Fonts to exclude (known problematic fonts)
-- Font validation removed - show all SharedMedia fonts like MPlusTimer does

function DF:GetFontList()
    -- Returns a table of fontName -> fontName for dropdown compatibility
    -- We now store font NAMES in the database, not paths
    -- Show all fonts like MPlusTimer does - no filtering
    local list = {}
    local LSM = GetLSM()
    
    if LSM then
        -- Use SharedMedia fonts - use lowercase "font" like MPlusTimer
        local fonts = LSM:List("font")
        for _, name in ipairs(fonts) do
            list[name] = name
        end
    else
        -- Fallback to built-in font names
        for path, name in pairs(DF.SharedFonts) do
            list[name] = name
        end
    end
    
    return list
end

-- Fetch actual font path from SharedMedia by name (like MPlusTimer does)
function DF:GetFontPath(fontName)
    if not fontName then return "Fonts\\FRIZQT__.TTF" end
    
    -- If fontName looks like a path already (legacy support), return it
    if fontName:find("\\") or fontName:find("/") then
        return fontName
    end
    
    -- Use SharedMedia to get path - exactly like MPlusTimer does
    local LSM = GetLSM()
    if LSM then
        return LSM:Fetch("font", fontName)
    end
    
    -- Fallback
    return "Fonts\\FRIZQT__.TTF"
end

-- Get font display name from stored value (handles both names and legacy paths)
function DF:GetFontNameFromPath(fontValue)
    if not fontValue then return nil end
    
    local list = DF:GetFontList()
    
    -- If it's already a font name in our list, return it directly
    if list[fontValue] then
        return fontValue
    end
    
    -- Legacy path support: if it looks like a path, try to find the font name
    if fontValue:find("\\") or fontValue:find("/") then
        local LSM = GetLSM()
        if LSM then
            local fonts = LSM:List("font")
            for _, name in ipairs(fonts) do
                local registeredPath = LSM:Fetch("font", name)
                if registeredPath then
                    -- Compare paths (case-insensitive, slash-normalized)
                    local normRegistered = registeredPath:lower():gsub("/", "\\")
                    local normInput = fontValue:lower():gsub("/", "\\")
                    if normRegistered == normInput then
                        return name
                    end
                    -- Also try comparing just filenames
                    local regFilename = registeredPath:match("([^/\\]+)$")
                    local inputFilename = fontValue:match("([^/\\]+)$")
                    if regFilename and inputFilename and regFilename:lower() == inputFilename:lower() then
                        return name
                    end
                end
            end
        end
        
        -- Return filename without extension as fallback
        local filename = fontValue:match("([^/\\]+)$")
        if filename then
            return filename:gsub("%.[tT][tT][fF]$", ""):gsub("%.[oO][tT][fF]$", "")
        end
    end
    
    return fontValue
end

-- ============================================================
-- FONT FAMILY SYSTEM (Multi-alphabet support like Platynator)
-- ============================================================

-- Cache for created font families
local fontFamilies = {}
-- Bumped whenever cached families are thrown away, so a caller that skips re-applying an
-- unchanged font (Text Designer) knows its fontstrings may hold a retired family.
DF.fontFamilyGen = 0

-- Raw outline string -> { shadow, flags, slug }. See the ☠ note in DF:SafeSetFont:
-- the parse allocates a capture string per call and that call is per FontString per
-- frame. Pure function of the key, so entries never go stale.
local outlineParseMemo = {}

-- Clear font cache (kept for compatibility)
function DF:ClearFontCache()
    -- Clear font families when new fonts are registered
    wipe(fontFamilies)
    DF.fontFamilyGen = DF.fontFamilyGen + 1
end

-- Alphabets supported by WoW font families
local alphabets = {"roman", "korean", "simplifiedchinese", "traditionalchinese", "russian"}

-- Determine user's alphabet based on locale
local locale = GetLocale()
local userAlphabet = "roman"
if locale == "koKR" then
    userAlphabet = "korean"
elseif locale == "zhCN" then
    userAlphabet = "simplifiedchinese"
elseif locale == "zhTW" then
    userAlphabet = "traditionalchinese"
elseif locale == "ruRU" then
    userAlphabet = "russian"
end

-- Font alphabet support map
-- Fonts not listed here are assumed to support only "roman"
-- Blizzard fonts and fonts with full Unicode support should include all alphabets
local fontAlphabetSupport = {
    -- Blizzard fonts - only list alphabets they actually contain glyphs for.
    -- For unlisted alphabets (e.g. Korean, Chinese), GetFontFamilyMembers will
    -- fall back to the proper locale-specific font from GameFontNormal.
    ["Fonts\\FRIZQT__.TTF"] = {"roman", "russian"},
    ["Fonts\\ARIALN.TTF"] = {"roman", "russian"},
    ["Fonts\\MORPHEUS.TTF"] = {"roman"},
    ["Fonts\\SKURRI.TTF"] = {"roman"},
    
    -- Our custom fonts
    ["Interface\\AddOns\\DandersFrames\\Fonts\\Expressway.ttf"] = {"roman"},  -- Latin only
    ["Interface\\AddOns\\DandersFrames\\Fonts\\Roboto-SemiBold.ttf"] = {"roman", "russian"},  -- Latin + Cyrillic
    ["Interface\\AddOns\\DandersFrames\\Fonts\\Roboto-Bold.ttf"] = {"roman", "russian"},  -- Latin + Cyrillic
}

-- Allow registering font alphabet support (for SharedMedia fonts from other addons)
-- Usage: DF:RegisterFontAlphabetSupport("Interface\\AddOns\\MyAddon\\Fonts\\MyFont.ttf", {"roman", "russian"})
function DF:RegisterFontAlphabetSupport(fontPath, supportedAlphabets)
    if not fontPath or not supportedAlphabets then return end
    local normalizedPath = fontPath:lower():gsub("/", "\\")
    fontAlphabetSupport[normalizedPath] = supportedAlphabets
    -- Clear font cache so new families are created with updated support
    wipe(fontFamilies)
    DF.fontFamilyGen = DF.fontFamilyGen + 1
end

-- Check if a font supports a given alphabet
local function FontSupportsAlphabet(fontPath, alphabet)
    if not fontPath or not alphabet then return false end
    
    -- Normalize path for comparison (case insensitive, handle both slash types)
    local normalizedPath = fontPath:lower():gsub("/", "\\")
    
    -- Check our known fonts
    for knownPath, supportedAlphabets in pairs(fontAlphabetSupport) do
        if normalizedPath == knownPath:lower() then
            for _, supported in ipairs(supportedAlphabets) do
                if supported == alphabet then
                    return true
                end
            end
            return false
        end
    end
    
    -- Unknown fonts: assume they only support roman alphabet
    -- This is safer - better to fall back to Blizzard than show boxes
    return alphabet == "roman"
end

-- Base font size used for font families (we'll scale from this)
local BASE_FONT_SIZE = 12

-- Hidden frame used for font preloading/validation
-- Needed early because GetOrCreateFontFamily uses it
local fontValidationFrame = CreateFrame("Frame")
fontValidationFrame:Hide()
local fontValidationString = fontValidationFrame:CreateFontString(nil, "OVERLAY")

-- Preload/validate a font to ensure WoW has it loaded.
--
-- Memoised per path. This runs on EVERY DF:SafeSetFont call, and SafeSetFont is one of
-- the hottest functions in the addon (5.7% of a boss trace's allocation just here), but
-- a path only ever needs loading once -- the file does not unload and the mapping from
-- path to file never changes. Keyed on ATTEMPTED rather than succeeded, so a failed
-- load is never retried.
--
-- pcall(fn, args...) not pcall(function() ... end): the closure form allocated one
-- closure per call on that same hot path.
local preloadedFonts = {}
local function PreloadFont(fontPath)
    if not fontPath or preloadedFonts[fontPath] then return end
    preloadedFonts[fontPath] = true
    -- Attempt to set the font - this forces WoW to load the font file
    pcall(fontValidationString.SetFont, fontValidationString, fontPath, 12, "")
end

-- Build font family members for CreateFontFamily
-- Uses custom font for supported alphabets, Blizzard fallbacks for others
local function GetFontFamilyMembers(customFontPath, outline, size)
    local members = {}
    local coreFont = GameFontNormal
    size = size or BASE_FONT_SIZE
    
    -- Check if GetFontObjectForAlphabet exists (WoW 11.x+)
    if not coreFont or not coreFont.GetFontObjectForAlphabet then
        return nil
    end
    
    for _, alphabet in ipairs(alphabets) do
        local forAlphabet = coreFont:GetFontObjectForAlphabet(alphabet)
        if not forAlphabet then
            return nil  -- API not fully available
        end
        local blizzFile, _, _ = forAlphabet:GetFont()
        if not blizzFile then
            return nil  -- Can't get font info
        end
        
        -- Check if custom font supports this alphabet
        if FontSupportsAlphabet(customFontPath, alphabet) then
            -- Use custom font for this alphabet
            table.insert(members, {
                alphabet = alphabet,
                file = customFontPath,
                height = size,
                flags = outline,
            })
        else
            -- Use Blizzard's default font for unsupported alphabets
            table.insert(members, {
                alphabet = alphabet,
                file = blizzFile,
                height = size,
                flags = outline,
            })
        end
    end
    
    return members
end

-- Create or get a cached font family (keyed by font + outline + size + shadow).
-- The family is built at the REAL point size (not a scaled base) so text renders
-- natively — no fractional SetTextScale — while keeping multi-alphabet support.
--
-- Sizes are QUANTIZED to half-point steps before keying/building. Two reasons:
-- (a) float noise — saved scales carry float32 artifacts (buffDurationScale default is
--     1.2000000476837), so 10*scale from two paths can differ in the 10th decimal and
--     would mint two families for the same visual size; (b) bounding — families are
--     permanent global font objects and scale sliders are continuous, so a drag with
--     per-tick updates would otherwise mint one family per tick. Half a point is below
--     visual perception at UI text sizes; the residual is absorbed, never SetTextScale'd.
local function QuantizeFontSize(size)
    size = tonumber(size) or BASE_FONT_SIZE
    return math.floor(size * 2 + 0.5) / 2
end
-- Single source of truth for the cache key: GetOrCreateFontFamily builds with it and
-- SafeSetFont's broken-family eviction must reproduce it exactly (a mismatched evict
-- key would strand the broken entry). Shadow stays LAST so RefreshFontFamilyShadows'
-- "|shadow" suffix check still identifies shadowed families.
-- ☠ The key STRING is memoised, not just the family it looks up.
-- GetOrCreateFontFamily calls this on every SafeSetFont to probe its cache, so
-- the four concats ran on every cache HIT too -- once per FontString per frame.
-- The input set is tiny (a handful of fonts x a few outlines x quantized sizes),
-- so a nested table costs three small tables per NEW combination and nothing
-- ever again, while the returned key stays a plain string: fontFamilies is still
-- string-keyed and the eviction in SafeSetFont still finds its entry.
local fontKeyMemo = {}
local function FontFamilyKey(fontPath, outline, useShadow, quantizedSize)
    local p = fontPath or "default"
    local byOutline = fontKeyMemo[p]
    if not byOutline then byOutline = {}; fontKeyMemo[p] = byOutline end
    local o = outline or ""
    local bySize = byOutline[o]
    if not bySize then bySize = {}; byOutline[o] = bySize end
    local byShadow = bySize[quantizedSize]
    if not byShadow then byShadow = {}; bySize[quantizedSize] = byShadow end
    local sh = useShadow and true or false
    local key = byShadow[sh]
    if not key then
        key = p:lower() .. "|" .. o .. "|" .. tostring(quantizedSize) .. "|" .. (sh and "shadow" or "noshadow")
        byShadow[sh] = key
    end
    return key
end
local fontFamilyCounter = 0
local function GetOrCreateFontFamily(fontPath, outline, useShadow, size)
    -- Check if CreateFontFamily API is available (WoW 11.x+)
    if not CreateFontFamily then
        return nil
    end
    size = QuantizeFontSize(size)

    local key = FontFamilyKey(fontPath, outline, useShadow, size)
    
    if fontFamilies[key] then
        return fontFamilies[key]
    end
    
    -- Get font family members
    local members = GetFontFamilyMembers(fontPath, outline or "", size)
    if not members then
        return nil  -- API not available or failed
    end
    
    -- Preload all fonts in the family to ensure they're available
    -- This is important for fonts that haven't been used yet
    for _, member in ipairs(members) do
        if member.file and fontValidationString then
            pcall(function()
                fontValidationString:SetFont(member.file, 12, "")
            end)
        end
    end
    
    -- Generate unique global name
    fontFamilyCounter = fontFamilyCounter + 1
    local globalName = "DFFont" .. fontFamilyCounter
    
    -- Create font family with multi-alphabet support
    local success, fontFamily = pcall(CreateFontFamily, globalName, members)
    
    if success and fontFamily then
        fontFamily:SetTextColor(1, 1, 1)
        
        -- Apply shadow to all alphabet font objects if needed (like Platynator does)
        if useShadow then
            -- Get shadow settings from current db (party or raid mode)
            local db
            if DF.GetDB then
                db = DF:GetDB()
            elseif DF.db then
                local mode = (DF.GUI and DF.GUI.SelectedMode) or "party"
                db = DF.db[mode]
            end
            local shadowX = db and db.fontShadowOffsetX or 1
            local shadowY = db and db.fontShadowOffsetY or -1
            local shadowColor = db and db.fontShadowColor or {r = 0, g = 0, b = 0, a = 1}
            for _, alphabet in ipairs(alphabets) do
                local fontObj = fontFamily:GetFontObjectForAlphabet(alphabet)
                if fontObj then
                    fontObj:SetShadowOffset(shadowX, shadowY)
                    fontObj:SetShadowColor(shadowColor.r or 0, shadowColor.g or 0, shadowColor.b or 0, shadowColor.a or 1)
                end
            end
        end
        
        fontFamilies[key] = globalName
        return globalName
    end

    return nil
end

-- ★ Exposed for the settings-UI font objects (DandersUI/Fonts.lua). The DFFont* objects
-- are Font OBJECTS, not FontStrings, so SafeSetFont (which also scales/re-renders a
-- FontString) does not fit them — but they need the same multi-alphabet family, or
-- every widget inheriting a DFFont renders tofu on a CJK client whenever the chosen
-- Settings Font lacks those glyphs (#1054; the DEFAULT "DF Roboto SemiBold" does).
-- Returns the family's global NAME (or nil when the API is unavailable), same as the
-- local above; no shadow — the settings panel never uses one.
function DF:GetSettingsFontFamilyName(fontPath, outline, size)
    return GetOrCreateFontFamily(fontPath, outline or "", false, size)
end

-- 12.0.7: a font's drop shadow lives on its font-family per-alphabet font
-- objects, not the fontstring (fontstring-level SetShadow* is a silent no-op).
-- Update the already-built families' shadow in place so the Shadow X/Y/Color
-- sliders preview live, without a full ClearFontCache + frame rebuild.
function DF:RefreshFontFamilyShadows()
    if not CreateFontFamily then return end
    local db = (DF.GetDB and DF:GetDB())
        or (DF.db and DF.db[(DF.GUI and DF.GUI.SelectedMode) or "party"])
    local shadowX = (db and db.fontShadowOffsetX) or 1
    local shadowY = (db and db.fontShadowOffsetY) or -1
    local sc = (db and db.fontShadowColor) or {r = 0, g = 0, b = 0, a = 1}
    for key, globalName in pairs(fontFamilies) do
        -- Only families built with a shadow (cache-key suffix "|shadow") carry one.
        if key:sub(-7) == "|shadow" then
            local fam = _G[globalName]
            if fam and fam.GetFontObjectForAlphabet then
                for _, alphabet in ipairs(alphabets) do
                    local fontObj = fam:GetFontObjectForAlphabet(alphabet)
                    if fontObj then
                        fontObj:SetShadowOffset(shadowX, shadowY)
                        fontObj:SetShadowColor(sc.r or 0, sc.g or 0, sc.b or 0, sc.a or 1)
                    end
                end
            end
        end
    end
end

function DF:GetTextureList(includeSolid)
    local list = {}
    local LSM = GetLSM()
    
    -- Add Solid option for backgrounds if requested
    if includeSolid then
        list["Solid"] = "Solid (No Texture)"
    end
    
    if LSM then
        -- Use SharedMedia statusbar textures
        local textures = LSM:List(LSM.MediaType.STATUSBAR)
        for _, name in ipairs(textures) do
            local path = LSM:Fetch(LSM.MediaType.STATUSBAR, name)
            if path then
                list[path] = name
            end
        end
    else
        -- Fallback to built-in textures
        for k, v in pairs(DF.SharedTextures) do
            if k ~= "Solid" or includeSolid then  -- Only include Solid if requested
                list[k] = v
            end
        end
    end

    return list
end

-- SharedMedia border textures for the "Texture" border style dropdown. The
-- built-in pixel-perfect four-edge border is the separate "Solid" style and is
-- intentionally not listed here. LibSharedMedia ships a few defaults (e.g.
-- "Blizzard Tooltip"/"Blizzard Dialog"), so this is normally non-empty.
function DF:GetBorderList()
    local list = {}
    local LSM = GetLSM()
    if LSM then
        for _, name in ipairs(LSM:List(LSM.MediaType.BORDER)) do
            list[name] = name
        end
    end
    return list
end

-- Resolve a stored border value to an edgeFile path. "SOLID"/""/nil → nil
-- (the caller uses the four-edge solid border instead).
function DF:GetBorderTexturePath(key)
    if not key or key == "SOLID" or key == "" then return nil end
    local LSM = GetLSM()
    if LSM then
        return LSM:Fetch(LSM.MediaType.BORDER, key)
    end
    return nil
end

-- Get texture display name from path (with fuzzy matching for SharedMedia compatibility)
function DF:GetTextureNameFromPath(texturePath)
    if not texturePath then return nil end
    
    -- Special case for Solid
    if texturePath == "Solid" then
        return "Solid (No Texture)"
    end
    
    -- First try direct lookup in current texture list
    local list = DF:GetTextureList()
    if list[texturePath] then
        return list[texturePath]
    end
    
    -- Try with normalized path (replace forward slashes with backslashes)
    local normalizedPath = texturePath:gsub("/", "\\")
    if list[normalizedPath] then
        return list[normalizedPath]
    end
    
    -- Try reverse - backslashes to forward slashes
    normalizedPath = texturePath:gsub("\\", "/")
    if list[normalizedPath] then
        return list[normalizedPath]
    end
    
    -- Try case-insensitive search
    local lowerPath = texturePath:lower()
    for path, name in pairs(list) do
        if path:lower() == lowerPath then
            return name
        end
    end
    
    -- Try matching without "Interface\" or "Interface/" prefix
    local strippedPath = texturePath:gsub("^[Ii]nterface[/\\]", ""):lower()
    for path, name in pairs(list) do
        local strippedListPath = path:gsub("^[Ii]nterface[/\\]", ""):lower()
        if strippedPath == strippedListPath then
            return name
        end
    end
    
    -- Last resort: Ask SharedMedia directly
    local LSM = GetLSM()
    if LSM then
        local textures = LSM:List(LSM.MediaType.STATUSBAR)
        for _, name in ipairs(textures) do
            local registeredPath = LSM:Fetch(LSM.MediaType.STATUSBAR, name)
            if registeredPath then
                local normRegistered = registeredPath:lower():gsub("/", "\\")
                local normInput = texturePath:lower():gsub("/", "\\")
                if normRegistered == normInput then
                    return name
                end
                -- Also try comparing just filenames
                local regFilename = registeredPath:match("([^/\\]+)$")
                local inputFilename = texturePath:match("([^/\\]+)$")
                if regFilename and inputFilename and regFilename:lower() == inputFilename:lower() then
                    return name
                end
            end
        end
    end
    
    -- If still no match, return just the filename portion as a cleaner display
    local filename = texturePath:match("([^/\\]+)$")
    if filename then
        return filename
    end
    
    return nil
end

-- ============================================================
-- SHARED MEDIA: SOUNDS
-- ============================================================

function DF:GetSoundList()
    -- Returns a table of soundName -> soundName for dropdown compatibility
    -- Excludes entries whose LSM fetch returns a non-string (e.g. "None" returns integer 1)
    local list = {}
    local LSM = GetLSM()
    if LSM then
        local sounds = LSM:List(LSM.MediaType.SOUND)
        for _, name in ipairs(sounds) do
            if type(LSM:Fetch(LSM.MediaType.SOUND, name)) == "string" then
                list[name] = name
            end
        end
    end
    return list
end

function DF:GetSoundPath(soundName)
    if not soundName then return nil end
    -- If it looks like a path already, return it
    if soundName:find("\\") or soundName:find("/") then
        return soundName
    end
    local LSM = GetLSM()
    if LSM then
        local path = LSM:Fetch(LSM.MediaType.SOUND, soundName)
        if type(path) == "string" and path ~= "" then
            return path
        end
        return nil
    end
    return nil
end


-- Default fallback font
local FALLBACK_FONT = "Fonts\\FRIZQT__.TTF"

-- Safely set a font on a fontstring with fallback
-- Uses font families for multi-alphabet support (Cyrillic, CJK, etc.) when available
-- Returns true if successful, false if had to use fallback
-- Outline/shadow value helpers.
-- A stored outline value is one of: a plain WoW flag ("", "NONE", "OUTLINE",
-- "THICKOUTLINE", "MONOCHROME", "MONOCHROME, OUTLINE", "MONOCHROME, THICKOUTLINE"),
-- the legacy "SHADOW" (shadow only), or a composite "SHADOW;<flag>" (shadow plus a
-- flag). These let the GUI bind a flag dropdown and a shadow checkbox to a single
-- stored value without a destructive migration of existing profiles.

-- A boolean is a Shadow tick that reached a store raw (a layout override or an
-- old profile): true reads as shadow with no outline, false as none.
-- Returns the flag portion (always "NONE" rather than "" for dropdown matching).
function DF:OutlineFlag(stored)
    if type(stored) ~= "string" then return "NONE" end
    local rest = stored:match("^SHADOW;(.*)$")
    if rest then stored = rest end
    if stored == "" or stored == "SHADOW" then return "NONE" end
    return stored
end

-- Returns true if the stored value includes a drop shadow.
function DF:OutlineHasShadow(stored)
    if type(stored) ~= "string" then return stored == true end
    return stored == "SHADOW" or stored:match("^SHADOW;") ~= nil
end

-- Builds a stored value from a flag token and a shadow boolean.
function DF:ComposeOutline(flag, shadow)
    if not flag or flag == "" then flag = "NONE" end
    if shadow then return "SHADOW;" .. flag end
    return flag
end

-- Hoisted out of DF:SafeSetFont so the pcall below takes the allocation-free
-- pcall(fn, args...) form. It is two statements (the GameFontNormal set first is
-- deliberate — see the call site), so it cannot be inlined as a bare method reference.
local function setFontObjectPair(fontString, familyObject)
    fontString:SetFontObject(GameFontNormal)
    fontString:SetFontObject(familyObject)
end

-- Hoisted for the same reason: the closure it replaced was allocated on every call.
-- See the re-render note in DF:SafeSetFont for the secret-text guard.
local function rerenderText(fontString)
    local text = fontString:GetText()
    if not (issecretvalue and issecretvalue(text)) and text then
        fontString:SetText("")
        fontString:SetText(text)
    end
end

function DF:SafeSetFont(fontString, fontNameOrPath, fontSize, outline)
    if not fontString then return false end

    -- Harden against wrong-typed profile values: raw db values reach here from
    -- every caller, and a corrupted import can store a boolean/number/table in
    -- a font key. Coerce instead of crashing (a bad outline once broke frame
    -- layout addon-wide on login): bad font name -> fallback font, bad size ->
    -- default, bad outline -> no flags (true -> shadow, as DF:OutlineHasShadow reads it).
    if type(fontNameOrPath) ~= "string" then fontNameOrPath = nil end
    fontSize = tonumber(fontSize) or 10
    if fontSize <= 0 then fontSize = 10 end
    if outline == true then
        outline = "SHADOW"
    elseif type(outline) ~= "string" then
        outline = ""
    end

    -- The stored outline value may carry a "SHADOW;" prefix (a drop
    -- shadow combined with any flag, e.g. "SHADOW;MONOCHROME, OUTLINE"). The legacy
    -- value "SHADOW" on its own means shadow with no outline. Shadow is rendered via
    -- SetShadow* below, never as a font flag, so strip it out of the flag string.
    --
    -- ☠ MEMOISED because string.match WITH A CAPTURE ALLOCATES the captured
    -- substring on every call -- and this runs once per FontString per frame, twice
    -- over for any element carrying an AD mirror. It was 40.9% of all boss-fight
    -- allocation. The parse is a pure function of the raw outline string and the
    -- stored values come from a handful of dropdown options, so the memo fills once
    -- and never needs invalidating: a given string always parses the same way.
    local parsed = outlineParseMemo[outline]
    if not parsed then
        local shadow, flags = false, outline
        local rest = outline:match("^SHADOW;(.*)$")
        if rest then
            shadow, flags = true, rest
        elseif outline == "SHADOW" then
            shadow, flags = true, ""
        end
        -- Normalize "NONE" to empty string (NONE is not a valid WoW font flag)
        if flags == "NONE" then flags = "" end
        -- The SLUG variant is derived from `flags` alone, so it caches with it.
        parsed = {
            shadow = shadow,
            flags  = flags,
            slug   = (flags == "") and "SLUG" or (flags .. ", SLUG"),
        }
        outlineParseMemo[outline] = parsed
    end
    local useShadow = parsed.shadow
    outline = parsed.flags

    local actualOutline = outline

    -- SDF / "slug" crisp rendering (opt-in, Retail). Only applies to plain
    -- styles — not Monochrome, Thick Outline, or Shadow — since the SDF
    -- renderer doesn't combine cleanly with those. Appending the SLUG flag
    -- and switching the fontString to vertex scale animation gives sharper
    -- text at any size.
    local useSlug = DF.db and DF.db.fontSlug
        and not useShadow
        and (actualOutline == "" or actualOutline == "OUTLINE")
    if useSlug then
        -- Cached alongside the parse above; fontSlug only selects between the two
        -- precomputed variants, so toggling it needs no invalidation.
        actualOutline = parsed.slug
    end
    local scaleModes = Enum and Enum.FontStringScaleAnimationMode
    if fontString.SetScaleAnimationMode and scaleModes then
        fontString:SetScaleAnimationMode(useSlug and scaleModes.Vertex or scaleModes.FontSize)
    end

    local LSM = GetLSM()
    local fontPath
    
    -- If it looks like a path, use it directly (legacy support)
    if fontNameOrPath and (fontNameOrPath:find("\\") or fontNameOrPath:find("/")) then
        fontPath = fontNameOrPath
    elseif LSM and fontNameOrPath then
        -- Get path from SharedMedia
        fontPath = LSM:Fetch("font", fontNameOrPath)
    end
    
    -- Use fallback if no font path
    if not fontPath then
        fontPath = FALLBACK_FONT
    end
    
    -- Preload the font to ensure it's available
    PreloadFont(fontPath)
    
    -- Try to use font family for multi-alphabet support (WoW 11.x+)
    local fontFamilyName = GetOrCreateFontFamily(fontPath, actualOutline, useShadow, fontSize)

    if fontFamilyName and _G[fontFamilyName] then
        -- Validate the font family object is usable before calling SetFontObject.
        -- During early login, CreateFontFamily can succeed but the internal C++ font
        -- data may not be initialized yet, causing an ACCESS_VIOLATION crash when
        -- SetFontObject tries to read it.  Wrap in pcall to fall through to the
        -- direct SetFont() path if the object is broken.
        local ok = pcall(setFontObjectPair, fontString, _G[fontFamilyName])
        if not ok then
            -- Evict the broken cache entry so it gets recreated later. Shared key
            -- builder + same size quantization as GetOrCreateFontFamily — a
            -- hand-rolled key here would drift (raw vs quantized size) and strand
            -- the broken entry in the cache forever.
            fontFamilies[FontFamilyKey(fontPath, actualOutline, useShadow, QuantizeFontSize(fontSize))] = nil
            DF.fontFamilyGen = DF.fontFamilyGen + 1
        else
            -- The family is built at the real point size now (per-size cache), so the
            -- glyphs render natively. Clear any fractional scale a prior SafeSetFont left
            -- on this fontstring — the old BASE_FONT_SIZE + SetTextScale(size/12) path was
            -- the source of the sub-pixel blur / off-centre drift that got worse with size.
            fontString:SetTextScale(1)

            -- Force WoW to re-render the text with new font properties
            -- This is needed because switching between font families with different outline flags
            -- may not immediately update the rendered text without a text refresh
            -- Note: the text may be a SECRET string (native cooldown countdown
            -- text, health text, unit names in combat). COMPARING a secret
            -- (text ~= "") is BLOCKED, and each blocked compare logs a
            -- DandersFrames taint incident even inside pcall — bugs #987/#988
            -- (hundreds/minute in PvP instances on live); on 12.1 this runs in
            -- the SecureGroupHeader's child-refresh path, so the taint poisoned
            -- the secure header + aura containers and froze auras in combat
            -- (taint.log: 168× in SafeSetFont). Skip the re-render for secret
            -- text: issecretvalue runs BEFORE any boolean use of the value, and
            -- secret-text fontstrings rewrite on every update anyway, so the
            -- font change lands on the next natural SetText. The old `~= ""`
            -- guard is dropped as redundant — GetText() returns nil, never "",
            -- for empty text.
            pcall(rerenderText, fontString)

            -- IMPORTANT: the drop shadow lives on the font-family's per-alphabet font objects (set in
            -- GetOrCreateFontFamily). Do NOT also set a fontstring-level shadow here: a fontstring that
            -- carries its own shadow stops inheriting the font object's, and fontstring-level SetShadow*
            -- does not render, so the result would be NO shadow. Leaving the fontstring untouched lets
            -- it inherit the font object's shadow.
            return true
        end
    end
    
    -- Fallback: Direct SetFont (no multi-alphabet support, or older WoW version)
    local success = fontString:SetFont(fontPath, fontSize, actualOutline)
    
    -- Reset text scale in case it was set before by font family code
    if fontString.SetTextScale then
        fontString:SetTextScale(1)
    end
    
    if not success then
        -- Ultimate fallback
        fontString:SetFont(FALLBACK_FONT, fontSize, actualOutline)
    end
    
    -- Apply or clear shadow
    if useShadow then
        -- Get shadow settings from current db (party or raid mode)
        local db
        if DF.GetDB then
            db = DF:GetDB()
        elseif DF.db then
            local mode = (DF.GUI and DF.GUI.SelectedMode) or "party"
            db = DF.db[mode]
        end
        local shadowX = db and db.fontShadowOffsetX or 1
        local shadowY = db and db.fontShadowOffsetY or -1
        local shadowColor = db and db.fontShadowColor or {r = 0, g = 0, b = 0, a = 1}
        fontString:SetShadowOffset(shadowX, shadowY)
        fontString:SetShadowColor(shadowColor.r or 0, shadowColor.g or 0, shadowColor.b or 0, shadowColor.a or 1)
    else
        fontString:SetShadowOffset(0, 0)
    end
    
    return success
end


-- ============================================================
-- GLOBAL (account-wide) DEFAULTS
-- Not per-profile. Lives at DandersFramesDB_v2.global.
-- ============================================================

DF.GlobalDefaults = {
    notifyOutdated = true,
    -- How the settings pages' explainer banners start: "show", "fold" (as their
    -- icon chip) or "off". Account-wide: it is about learning the window, not a
    -- profile's look. Shown by default so a new user meets them.
    pageTips = "show",
    -- The one-line greeting printed at login. Account-wide like its Notifications
    -- sibling above: it is chat chrome, not a per-profile visual. Default ON so a
    -- new user still learns `/df` exists; anyone who already knows can silence it.
    showLoginMessage = true,
    -- Colour picker. Account-wide, not per-mode: "use DF's picker" is a UI-chrome
    -- preference with no party/raid meaning, and the hooks that consume it are
    -- installed once for the whole session.
    --   colorPickerOverride       -- DF's own colour swatches use DF's picker
    --   colorPickerGlobalOverride -- every OTHER addon's picker becomes DF's too
    colorPickerOverride = true,
    colorPickerGlobalOverride = false,
    -- Aura duration-text update rate (buff/debuff/defensive rows + Aura Designer).
    -- Stored as a raw key; the mapping to the native binding's updateInterval seconds
    -- lives in Features/Auras.lua (DF:GetAuraDurationUpdateInterval): SMOOTH = 0.1,
    -- PERFORMANCE = 1.0, NORMAL = emit nothing (Blizzard's own default cadence —
    -- behavior-neutral, since the C-side default value is undocumented).
    auraDurationUpdateInterval = "NORMAL",
    -- Colour-by-time breakpoints (account-wide; shared by the buff/debuff/defensive rows
    -- AND the Aura Designer indicators — they all key off the same duration formatter). Each
    -- stop applies its colour to remaining durations AT OR ABOVE its threshold (seconds); the
    -- highest threshold <= remaining wins, so threshold 0 is the base band. The default is a
    -- low "warn on expiry" ladder tuned for the common case (short HoTs, ~15-30s): a fresh
    -- HoT reads green and only ramps hot in its final seconds. Editable on the Colours page.
    durationColorByTimeBreakpoints = {
        -- Vivid traffic-light: brighter and more saturated than the softened set — clearer at
        -- a glance in combat without going pure-primary neon. Keep in sync with
        -- DEFAULT_DURATION_BREAKPOINTS (Features/Auras.lua) so "Reset to Default" and the engine
        -- fallback agree. Hex: 5fe05f/ffd23d/ff9838/f75555.
        -- 9/6/3 on the strip's 12s preview domain = EVEN QUARTERS, the same bar the percent
        -- ramp's 75/50/25 draws — flipping the Colours-page tabs shows one identical default.
        { threshold = 9, color = { r = 0.373, g = 0.878, b = 0.373 } },  -- green  (fresh / healthy, >=9s)
        { threshold = 6, color = { r = 1.0,   g = 0.824, b = 0.239 } },  -- gold   (6-9s)
        { threshold = 3, color = { r = 1.0,   g = 0.596, b = 0.22  } },  -- orange (3-6s)
        { threshold = 0, color = { r = 0.969, g = 0.333, b = 0.333 } },  -- red    (<3s, about to fall off)
    },
    -- PERCENT ramp for duration TEXT. Thresholds are PERCENT OF TOTAL REMAINING (0-100),
    -- so every aura tells the same relative story regardless of length — a 30-minute raid
    -- buff ramps exactly like a 6-second HoT, which a seconds ladder can never do (a long
    -- buff sits in the "fresh" band essentially forever). Same "highest threshold <=
    -- remaining wins" rule as the seconds ramp above.
    durationColorByPercentBreakpoints = {
        -- Same vivid traffic-light palette as the seconds ladder, spread over the whole
        -- life of the aura. Keep in sync with DEFAULT_PERCENT_BREAKPOINTS (Features/Auras.lua).
        -- 75/50/25 = EVEN QUARTERS, mirroring the seconds ladder's 9/6/3 on its 12s
        -- preview domain — the two default bars are identical.
        { threshold = 75, color = { r = 0.373, g = 0.878, b = 0.373 } },  -- green  (>=75% left)
        { threshold = 50, color = { r = 1.0,   g = 0.824, b = 0.239 } },  -- gold   (50-75%)
        { threshold = 25, color = { r = 1.0,   g = 0.596, b = 0.22  } },  -- orange (25-50%)
        { threshold = 0,  color = { r = 0.969, g = 0.333, b = 0.333 } },  -- red    (<25%, about to fall off)
    },
    -- ============================================================
    -- HOW the duration-text ramp is READ (account-wide, Colours page)
    -- ============================================================
    -- The ramp's colours and the way they're read belong together, so both live here
    -- rather than on each aura page — a row only carries an on/off. Text supports all
    -- four combinations; the expiry border/tint supports only stepped (see below).
    durationTextColorSmooth = true,        -- true = blend between stops, false = snap to the stop at or below
    durationTextColorScale  = "PERCENT",   -- "PERCENT" | "SECONDS" — which ramp text reads
    -- The expiry BORDER/TINT reveal has NO ramp of its own -- it reads the two above, the same
    -- lists the duration text uses, picked by the reveal's own per-indicator unit
    -- (expiryAlertThresholdUnit). One set of colours for "time is running out".
    -- The reveal cannot BLEND between them: its colours are baked into |T inline-texture
    -- escapes, and inline textures IGNORE the fontstring vertex colour the smooth curve writes
    -- (probe-verified). So durationTextColorSmooth above is text-only by nature.
    -- A stop at or above an indicator's Alert Below threshold never renders -- the reveal does
    -- not exist up there, the same way a text stop past the aura's duration never shows.
    -- /df debug cbt lists the affected stops per indicator.
}

-- ============================================================
-- DEFAULT SETTINGS (exported from profile v2.9.8)
-- ============================================================

-- Shared default dispel-type palette (the game colours). One source of truth for
-- the db colour defaults below, the test/OOR fallbacks (Features/Dispel.lua) and
-- the custom-colour resolver (Frames/Colors.lua). Enrage defaults to Bleed's red;
-- both get their own picker so they can be told apart.
DF.DispelDefaultColors = {
    Magic   = { r = 0.2, g = 0.6, b = 1.0 },
    Curse   = { r = 0.6, g = 0.0, b = 1.0 },
    Disease = { r = 0.6, g = 0.4, b = 0.0 },
    Poison  = { r = 0.0, g = 0.6, b = 0.0 },
    Bleed   = { r = 0.8, g = 0.0, b = 0.0 },
    Enrage  = { r = 0.8, g = 0.0, b = 0.0 },   -- shares Bleed's red
    None    = { r = 0.0, g = 0.0, b = 0.0 },   -- None / Physical (icon border only)
}

DF.PartyDefaults = {
    -- Global Font Shadow Settings (applies when outline is SHADOW)
    fontShadowOffsetX = 1,
    fontShadowOffsetY = -1,
    fontShadowColor = {r = 0, g = 0, b = 0, a = 1},

    -- Absorb Bar
    absorbBarAnchor = "TOPRIGHT",
    absorbBarAttachedClampMode = 1,   -- no control: Missing Health is the only value (DF:MigrateAbsorbClampMode)
    absorbBarBackgroundColor = {r = 0, g = 0, b = 0, a = 1},
    absorbBarBreakout = 0,   -- % of the bar's length the shield may draw past its end (Attached only)
    absorbBarBlendMode = "BLEND",
    absorbBarColor = {r = 0, g = 0.83529418706894, b = 1, a = 0.80208319425583},
    absorbBarFrameLevel = 11,
    absorbBarHeight = 7,
    absorbBarMode = "ATTACHED_OVERFLOW",
    absorbBarOrientation = "HORIZONTAL",
    absorbBarOverlayReverse = false,
    absorbBarOvershieldAlpha = 0.8,
    absorbBarOvershieldColor = nil,
    absorbBarOvershieldReverse = false,
    absorbBarOvershieldStyle = "SPARK",
    absorbBarReverse = false,
    absorbBarShowOvershield = false,
    -- DF Absorb V1. Stored as the PATH, which is what LSM registers the display name against
    -- and what every other texture default in this file holds.
    -- ☠ The ".png" is REQUIRED: PNG paths do not resolve without their extension, and
    -- DF.TILED_BAR_TEXTURES is keyed by this exact string -- drop it and the texture both
    -- fails to load and stops tiling.
    absorbBarTexture = "Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V1.png",
    absorbBarWidth = 46,
    absorbBarX = 0,
    absorbBarY = 0,

    -- AFK Icon
    afkIconAlpha = 0.8,
    afkIconAnchor = "CENTER",
    afkIconEnabled = true,
    afkIconFrameLevel = 30,
    afkIconHideInCombat = true,
    afkIconScale = 0.7,
    afkIconShowText = false,
    afkIconShowTimer = true,
    afkIconText = "AFK",
    afkIconTextColor = {r = 1, g = 0.5, b = 0, a = 1},
    afkIconTimerColor = {r = 1, g = 0.5, b = 0, a = 1},
    -- afkIconTimerFont intentionally unset: the timer inherits the global status-icon font.
    -- ApplyTimerTextSettings LEFT-justifies the countdown (the changing seconds sit on the
    -- right with nothing to push), so it does not wobble; a monospace font is still selectable
    -- for perfectly zero movement.
    afkIconTimerFontSize = 16,
    afkIconTimerX = 0,
    afkIconTimerY = 1,
    afkIconX = 0,
    afkIconY = 0,

    -- Aggro Highlight
    aggroColorHighThreat = {r = 1, g = 1, b = 0.47},
    aggroColorHighestThreat = {r = 1, g = 0.6, b = 0},
    aggroColorTanking = {r = 1, g = 0, b = 0},
    -- ☠ DEFAULTS ARE THE OLD HARDCODED CONSTANTS (Features/Auras... Highlights.lua's
    -- HIGHLIGHT_LEVEL = { Aggro = 75, Hover = 76, Selection = 77 }), so no existing frame
    -- moves. They sit high on purpose: highlights draw at the PERIMETER, so clearing the
    -- default stack costs nothing in readability. The per-element sliders run 0-100, so an
    -- element can still be pushed above a highlight -- the leader icon ships at 80 doing
    -- exactly that, because a crown on the frame edge was being crossed by the border.
    aggroHighlightFrameLevel = 75,
    aggroHighlightAlpha = 0.7500000596046448,
    aggroHighlightInset = 0,
    aggroHighlightMode = "GLOW",
    aggroHighlightThickness = 1,
    aggroOnlyTanking = false,
    aggroHideOnTanks = false,
    aggroUseCustomColors = false,

    -- Anchor/Position
    -- ☠ (Removed) anchorPoint = "CENTER". Seeded here, written twice in
    -- Frames/Position.lua and carried in profile export, but READ NOWHERE -- every
    -- SetPoint that would use it passes the literal "CENTER". It was a setting in
    -- name only: editing it in SavedVariables did nothing. anchorX / anchorY are
    -- read and stay.
    anchorX = 0,
    anchorY = -325,
    -- The DandersMover position RECORD. { point, x, y, anchor } — the shape the lib
    -- reads and mutates in place, and what DF:GetPositionRecord / UpdateContainerPosition
    -- read. anchorX/anchorY above are kept as a WRITE-THROUGH MIRROR for this minor:
    -- 30+ resident readers still take the scalars, and the auto-layout override system
    -- can only override top-level SCALAR keys (a table-valued override is invisible to
    -- the raid overlay proxy's __newindex, so it would read stale and lose writes).
    -- DF:SetPositionRecord is the single funnel that keeps the two in step.
    -- ⚠ The raid value differs; it is supplied by RAID_DEFAULT_OVERRIDES at the bottom
    -- of this file, NOT by a second copy here (DF.RaidDefaults is generated).
    position = { point = "CENTER", x = 0, y = -325 },

    -- Background
    backgroundClassAlpha = 1,
    backgroundColor = {r = 0.5137255191802979, g = 0.5137255191802979, b = 0.5137255191802979, a = 0.7531240582466125},
    backgroundColorMode = "CUSTOM",
    backgroundMode = "BACKGROUND",
    backgroundTexture = "Interface\\AddOns\\DandersFrames\\Media\\DF_Minimalist",
    missingHealthClassAlpha = 0.8,
    missingHealthColor = {r = 0.5, g = 0, b = 0, a = 0.8},
    missingHealthColorHigh = {r = 0.05098039656877518, g = 1, b = 0, a = 1},
    missingHealthColorHighUseClass = false,
    missingHealthColorHighWeight = 1,
    missingHealthColorLow = {r = 1, g = 0, b = 0, a = 1},
    missingHealthColorLowUseClass = false,
    missingHealthColorLowWeight = 2,
    missingHealthColorMedium = {r = 1, g = 1, b = 0, a = 1},
    missingHealthColorMediumUseClass = false,
    missingHealthColorMediumWeight = 2,
    -- The missing-health bar runs the same stop model, read through the same
    -- BuildColorStops with this prefix. See the healthColorStops note for the shape and
    -- for why the legacy stage keys are still here.
    missingHealthColorStops = {
        { threshold = 0,   color = {r = 1, g = 0, b = 0, a = 1}, useClass = false },
        { threshold = 50,  color = {r = 1, g = 1, b = 0, a = 1}, useClass = false },
        { threshold = 100, color = {r = 0.05098039656877518, g = 1, b = 0, a = 1}, useClass = false },
    },
    missingHealthColorMode = "CUSTOM",
    missingHealthGradientAlpha = 0.8,
    missingHealthTexture = "Interface\\AddOns\\DandersFrames\\Media\\DF_Minimalist",

    -- Frame Border (canonical "frame" prefix; CreateBorderControls + BuildSpec
    -- convention. Existing user configs with legacy keys (`borderSize`,
    -- `showFrameBorder`, `borderClassColor`, etc.) are migrated to these via
    -- DF:MigrateFrameBorderKeys on db load.)
    -- (No frameBorderAnimation* keys: the Frame Border is structural chrome, not an
    -- alert surface, so it deliberately has no animation control — see the include
    -- table in Options.lua. The keys were only ever a by-product of the shared border
    -- key scheme; no UI could set them and BuildSpec always read "NONE".)
    frameBorderBlendMode = "BLEND",
    frameBorderColor = {r = 0, g = 0, b = 0, a = 1},
    frameBorderGradientDirection = "HORIZONTAL",
    frameBorderGradientEnabled = false,
    frameBorderGradientEndColor = {r = 0.5, g = 0.5, b = 0.5, a = 1},
    frameBorderGradientStartColor = {r = 0, g = 0, b = 0, a = 1},
    frameBorderInset = 0,
    frameBorderOffsetX = 0,
    frameBorderOffsetY = 0,
    frameBorderShadowColor = {r = 0, g = 0, b = 0, a = 0.8},
    frameBorderShadowEnabled = false,
    frameBorderShadowOffsetX = 1,
    frameBorderShadowOffsetY = -1,
    frameBorderShadowSize = 1,
    frameBorderSize = 1,
    frameBorderStyle = "SOLID",
    frameBorderTexture = "SOLID",
    frameBorderUseClassColor = false,
    frameShowBorder = true,

    -- ColorSource: which colour-resolver feeds the frame border. Replaces the
    -- legacy frameBorderUseClassColor / UseRoleColor booleans (migrated on
    -- db load by DF:MigrateFrameBorderKeys).
    frameBorderColorSource = "STATIC",
    -- Alpha slider used when ColorSource is CLASS or ROLE — the resolver
    -- supplies RGB and this slider supplies alpha, since the picker (which
    -- normally carries alpha) is hidden in those modes.
    -- Role colours live at profile level (DF.db.roleColors), managed from the
    -- Display → Colors page. DF:MigrateRoleBorderColors seeds defaults at the
    -- profile level on first load; per-mode defaults intentionally absent.

    -- Boss Debuffs

    -- Buff settings
    buffAlpha = 1,
    buffAnchor = "BOTTOMRIGHT",
    buffShowBorder = true,
    buffBorderInset = 0,
    buffBorderSize = 1,
    -- Canonical border toolkit: plugs into BuildSpec + CreateBorderControls.
    -- Colour alpha 0.8 preserves the legacy opacity.
    buffBorderColor = {r = 0, g = 0, b = 0, a = 0.8},
    buffBorderStyle = "SOLID",
    buffBorderTexture = "SOLID",
    buffBorderBlendMode = "BLEND",
    buffBorderOffsetX = 0,
    buffBorderOffsetY = 0,
    buffBorderGradientStartColor = {r = 0, g = 0, b = 0, a = 1},
    buffBorderGradientEndColor = {r = 0.5, g = 0.5, b = 0.5, a = 1},
    buffBorderGradientDirection = "HORIZONTAL",
    buffBorderShadowEnabled = false,
    buffBorderShadowColor = {r = 0, g = 0, b = 0, a = 0.8},
    buffBorderShadowSize = 1,
    buffBorderShadowOffsetX = 1,
    buffBorderShadowOffsetY = -1,
    buffDeduplicateDefensives = true,
    buffDurationAnchor = "CENTER",
    buffDurationColor = {r = 1, g = 1, b = 1},
    -- Colour-by-time is a plain ON/OFF here. HOW it reads (smooth vs stepped, percent vs
    -- seconds) and the colours themselves are account-wide on the Colours page — the mode
    -- is a property of the ramp, not of this row (see durationTextColorSmooth below).
    buffDurationColorByTime = true,
    buffDurationHideAboveEnabled = false,
    buffDurationHideAboveThreshold = 10,
    buffDurationHideOnPermanent = true,   -- no timer text on permanent (duration-0) auras
    -- Native 12.1 max-TOTAL-duration filter (candidateFilters.maxDuration); minutes.
    buffMaxDurationEnabled = false,
    buffMaxDurationMinutes = 5,
    -- Hide duration-0 auras (max-finite maxDuration; Hide Long Buffs subsumes it)
    buffHidePermanent = false,
    buffDurationFont = "DF Roboto SemiBold",
    buffDurationFormat = "NUMBER",
    buffDurationOutline = "SHADOW;OUTLINE",
    buffDurationScale = 1.2000000476837,
    buffDurationX = 0,
    buffDurationY = 2,
    -- Duration bar (12.1 factory rows): a strip below/above each icon that
    -- drains with the aura's remaining time (native SetDurationBar fill —
    -- render-side, works on secret auras). Geometry (position/height/gap) is
    -- structural (layout reservation); texture/colours restyle in place.
    buffDurationBarEnabled = false,
    buffDurationBarPosition = "BOTTOM",       -- "BOTTOM" / "TOP"
    buffDurationBarHeight = 4,
    buffDurationBarGap = 1,
    buffDurationBarColorMode = "STATIC",      -- STATIC / DF / DFSTOPS / CLASSIC (see BuildDurationBarSpec)
    buffDurationBarTexture = "Interface\\AddOns\\DandersFrames\\Media\\DF_Minimalist",
    buffDurationBarColor = {r = 0.2, g = 0.9, b = 0.3, a = 1},
    buffDurationBarBGColor = {r = 0, g = 0, b = 0, a = 0.8},
    buffDurationBarReverseFill = false,
    -- Pandemic (12.1 PTR 8): the GAME's refresh window — lit while a refresh would
    -- clip nothing, roughly the last 30% of the base duration. Deliberately has no
    -- threshold setting of any kind: the window is per spell and Blizzard's to define
    -- (Features/Pandemic.lua). Off by default; only refreshable auras ever light.
    buffPandemicEnabled = false,
    buffPandemicMode = "BORDER",              -- BORDER / TINT
    -- Flash: a looping alpha pulse on the whole cue. Creation-frozen (the animation is
    -- built and played in the secure init pass), so both keys are structural.
    buffPandemicFlash = false,
    buffPandemicFlashSpeed = 1,               -- seconds per dim-and-back cycle (0.2-3)
    -- TINT: a solid wash over the icon.
    buffPandemicTintColor = {r = 0.2, g = 1, b = 0.2, a = 1},
    buffPandemicTintAlpha = 0.4,
    buffPandemicTintInset = 0,                -- +inward, -outward halo (DF.Border convention)
    -- BORDER: a real DF.Border, keyed the standard way (prefix .. "Border*") so
    -- DF.Border:BuildSpec and GUI:CreateBorderControls both drive it with no special case.
    -- ☠ SEED THE WHOLE SET, not just the keys the default style uses. CreateBorderControls
    -- builds every control it was opted into regardless of the current Style, and an unset key
    -- renders as a dropdown reading "nil" or a slider with an empty value box. Values mirror
    -- the AD icon card's Border block so a pandemic ring opens on the same numbers.
    buffPandemicShowBorder = true,            -- the Pandemic Enable toggle is the real master
    buffPandemicBorderStyle = "SOLID",
    buffPandemicBorderSize = 2,
    buffPandemicBorderInset = 0,
    buffPandemicBorderOffsetX = 0,
    buffPandemicBorderOffsetY = 0,
    buffPandemicBorderColor = {r = 0.2, g = 1, b = 0.2, a = 1},
    buffPandemicBorderBlendMode = "BLEND",
    -- ☠ "SOLID", like all eleven sibling <prefix>BorderTexture defaults, and NOT
    -- a texture path. GetBorderList() is keyed by LibSharedMedia NAME, so a path
    -- is not a key in it: the dropdown could not label it and fell back to
    -- printing the raw path, and GetBorderTexturePath could not fetch it either,
    -- so the border drew nothing. This one shipped a STATUSBAR path besides --
    -- DF_Minimalist is registered as a bar texture, never as a border.
    buffPandemicBorderTexture = "SOLID",
    buffPandemicBorderGradientStartColor = {r = 0, g = 0, b = 0, a = 1},
    buffPandemicBorderGradientEndColor = {r = 0.5, g = 0.5, b = 0.5, a = 1},
    buffPandemicBorderGradientDirection = "HORIZONTAL",
    buffPandemicBorderShadowEnabled = false,
    buffPandemicBorderShadowColor = {r = 0, g = 0, b = 0, a = 0.8},
    buffPandemicBorderShadowSize = 1,
    buffPandemicBorderShadowOffsetX = 1,
    buffPandemicBorderShadowOffsetY = -1,

    -- Aura Source Mode

    -- Direct Mode: Buff Filters
    directBuffShowAll = false,                -- Show all buffs (ignores sub-filters)
    directBuffOnlyMine = true,               -- Restrict all buff filters to player-cast only
    buffFilterSelection = {
        -- Raid Buffs came off the default with the v5 spell DB: they are permanent
        -- always-on auras that only ever occupied icon slots. Existing profiles keep
        -- whatever they had -- see the _buffPresetBaselineV1 migration in Core.lua,
        -- which only ADDS the three new presets and never removes one.
        presets = { healing = true, raidDefensives = true, offensiveCooldowns = true, powerExternals = true },
        customs = {},
        uncategorised = false,
    },
    defensiveFilterSelection = {
        presets = { defensives = true, externalDefensives = true },
        customs = {},
        uncategorised = false,
    },
    directBuffSortOrder = "TIME",             -- "DEFAULT" / "TIME" / "NAME"
    directBuffSortMineFirst = false,          -- Own auras before others' (TIME/NAME sorts; DEFAULT is already mine-first)
    directBuffSortReverse = false,            -- Reverse the sort direction

    -- Direct Mode: Debuff Filters
    directDebuffShowAll = true,               -- Show all debuffs (DEFAULT ON — Blizzard's category tokens miss untagged debuffs even with all enabled, so "all" is the only complete option; category mode stays available)
    debuffDeduplicateDesigner = true,         -- Hide debuffs an Aura Designer group already shows (was silent+unconditional pre-5.0; now a visible toggle, and it finally applies in Show All mode too)
    debuffFilterBoss = true,                  -- Boss debuffs (native isBossAura)
    debuffFilterRole = true,                  -- Role debuffs (native isRoleAura)
    debuffFilterPriority = true,              -- Priority debuffs (native isPriorityAura)
    debuffFilterCrowdControl = true,          -- Crowd control (CROWD_CONTROL token)
    debuffFilterRaid = false,                 -- Other raid-flagged debuffs (RAID token)
    debuffFilterDispellable = true,           -- Dispellable debuffs (mode below)
    -- Non-player debuffs (isFromPlayerOrPlayerPet = false — see BuildDirectDebuffFilters).
    -- ☠ DEFAULTS OFF. Every other category here is a filter over what already renders, but
    -- this one ADDS a record, so defaulting it on would put new icons on every existing
    -- user's frames the moment they updated.
    debuffFilterNonPlayer = false,
    -- IMPORTANT DEBUFF HIGHLIGHT. Boss/role and priority auras already render as their
    -- OWN aura groups (keys "bossrole"/"priority" in BuildDirectDebuffFilters) and those
    -- groups are declared first, so they already lead the row. These keys style them.
    -- Membership of the group IS the "is this important" test — nothing reads aura data,
    -- which is what makes this expressible at all under the 12.1 secret rules.
    -- ON by default from v5: the aura row is rebuilt on this lane anyway, so there is no
    -- established look to preserve, and a boss/priority debuff standing out is the
    -- behaviour most users would pick. Off is one tick away on the Debuffs page.
    debuffImportantHighlight = true,          -- master toggle for the treatment below
    debuffImportantScale = 1.25,              -- icon size step for important debuffs (1 = same as the rest)
    debuffImportantBadge = true,              -- corner "!" badge
    -- 12, not 10: at 10 the "!" mark lands ~1.5px wide and reads as a
    -- smudge no matter how heavy the art is — the floor is the disc diameter, not the glyph.
    -- ⚠ Two render-side fallbacks mirror this (Features/Auras.lua, Frames/AuraContainer.lua).
    debuffImportantBadgeSize = 12,            -- badge diameter in px (centred inside the corner, inset by size/4)
    debuffImportantBadgePoint = "TOPRIGHT",   -- which icon corner the badge sits on
    debuffImportantBadgeX = 0,                -- nudge from that corner (ADDED to the default inward inset)
    debuffImportantBadgeY = 0,
    debuffImportantBadgeColor = {r = 1, g = 0.616, b = 0.18, a = 1},   -- disc
    debuffImportantMarkColor = {r = 0.08, g = 0.055, b = 0.024, a = 1}, -- the "!" itself
    -- Debuff blacklist: hide these non-secret debuffs from the debuff row (12.1
    -- excludeSpellIDs, friendly-safe -- NeverSecret only). Buffs are NOT here by design --
    -- they are opt-in via the Filter Designer.
    -- ⚠ EVERY entry in DF.AuraBlacklist.DebuffSpells, blacklisted out of the box: every spell
    -- in that catalog is there BECAUSE it is a nuisance with no combat value on a party frame
    -- (the post-Lust family, Deserters, Ride Along, Challenger's Burden).
    --
    -- ☠ Keep this in step with AuraBlacklist/Config.lua. A catalog entry missing here simply
    -- ships visible, which is silent -- nothing checks that the two agree, and the UI cannot
    -- tell an intentional omission from a forgotten one.
    debuffBlacklist = {
        [57724]  = true,  -- Sated
        [57723]  = true,  -- Exhaustion
        [80354]  = true,  -- Temporal Displacement
        [160455] = true,  -- Fatigued
        [95809]  = true,  -- Insanity
        [26013]  = true,  -- BG Deserter
        [71041]  = true,  -- Dungeon Deserter
        [427490] = true,  -- Ride Along Available
        [447959] = true,  -- Ride Along Active
        [447960] = true,  -- Ride Along Inactive
        [206151] = true,  -- Challenger's Burden
    },
    directDebuffDispellableMode = "PLAYER",  -- "PLAYER" (dispellable by me) / "ALL" (native DISPELLABLE token). "ANY" is a retired legacy value: same token as ALL, dropdown row removed; Core.lua rewrites stored ones and the engine still accepts strays from imports.
    debuffMaxDurationEnabled = false,         -- Hide long debuffs
    debuffMaxDurationMinutes = 5,             -- ... threshold (base duration)
    debuffMaxDurationKeepImportant = true,    -- ... but keep Boss/Role/Priority visible
    debuffMaxDurationUnit = "MINUTES",        -- ... "SECONDS" reads debuffMaxDurationSeconds instead
    debuffMaxDurationSeconds = 5,
    debuffHidePermanent = false,              -- Hide debuffs with no duration
    -- Hide column: never show these, whatever the categories (or All Debuffs) pick.
    debuffHideBoss = false,
    debuffHideRole = false,
    debuffHidePriority = false,
    debuffHideCrowdControl = false,
    debuffHideRaid = false,
    debuffHideDispellable = false,            -- follows directDebuffDispellableMode
    debuffHideNonPlayer = false,              -- keeps only debuffs a player or pet cast
    debuffHidePlayer = false,                 -- hides debuffs any player or pet cast
    debuffFilterPlayer = false,               -- From Any Player (isFromPlayerOrPlayerPet = true)
    debuffFilterMine = false,                 -- Cast By You (PLAYER token)
    debuffHideMine = false,
    -- Later Show categories (IMPORTANT, RAID_IN_COMBAT, RAID_PLAYER_DISPELLABLE tokens,
    -- then per-type dispel picks) and their Hide twins. All off: no change.
    debuffFilterImportant = false,
    debuffFilterRaidInCombat = false,
    debuffFilterMagic = false,
    debuffFilterCurse = false,
    debuffFilterPoison = false,
    debuffFilterDisease = false,
    debuffFilterBleed = false,
    debuffHideImportant = false,
    debuffHideRaidInCombat = false,
    debuffHideMagic = false,
    debuffHideCurse = false,
    debuffHidePoison = false,
    debuffHideDisease = false,
    debuffHideBleed = false,
    directDebuffSortOrder = "TIME",           -- "DEFAULT" / "TIME" / "NAME"
    directDebuffSortMineFirst = false,        -- Own auras before others' (TIME/NAME sorts; DEFAULT is already mine-first)
    directDebuffSortReverse = false,          -- Reverse the sort direction

    buffGrowth = "LEFT_UP",
    buffHideSwipe = false,
    buffMax = 4,
    -- -3 / 6. Mirrors the debuff row's +3 / 6 -- the buff row grows LEFT and the debuff row
    -- RIGHT, so equal-and-opposite X insets sit them symmetrically about the frame. Change
    -- one, change the other.
    buffOffsetX = -3,
    buffOffsetY = 6,
    buffPaddingX = 2,
    buffPaddingY = 2,
    buffScale = 1,
    buffShowDuration = true,
    buffSize = 20,
    buffStackAnchor = "BOTTOMRIGHT",
    buffStackColor = {r = 1, g = 0.82, b = 0},
    buffStackFont = "DF Roboto SemiBold",
    buffStackOutline = "SHADOW;OUTLINE",
    buffStackScale = 1,
    buffStackX = 3,
    buffStackY = -2,
    -- CASTER NAME (12.1.5's SetCasterName). Default OFF: it is the only aura text that
    -- can be as wide as the icon, so turning it on for everyone would be a layout change
    -- nobody asked for. Class colours default ON because that is what makes the name
    -- readable at a glance; realm names default OFF for the same width reason.
    buffCasterName = false,
    buffCasterRealm = false,
    buffCasterClassColor = true,
    buffCasterAnchor = "BOTTOM",
    buffCasterColor = {r = 1, g = 1, b = 1},
    buffCasterFont = "DF Roboto SemiBold",
    buffCasterOutline = "SHADOW;OUTLINE",
    buffCasterScale = 1,
    buffCasterX = 0,
    buffCasterY = -12,
    buffWrap = 2,
    showBuffs = true,

    -- Class Color
    classColorAlpha = 1,
    -- colorPickerOverride / colorPickerGlobalOverride moved to GlobalDefaults
    -- (account-wide). They were never per-mode in practice — both hooks only ever
    -- read db.party — so a raid-tab tick saved a value nothing read.
    -- DF:MigrateColorPickerToGlobal carries the old per-mode values forward.

    -- Dead/Fade Settings
    fadeDeadAuras = 1,
    fadeDeadBackground = 1,
    fadeDeadBackgroundColor = {r = 1, g = 0, b = 0, a = 1},
    fadeDeadFrames = true,
    fadeDeadHealthBar = 1,
    fadeDeadIcons = 1,
    fadeDeadName = 1,
    fadeDeadPowerBar = 0,
    fadeDeadStatusText = 1,
    fadeDeadUseCustomColor = false,

    -- Health threshold fading (fade when health above threshold)
    healthFadeEnabled = false,
    healthFadeAlpha = 0.5,
    healthFadeThreshold = 100,
    healthFadeRevealsFrame = false,   -- below the threshold, show through Frame Fade (DF:GetFrameRevealAlpha)
    hfCancelOnDispel = true,

    -- Unhealable fading (Spirit of Redemption): a cover over the frame while the aura is up
    fadeUnhealableEnabled = false,
    fadeUnhealableAlpha = 0.4,
    fadeUnhealableColor = {r = 0.05, g = 0.05, b = 0.05},

    -- Debuff settings
    debuffAlpha = 1,
    debuffAnchor = "BOTTOMLEFT",
    debuffBorderColorBleed = {r = 1, g = 0, b = 0},
    debuffBorderColorByType = true,
    debuffBorderColorCurse = {r = 0.6, g = 0, b = 1},
    debuffBorderColorDisease = {r = 0.6, g = 0.4, b = 0},
    debuffBorderColorMagic = {r = 0.2, g = 0.6, b = 1},
    debuffBorderColorPoison = {r = 0, g = 0.6, b = 0},
    debuffShowBorder = true,
    debuffDispelRingInset = 0,      -- native dispel ring: + outward halo / - inward (matches icon Border Inset)
    -- Dispel symbol (colourblind aid): the engine writes the dispel-type letter into a
    -- DF-owned FontString (native SetDispelTypeText; zero aura reads). We pass our own
    -- customDispelTextMap, so it renders without WoW's colorblindMode CVar.
    -- ☠ NAME DIVERGENCE, DELIBERATE -- do not "tidy" these to match the label.
    -- These drive the feature the UI calls DISPEL TEXT: the two-letter dispel code
    -- (Ma/Po/Cu) on a debuff icon. The keys say Symbol after Blizzard's original API
    -- name (now SetDispelTypeText), and the UI followed the rename. Renaming the keys
    -- would need a migration over everyone's saved data plus import handling for the
    -- export strings already in the wild -- all for an internal name nobody sees.
    --
    -- ⚠ Not to be confused with the DISPEL SYMBOL on the dispel overlay -- the
    -- Magic/Curse/Poison glyph drawn on the FRAME. That one is keyed dispelIcon*.
    -- The two features diverge in opposite directions; that is not a mistake.
    debuffDispelSymbolAnchor = "CENTER",
    debuffDispelSymbolColor = {r = 1, g = 1, b = 1},
    debuffDispelSymbolEnabled = false,
    debuffDispelSymbolFont = "DF Roboto SemiBold",
    debuffDispelSymbolOutline = "SHADOW;OUTLINE",
    debuffDispelSymbolScale = 1,
    debuffDispelSymbolX = 0,
    debuffDispelSymbolY = 0,
    debuffDurationFormat = "NUMBER",
    debuffDurationColor = {r = 1, g = 1, b = 1},
    debuffStackColor = {r = 1, g = 0.82, b = 0},
    debuffBorderInset = 0,
    debuffBorderSize = 2,
    -- Canonical border toolkit (Stage 5.5 Phase 2).  Static colour, used when
    -- debuffBorderColorByType is OFF (the by-type system overrides when on).
    debuffBorderColor = {r = 0.8, g = 0, b = 0, a = 0.8},
    debuffBorderStyle = "SOLID",
    debuffBorderTexture = "SOLID",
    debuffBorderBlendMode = "BLEND",
    debuffBorderOffsetX = 0,
    debuffBorderOffsetY = 0,
    debuffBorderGradientStartColor = {r = 0, g = 0, b = 0, a = 1},
    debuffBorderGradientEndColor = {r = 0.5, g = 0.5, b = 0.5, a = 1},
    debuffBorderGradientDirection = "HORIZONTAL",
    debuffBorderShadowEnabled = false,
    debuffBorderShadowColor = {r = 0, g = 0, b = 0, a = 0.8},
    debuffBorderShadowSize = 1,
    debuffBorderShadowOffsetX = 1,
    debuffBorderShadowOffsetY = -1,
    debuffDurationAnchor = "CENTER",
    debuffDurationColorByTime = false,
    debuffDurationHideAboveEnabled = false,
    debuffDurationHideAboveThreshold = 10,
    debuffDurationHideOnPermanent = true,   -- no timer text on permanent (duration-0) auras
    debuffDurationFont = "DF Roboto SemiBold",
    debuffDurationOutline = "SHADOW;OUTLINE",
    debuffDurationScale = 1,
    debuffDurationX = 0,
    debuffDurationY = 0,
    -- Duration bar (12.1 factory rows) — see the buff block above.
    debuffDurationBarEnabled = false,
    debuffDurationBarPosition = "BOTTOM",     -- "BOTTOM" / "TOP"
    debuffDurationBarHeight = 4,
    debuffDurationBarGap = 1,
    debuffDurationBarColorMode = "STATIC",
    debuffDurationBarTexture = "Interface\\AddOns\\DandersFrames\\Media\\DF_Minimalist",
    debuffDurationBarColor = {r = 0.2, g = 0.9, b = 0.3, a = 1},
    debuffDurationBarBGColor = {r = 0, g = 0, b = 0, a = 0.8},
    debuffDurationBarReverseFill = false,
    debuffGrowth = "RIGHT_UP",
    debuffHideSwipe = false,
    debuffMax = 5,
    -- 3 / 6. The mirror of buffOffsetX/Y — see the note
    -- there. Y was one off the buff row, which read as the two rows sitting at slightly
    -- different heights.
    debuffOffsetX = 3,
    debuffOffsetY = 6,
    debuffPaddingX = 2,
    debuffPaddingY = 2,
    debuffScale = 1,
    debuffShowDuration = false,
    debuffSize = 20,
    debuffStackAnchor = "BOTTOMRIGHT",
    debuffStackFont = "DF Roboto SemiBold",
    debuffStackOutline = "SHADOW;OUTLINE",
    debuffStackScale = 1,
    debuffStackX = 0,
    debuffStackY = 0,
    -- CASTER NAME — see the buff twin above for why each default is what it is. This is
    -- the row where it earns its keep: "who put this on me" is a debuff question.
    debuffCasterName = false,
    debuffCasterRealm = false,
    debuffCasterClassColor = true,
    debuffCasterAnchor = "BOTTOM",
    debuffCasterColor = {r = 1, g = 1, b = 1},
    debuffCasterFont = "DF Roboto SemiBold",
    debuffCasterOutline = "SHADOW;OUTLINE",
    debuffCasterScale = 1,
    debuffCasterX = 0,
    debuffCasterY = -12,
    debuffWrap = 3,
    showDebuffs = true,

    -- Defensive Bar
    -- Grow = "From Center". The stored form is
    -- <direction>_<wrap>, so CENTER_DOWN keeps the row HORIZONTAL wrapping DOWN — the
    -- orientation and wrap of the old RIGHT_DOWN — and changes only where it grows from.
    defensiveBarGrowth = "CENTER_DOWN",
    defensiveBarMax = 4,
    defensiveBarSpacing = 2,
    defensiveBarWrap = 5,

    -- Duration bar (12.1 factory rows) — see the buff block above.
    defensiveDurationBarEnabled = false,
    defensiveDurationBarPosition = "BOTTOM",  -- "BOTTOM" / "TOP"
    defensiveDurationBarHeight = 4,
    defensiveDurationBarGap = 1,
    defensiveDurationBarColorMode = "STATIC",
    defensiveDurationBarTexture = "Interface\\AddOns\\DandersFrames\\Media\\DF_Minimalist",
    defensiveDurationBarColor = {r = 0.2, g = 0.9, b = 0.3, a = 1},
    defensiveDurationBarBGColor = {r = 0, g = 0, b = 0, a = 0.8},
    defensiveDurationBarReverseFill = false,

    -- Defensive Icon
    defensiveIconAnchor = "CENTER",
    defensiveIconBorderAnimationColor = {r = 0.95, g = 0.95, b = 0.32, a = 1},
    defensiveIconBorderAnimationCornerLength = 10,
    defensiveIconBorderAnimationFrequency = 0.25,
    defensiveIconBorderAnimationInset = 0,
    defensiveIconBorderAnimationLength = 8,
    defensiveIconBorderAnimationMask = false,
    defensiveIconBorderAnimationOffsetX = 0,
    defensiveIconBorderAnimationOffsetY = 0,
    defensiveIconBorderAnimationParticles = 8,
    defensiveIconBorderAnimationProcStart = false,
    defensiveIconBorderAnimationScale = 1,
    defensiveIconBorderAnimationSidesAxis = "HORIZONTAL",
    defensiveIconBorderAnimationThickness = 3,
    defensiveIconBorderAnimationType = "NONE",
    defensiveIconBorderBlendMode = "BLEND",
    defensiveIconBorderColor = {r = 0, g = 0.8, b = 0, a = 1},
    defensiveIconBorderColorSource = "STATIC",
    defensiveIconBorderGradientDirection = "HORIZONTAL",
    defensiveIconBorderGradientEnabled = false,
    defensiveIconBorderGradientEndColor = {r = 0, g = 0.4, b = 0.8, a = 1},
    defensiveIconBorderGradientStartColor = {r = 0, g = 0.8, b = 0, a = 1},
    defensiveIconBorderInset = 0,
    defensiveIconBorderOffsetX = 0,
    defensiveIconBorderOffsetY = 0,
    defensiveIconBorderShadowColor = {r = 0, g = 0, b = 0, a = 0.8},
    defensiveIconBorderShadowEnabled = false,
    defensiveIconBorderShadowOffsetX = 1,
    defensiveIconBorderShadowOffsetY = -1,
    defensiveIconBorderShadowSize = 1,
    defensiveIconBorderSize = 2,
    defensiveIconBorderStyle = "SOLID",
    defensiveIconBorderTexture = "SOLID",
    defensiveIconDurationAnchor = "CENTER",
    defensiveIconDurationColor = {r = 1, g = 1, b = 1},
    defensiveIconDurationColorByTime = false,
    defensiveIconDurationFont = "DF Roboto SemiBold",
    defensiveIconDurationHideOnPermanent = true,   -- no timer text on permanent (duration-0) auras
    defensiveIconDurationOutline = "SHADOW;OUTLINE",
    defensiveIconDurationScale = 1.4,
    defensiveIconDurationX = 0,
    defensiveIconDurationY = 0,
    defensiveIconEnabled = true,
    defensiveIconDurationFormat = "NUMBER",   -- NUMBER / SHORT / PERCENT (icon-sized formats)
    defensiveIconFrameLevel = 65,
    defensiveIconHideSwipe = false,
    defensiveIconScale = 1,
    defensiveIconShowBorder = true,
    defensiveIconShowDuration = true,
    -- Stack ("count") text on a defensive icon. Was a hardcoded 14pt table in
    -- Features/Auras.lua with no keys at all, so 12.1's three-digit stacks could not be
    -- shrunk — only the duration text could.
    -- ☠ These reproduce that fixed look EXACTLY: baseSize 14 × Scale 1 = 14pt.
    -- ☠ NO Font and NO Color key on purpose. Absent reads nil, and BuildSpec treats nil
    -- as "DF default font" / "don't touch the colour" — which is what the old table did
    -- by omitting them. Adding either default here would restyle every existing profile.
    defensiveIconStackAnchor = "BOTTOMRIGHT",
    -- ⚠ The house font at 0.7: a nil font resolves through SafeSetFont to FRIZQT__, not to a
    -- DF font. The scale half for profiles seeded at 1 rides the one-shot
    -- _defensiveStackRestyleV1 migration in Core.lua, because the backfill never overwrites a
    -- stored value.
    defensiveIconStackFont = "DF Roboto SemiBold",
    defensiveIconStackOutline = "OUTLINE",
    defensiveIconStackScale = 0.7,
    defensiveIconStackX = 2,
    defensiveIconStackY = -1,
    -- 26. ⚠ RAID keeps its own smaller value — see
    -- RAID_DEFAULT_OVERRIDES at the bottom of this file.
    defensiveIconSize = 26,
    defensiveIconX = 0,
    defensiveIconY = 0,
    defensiveSortOrder = "EXTERNALS",         -- "DEFAULT" / "TIME" / "EXTERNALS" (EXTERNALS = the shipped BigDefensive order)

    -- Dispel Overlay. Dispel-type colours come from the shared account palette
    -- DF.db.dispelColors (edited on the Colors page; defaults = the game palette),
    -- applied always — there is no game-vs-custom toggle (Reset on the Colors page
    -- restores the game colours). The debuff icon opts in via "Color by Dispel Type".
    dispelAnimate = false,
    dispelBorderAlpha = 1,
    dispelBorderInset = 0,
    dispelBorderSize = 2,
    dispelGradientAlpha = 1,
    dispelGradientBlendMode = "BLEND",
    dispelGradientDarkenAlpha = 0.40000000596046,
    dispelGradientDarkenEnabled = false,
    -- ☠ The dispel widget's band. 16 is what this was hardcoded to, so nothing moves.
    -- The slider governs the widget (ring + icons) and the FULL-FRAME wash, which rides
    -- one above it. "Show On Current Health Only" stays PINNED at frame+4 and the slider
    -- does not move it -- that mode's whole contract is sitting under reduced-max, absorb
    -- and heal prediction, and a slider there would let a profile silently re-create the
    -- bug the option was rewritten to fix. See DF:ResolveDispelGradientLevel.
    dispelOverlayFrameLevel = 16,
    dispelGradientOnCurrentHealth = true,
    dispelGradientSize = 0.5,
    dispelGradientStyle = "TOP",
    dispelIconAlpha = 1,
    dispelIconOffsetX = 0,
    dispelIconOffsetY = 0,
    dispelIconPosition = "TOPRIGHT",
    dispelIconSize = 20,
    dispelIconMax = 1,        -- dispel icon row: symbols per frame (1-5)
    dispelShowBorder = true,
    dispelShowGradient = true,
    dispelShowIcon = true,

    -- Unified dispel overlay (12.1 container-slot driven, Features/Dispel.lua)
    dispelOverlayEnabled = true,
    -- "Dispellable": 1 = By Me, 2 = All (Blizzard convention)
    dispelOverlayDispelType = 2,
    -- Per-type Hide: never light the overlay for these, whatever the mode (all off).
    dispelOverlayHideMagic = false,
    dispelOverlayHideCurse = false,
    dispelOverlayHidePoison = false,
    dispelOverlayHideDisease = false,
    dispelOverlayHideBleed = false,

    -- External Defensive

    -- Frame Dimensions & Layout
    frameHeight = 64,
    framePadding = 0,
    -- Keep Health Bar Inside Border: the health bar stops at the frame border's inner edge
    -- instead of running under it (DF:BarsInsideFrameBorder). Off = padding only, as before.
    healthInsideFrameBorder = false,
    frameSpacing = 1,
    frameScale = 1.0,
    frameWidth = 125,
    growDirection = "HORIZONTAL",
    growthAnchor = "CENTER",
    locked = true,
    permanentMover = false,
    permanentMoverActionLeft = "OPEN_SETTINGS",
    permanentMoverActionRight = "SWITCH_PROFILE",
    permanentMoverActionShiftLeft = "TOGGLE_TEST",
    permanentMoverActionShiftRight = "SWITCH_CC_PROFILE",
    permanentMoverAnchor = "RIGHT",
    permanentMoverAttachTo = "CONTAINER",
    permanentMoverColor = {r = 0.45, g = 0.45, b = 0.95},
    permanentMoverCombatColor = {r = 0.8, g = 0.15, b = 0.15},
    permanentMoverHeight = 60,
    permanentMoverHideInCombat = false,
    permanentMoverOffsetX = 20,
    permanentMoverOffsetY = 0,
    permanentMoverPullTimerDuration = 10,
    permanentMoverShowOnHover = false,
    permanentMoverWidth = 15,
    pixelPerfect = true,

    -- Group Labels
    groupLabelColor = {r = 1, g = 1, b = 1, a = 1},
    groupLabelEnabled = true,
    groupLabelFont = "DF Roboto SemiBold",
    groupLabelFontSize = 12,
    groupLabelFormat = "SHORT",
    groupLabelOffsetX = 0,
    groupLabelOffsetY = 5,
    groupLabelOutline = "SHADOW",
    groupLabelPosition = "START",

    -- (Removed) GUI State: guiHeight / guiScale / guiWidth. Settings-window
    -- geometry is account-wide machine state now -- DandersFramesDB_v2.windowState,
    -- reached via DF:GetWindowState. As per-profile DEFAULTS they actively caused
    -- a bug: a new profile is born from this table, so creating one silently
    -- reset the window's scale and size while the open window kept the old ones.

    -- Heal Absorb Bar
    healAbsorbBarAnchor = "BOTTOM",
    healAbsorbBarBackgroundColor = {r = 0, g = 0, b = 0, a = 0.4570315182209},
    healAbsorbBarBlendMode = "BLEND",
    healAbsorbBarColor = {r = 1, g = 0.25098040699959, b = 0.25098040699959, a = 0.77604186534882},
    healAbsorbBarHeight = 6,
    healAbsorbBarMode = "OVERLAY",
    healAbsorbBarOrientation = "HORIZONTAL",
    healAbsorbBarOverlayReverse = false,
    healAbsorbBarReverse = false,
    -- DF Absorb V1 — matching absorbBarTexture, since the two
    -- bars sit on the same health bar and read as one surface. See the note
    -- there about the required ".png".
    healAbsorbBarTexture = "Interface\\AddOns\\DandersFrames\\Media\\DF_Absorb_V1.png",
    healAbsorbBarWidth = 50,
    healAbsorbBarX = 0,
    healAbsorbBarY = -10,

    -- Heal Prediction
    healPredictionAllColor = {r = 0, g = 0.7, b = 0.4, a = 0.7},
    healPredictionAnchor = "CENTER",
    healPredictionBackgroundColor = {r = 0, g = 0, b = 0, a = 0.5},
    healPredictionBlendMode = "BLEND",
    healPredictionEnabled = true,
    -- ☠ UNDER THE ABSORB (+11) BY DESIGN: where the two overlap, the shield is the more
    -- important readout. See DF:ResolveHealPredictionBarLevel for the band around it.
    healPredictionBreakout = 0,   -- % of the bar's length heals may draw past its end
    healPredictionFrameLevel = 10,
    healPredictionHeight = 6,
    healPredictionMode = "OVERLAY",
    healPredictionMyColor = {r = 0, g = 0.8, b = 0.2, a = 0.7},
    healPredictionOrientation = "HORIZONTAL",
    healPredictionOthersColor = {r = 0, g = 0.5, b = 0.8, a = 0.7},
    healPredictionReverse = false,
    healPredictionShowMode = "MINE",
    healPredictionShowOverheal = false,
    -- DF Minimalist — matching every other DF bar fill.
    healPredictionTexture = "Interface\\AddOns\\DandersFrames\\Media\\DF_Minimalist",
    healPredictionWidth = 50,
    healPredictionX = 0,
    healPredictionY = 0,

    -- Health Bar & Text
    healthColor = {r = 0.5607843399047852, g = 0.7490196228027344, b = 0.1843137294054031, a = 1},
    healthColorHigh = {r = 0.05098039656877518, g = 1, b = 0, a = 1},
    healthColorHighUseClass = false,
    healthColorHighWeight = 1,
    healthColorLow = {r = 1, g = 0, b = 0, a = 1},
    healthColorLowUseClass = false,
    healthColorLowWeight = 2,
    healthColorMedium = {r = 1, g = 1, b = 0, a = 1},
    healthColorMediumUseClass = false,
    healthColorMediumWeight = 2,
    -- ★ THE GRADIENT, AS A STOP LIST. threshold is HEALTH PERCENT (0 = empty bar), so
    -- the list reads low-to-full. Any number of stops; the renderer interpolates
    -- between neighbours and holds the end colour outside the outermost pair.
    --
    -- ⚠ NEW PROFILES GET THESE THREE. An EXISTING profile does NOT -- it is converted
    -- from its Low/Medium/High + Weight keys by DF:MigrateHealthColorStops, and the
    -- shipped weights (Low 2 / Medium 2 / High 1) describe FIVE points, not three:
    -- red held to 25%, yellow at 50 held to 75, green at 100. That plateau shape is
    -- what upgrading users have been looking at, so the migration reproduces it rather
    -- than flattening everyone onto this cleaner ramp.
    --
    -- ☠ The Low/Medium/High/Weight keys above STAY. They are the migration's input and
    -- the fallback BuildColorStops reads for a profile the lazy migration has not
    -- reached yet -- deleting them would blank the gradient for exactly one login.
    healthColorStops = {
        { threshold = 0,   color = {r = 1, g = 0, b = 0, a = 1}, useClass = false },
        { threshold = 50,  color = {r = 1, g = 1, b = 0, a = 1}, useClass = false },
        { threshold = 100, color = {r = 0.05098039656877518, g = 1, b = 0, a = 1}, useClass = false },
    },
    healthColorMode = "CLASS",
    healthFont = "DF Roboto SemiBold",
    healthFontSize = 12,
    healthOrientation = "HORIZONTAL",
    healthTextAbbreviate = true,
    healthTextAnchor = "CENTER",
    healthTextColor = {r = 1, g = 1, b = 1, a = 1},
    healthTextFormat = "CURRENTMAX",
    healthTextHidePercent = false,
    healthTextOutline = "SHADOW",
    healthTextUseClassColor = false,
    healthTextX = 0,
    healthTextY = 6,
    healthTexture = "Interface\\AddOns\\DandersFrames\\Media\\DF_Minimalist",
    showHealthText = false,

    -- Reduced Max Health Bar
    reducedMaxHealthBlendMode = "BLEND",
    reducedMaxHealthClipHealthBar = true,
    reducedMaxHealthColor = {r = 0.502, g = 0.502, b = 0.502, a = 0.8039},
    reducedMaxHealthEnabled = true,
    -- ⚠ DELIBERATELY DF_Stripes, not DF_Minimalist. Every other
    -- bar-fill default is DF_Minimalist, so this reads as the odd one out in a sweep —
    -- it is not. The hatch is what makes lost max health legible as a distinct band.
    reducedMaxHealthTexture = "Interface\\AddOns\\DandersFrames\\Media\\DF_Stripes",

    -- Blizzard Frame Hiding
    hideBlizzardPartyFrames = true,
    hideBlizzardRaidFrames = true,
    hideDefaultPlayerFrame = false,
    hideDefaultPlayerFrameRaidOnly = false,
    hidePlayerFrame = false,
    showBlizzardSideMenu = true,

    -- Hover Highlight
    hoverHighlightFrameLevel = 76,   -- see the aggroHighlightFrameLevel note
    hoverHighlightAlpha = 0.8,
    hoverHighlightColor = {r = 1, g = 1, b = 1, a = 1},
    hoverHighlightInset = 0,
    hoverHighlightMode = "CORNERS",
    hoverHighlightThickness = 2,

    -- Leader Icon
    leaderIconAlpha = 1,
    leaderIconAnchor = "TOPLEFT",
    leaderIconEnabled = true,
    -- 80, not the 30 every other status icon uses. The leader
    -- crown is anchored at the frame EDGE, which is exactly where the selection/hover/
    -- aggro highlights draw -- at 30 the highlight crossed it. Those sit at 75/76/77
    -- (Features/Highlights.lua), so 80 clears them with room to spare.
    -- ⚠ Core.lua's ABS_LEVEL_SENTINEL_DEFAULT still says 30 for this key and MUST:
    -- that table records what a stored 0 historically MEANT, so changing it would move
    -- existing users' icons. This is a baseline change, not a migration.
    leaderIconFrameLevel = 80,
    leaderIconHideInCombat = true,
    leaderIconScale = 1,
    leaderIconX = 0,
    leaderIconY = 6,

    -- Minimap
    minimapIcon = {
        hide = false,
        minimapPos = 207.168514387028,
    },
    showMinimapButton = true,

    -- Missing Buff
    missingBuffBlessingDPS = "might",      -- WoW Forever: the paladin blessing each role is checked for
    missingBuffBlessingHealer = "wisdom",
    missingBuffBlessingTank = "might",
    missingBuffCheckAttackPower = true,
    missingBuffCheckBlessing = true,       -- WoW Forever only (as are Salvation, Spirit and Thorns)
    missingBuffCheckBronze = true,
    missingBuffCheckIntellect = true,
    -- OFF by default: on older Forever builds Salvation counts as a paladin blessing and
    -- doesn't stack with another blessing from the same paladin, so Salvation + Might on
    -- one member would leave one of the two checks always showing. Stacking is reported
    -- from build 70425; our spell data is from 70205, so it is unconfirmed.
    missingBuffCheckSalvation = false,
    missingBuffCheckSkyfury = true,
    missingBuffCheckSpirit = true,
    missingBuffCheckStamina = true,
    missingBuffCheckThorns = true,
    missingBuffCheckVersatility = true,
    missingBuffClassDetection = true,
    missingBuffHideFromBar = true,
    missingBuffIconAnchor = "CENTER",
    missingBuffIconBorderAnimationColor = {r = 0.95, g = 0.95, b = 0.32, a = 1},
    missingBuffIconBorderAnimationCornerLength = 10,
    missingBuffIconBorderAnimationFrequency = 0.25,
    missingBuffIconBorderAnimationInset = 0,
    missingBuffIconBorderAnimationLength = 8,
    missingBuffIconBorderAnimationMask = false,
    missingBuffIconBorderAnimationOffsetX = 0,
    missingBuffIconBorderAnimationOffsetY = 0,
    missingBuffIconBorderAnimationParticles = 8,
    missingBuffIconBorderAnimationProcStart = false,
    missingBuffIconBorderAnimationScale = 1,
    missingBuffIconBorderAnimationSidesAxis = "HORIZONTAL",
    missingBuffIconBorderAnimationThickness = 3,
    missingBuffIconBorderAnimationType = "NONE",
    missingBuffIconBorderBlendMode = "BLEND",
    missingBuffIconBorderColor = {r = 1, g = 0, b = 0, a = 1},
    missingBuffIconBorderColorSource = "STATIC",
    missingBuffIconBorderGradientDirection = "HORIZONTAL",
    missingBuffIconBorderGradientEndColor = {r = 0.5, g = 0.5, b = 0.5, a = 1},
    missingBuffIconBorderGradientStartColor = {r = 0, g = 0, b = 0, a = 1},
    missingBuffIconBorderInset = 0,
    missingBuffIconBorderOffsetX = 0,
    missingBuffIconBorderOffsetY = 0,
    missingBuffIconBorderShadowColor = {r = 0, g = 0, b = 0, a = 0.8},
    missingBuffIconBorderShadowEnabled = false,
    missingBuffIconBorderShadowOffsetX = 1,
    missingBuffIconBorderShadowOffsetY = -1,
    missingBuffIconBorderShadowSize = 1,
    missingBuffIconBorderSize = 2,
    missingBuffIconBorderStyle = "SOLID",
    missingBuffIconBorderTexture = "SOLID",
    missingBuffIconEnabled = true,
    -- Above the aura band, below defensive. A row is 13 levels thick, so buff/debuff
    -- art at base 40 reaches 56 and AD indicators reach ~59; defensive sits at 65.
    -- Was 35, which only ever looked right because buildMissingCellConfig omitted
    -- frameLevelOffset and ApplyZOrder's `or 40` fallback silently added 40. Existing
    -- profiles move by _missingBuffBaselineV3 (Core.lua), value-targeted on 35.
    missingBuffIconFrameLevel = 60,
    -- 1. The old value was 1.2000000476837 — a float32 round-trip
    -- of a slider drag that had been committed as the baseline; 1 is exact.
    missingBuffIconScale = 1,
    missingBuffIconShowBorder = true,
    missingBuffIconSize = 24,
    missingBuffIconX = 0,
    missingBuffIconY = 0,
    missingBuffThornsTankOnly = true,       -- WoW Forever: Thorns only on tanks (and on you while solo)

    -- Name Text
    nameColorClass = false,
    nameFont = "DF Roboto SemiBold",
    nameFontSize = 13,
    nameTextAnchor = "TOP",
    nameTextColor = {r = 1, g = 1, b = 1, a = 1},
    nameTextLength = 10,
    nameTextOutline = "SHADOW",
    nameTextTruncateMode = "ELLIPSIS",
    nameTextUseClassColor = false,
    nameTextX = 0,
    nameTextY = -6,

    -- Out of Range
    oorAbsorbBarAlpha = 0.20000000298023,
    oorAurasAlpha = 0.20000000298023,
    oorBackgroundAlpha = 0.10000000149012,
    oorBorderAlpha = 0.20000000298023,
    oorDefensiveIconAlpha = 0.5,
    oorDispelOverlayAlpha = 0.20000000298023,
    oorEnabled = false,
    oorHealthBarAlpha = 0.20000000298023,
    oorIconsAlpha = 0.5,
    oorMissingBuffAlpha = 0.5,
    oorMissingHealthAlpha = 0.20000000298023,
    -- oorNameTextAlpha / oorHealthTextAlpha are retired: oorTextAlpha governs
    -- ALL unit text (TD elements, pet/legacy fontstrings and test previews
    -- alike). MigrateOORTextAlpha folds the old name value, then strips both.
    oorTextAlpha = 0.55,
    oorPowerBarAlpha = 0.20000000298023,
    oorAuraDesignerAlpha = 0.20000000298023,

    -- Personal Targeted Spells (Nameplate)
    personalTargetedSpellAlpha = 1,
    personalTargetedSpellBorderAnimationColor = {r = 0.95, g = 0.95, b = 0.32, a = 1},
    personalTargetedSpellBorderAnimationCornerLength = 10,
    personalTargetedSpellBorderAnimationFrequency = 0.25,
    personalTargetedSpellBorderAnimationInset = 0,
    personalTargetedSpellBorderAnimationLength = 8,
    personalTargetedSpellBorderAnimationMask = false,
    personalTargetedSpellBorderAnimationOffsetX = 0,
    personalTargetedSpellBorderAnimationOffsetY = 0,
    personalTargetedSpellBorderAnimationParticles = 8,
    personalTargetedSpellBorderAnimationProcStart = false,
    personalTargetedSpellBorderAnimationScale = 1,
    personalTargetedSpellBorderAnimationSidesAxis = "HORIZONTAL",
    personalTargetedSpellBorderAnimationThickness = 3,
    personalTargetedSpellBorderAnimationType = "NONE",
    personalTargetedSpellBorderBlendMode = "BLEND",
    personalTargetedSpellBorderColor = {r = 1, g = 0.3, b = 0, a = 1},
    personalTargetedSpellBorderGradientDirection = "HORIZONTAL",
    personalTargetedSpellBorderGradientEndColor = {r = 0.5, g = 0.5, b = 0.5, a = 1},
    personalTargetedSpellBorderGradientStartColor = {r = 0, g = 0, b = 0, a = 1},
    personalTargetedSpellBorderInset = 0,
    personalTargetedSpellBorderShadowColor = {r = 0, g = 0, b = 0, a = 0.8},
    personalTargetedSpellBorderShadowEnabled = false,
    personalTargetedSpellBorderShadowOffsetX = 1,
    personalTargetedSpellBorderShadowOffsetY = -1,
    personalTargetedSpellBorderShadowSize = 1,
    personalTargetedSpellBorderSize = 2,
    personalTargetedSpellBorderStyle = "SOLID",
    personalTargetedSpellBorderTexture = "SOLID",
    personalTargetedSpellDurationColor = {r = 1, g = 1, b = 1},
    personalTargetedSpellDurationFont = "DF Roboto SemiBold",
    personalTargetedSpellDurationOutline = "SHADOW",
    personalTargetedSpellDurationScale = 1.2,
    personalTargetedSpellDurationX = 0,
    personalTargetedSpellDurationY = 0,
    personalTargetedSpellEnabled = false,
    personalTargetedSpellGrowth = "RIGHT",
    personalTargetedSpellHighlightImportant = true,
    personalTargetedSpellImportantBorderAnimationColor = {r = 1, g = 0.8, b = 0, a = 1},
    personalTargetedSpellImportantBorderAnimationCornerLength = 10,
    personalTargetedSpellImportantBorderAnimationFrequency = 1,
    personalTargetedSpellImportantBorderAnimationInset = 2,
    personalTargetedSpellImportantBorderAnimationLength = 8,
    personalTargetedSpellImportantBorderAnimationMask = false,
    personalTargetedSpellImportantBorderAnimationOffsetX = 0,
    personalTargetedSpellImportantBorderAnimationOffsetY = 0,
    personalTargetedSpellImportantBorderAnimationParticles = 8,
    personalTargetedSpellImportantBorderAnimationProcStart = true,
    personalTargetedSpellImportantBorderAnimationScale = 1,
    personalTargetedSpellImportantBorderAnimationSidesAxis = "HORIZONTAL",
    personalTargetedSpellImportantBorderAnimationThickness = 3,
    personalTargetedSpellImportantBorderAnimationType = "DF_PROC",
    personalTargetedSpellImportantBorderBlendMode = "BLEND",
    personalTargetedSpellImportantBorderColor = {r = 1, g = 0.8, b = 0, a = 0.5},
    personalTargetedSpellImportantBorderGradientDirection = "HORIZONTAL",
    personalTargetedSpellImportantBorderGradientEndColor = {r = 0.5, g = 0.5, b = 0.5, a = 1},
    personalTargetedSpellImportantBorderGradientStartColor = {r = 0, g = 0, b = 0, a = 1},
    personalTargetedSpellImportantBorderInset = -2,
    personalTargetedSpellImportantBorderShadowColor = {r = 0, g = 0, b = 0, a = 0.8},
    personalTargetedSpellImportantBorderShadowEnabled = false,
    personalTargetedSpellImportantBorderShadowOffsetX = 1,
    personalTargetedSpellImportantBorderShadowOffsetY = -1,
    personalTargetedSpellImportantBorderShadowSize = 1,
    personalTargetedSpellImportantBorderSize = 2,
    personalTargetedSpellImportantBorderStyle = "SOLID",
    personalTargetedSpellImportantBorderTexture = "SOLID",
    personalTargetedSpellImportantOnly = false,
    personalTargetedSpellInArena = true,
    personalTargetedSpellInBattlegrounds = true,
    personalTargetedSpellInDungeons = true,
    personalTargetedSpellInOpenWorld = true,
    personalTargetedSpellInRaids = true,
    personalTargetedSpellInterruptedDuration = 0.5,
    personalTargetedSpellInterruptedShowX = true,
    personalTargetedSpellInterruptedTintAlpha = 0.5,
    personalTargetedSpellInterruptedTintColor = {r = 1, g = 0, b = 0},
    personalTargetedSpellInterruptedXColor = {r = 1, g = 0, b = 0},
    personalTargetedSpellInterruptedXSize = 20,
    personalTargetedSpellMaxIcons = 5,
    personalTargetedSpellScale = 1,
    personalTargetedSpellShowBorder = true,
    personalTargetedSpellShowDuration = true,
    personalTargetedSpellShowInterrupted = true,
    personalTargetedSpellShowSwipe = true,
    personalTargetedSpellSize = 40,
    personalTargetedSpellSpacing = 6,
    personalTargetedSpellX = 0,
    personalTargetedSpellY = -150,
    -- DandersMover position RECORD for the personal block ({ point, x, y, anchor });
    -- the X/Y scalars above stay as a write-through mirror for this minor, written by
    -- DF:SetPositionRecord only. Raid inherits this key (RaidDefaults is generated) and
    -- the raid copy is what drives the block in a raid (GetPersonalDB). It is on
    -- AutoProfiles' NON_OVERRIDABLE_KEYS: the scalars are what a raid layout overrides.
    personalTargetedPosition = { point = "CENTER", x = 0, y = -150 },

    -- Pet Frames
    petAnchor = "BOTTOM",
    petBackgroundColor = {r = 0.9254902601242065, g = 0.9254902601242065, b = 0.9254902601242065, a = 0.800000011920929},
    petBorderBlendMode = "BLEND",
    petBorderColor = {r = 0, g = 0, b = 0, a = 1},
    petBorderGradientDirection = "HORIZONTAL",
    petBorderGradientEndColor = {r = 0.5, g = 0.5, b = 0.5, a = 1},
    petBorderGradientStartColor = {r = 0, g = 0, b = 0, a = 1},
    petBorderInset = 0,
    petBorderShadowColor = {r = 0, g = 0, b = 0, a = 0.8},
    petBorderShadowEnabled = false,
    petBorderShadowOffsetX = 1,
    petBorderShadowOffsetY = -1,
    petBorderShadowSize = 1,
    petBorderSize = 1,
    petBorderStyle = "SOLID",
    petBorderTexture = "SOLID",
    -- Aura rows (Frames/Pets.lua PET AURA ROWS): one buff row and one debuff row on
    -- each group pet frame. Only these seven per row are pet-specific; filters, sort,
    -- duration text, borders and the rest come from the main Buffs / Debuffs rows.
    -- Inside the frame by default: debuffs from the left edge, buffs left of the
    -- health percentage (petHealthAnchor RIGHT), both clear of the centred name.
    petBuffAnchor = "RIGHT",
    petBuffGrowth = "LEFT_DOWN",
    petBuffMax = 2,
    petBuffOffsetX = -30,
    petBuffOffsetY = 0,
    petBuffSize = 16,
    petDebuffAnchor = "LEFT",
    petDebuffGrowth = "RIGHT_DOWN",
    petDebuffMax = 2,
    petDebuffOffsetX = 2,
    petDebuffOffsetY = 0,
    petDebuffSize = 16,
    petEnabled = false,
    petFrameHeight = 22,
    petFrameWidth = 130,
    petGroupAnchor = "BOTTOM",
    petGroupGrowth = "HORIZONTAL",
    petGroupLabel = "Pets",
    petGroupMode = "ATTACHED",
    petGroupOffsetX = 5,
    petGroupOffsetY = -10,
    petGroupShowLabel = true,
    petGroupSpacing = 2,
    petHealthAnchor = "RIGHT",
    petHealthBgColor = {r = 0.2, g = 0.2, b = 0.2, a = 0.8},
    petHealthColor = {r = 0, g = 0, b = 0, a = 1},
    petHealthColorMode = "HEALTH",
    petHealthFont = "DF Roboto SemiBold",
    petHealthFontOutline = "SHADOW",
    petHealthFontSize = 10,
    petHealthTextColor = {r = 1, g = 1, b = 1},
    petHealthX = -2,
    petHealthY = 0,
    -- WoW Forever only: your hunter pet's happiness face on the group pet frame
    -- (Features/PetHappiness.lua, GROUP PET FRAMES), outside its right edge.
    -- Colour by happiness (the colours: DF.db.petHappinessColors, the Colors page).
    -- The health bar's is petHealthColorMode = "HAPPINESS".
    petHappinessColorBorder = false,
    petHappinessColorName = false,
    petHappinessColorOnlyUnhappy = true,    -- a happy pet keeps its normal colours
    petHappinessIconAnchor = "OUTSIDE_RIGHT",
    petHappinessIconEnabled = true,
    petHappinessIconHideHappy = false,      -- hide the face (and its arrow) while happy
    petHappinessIconSize = 14,
    petHappinessIconTooltip = true,
    petHappinessIconTrend = "LOSING",       -- the loyalty arrow: "LOSING" / "BOTH" / "OFF"
    petHappinessIconX = 2,
    petHappinessIconY = 0,
    petMatchOwnerHeight = false,
    petMatchOwnerWidth = true,
    petNameAnchor = "CENTER",
    petNameColor = {r = 1, g = 1, b = 1},
    petNameFont = "DF Roboto SemiBold",
    petNameFontOutline = "SHADOW",
    petNameFontSize = 11,
    petNameMaxLength = 8,
    petNameX = 0,
    petNameY = 0,
    petOffsetX = 0,
    petOffsetY = -1,
    petPowerBarHeight = 4,
    petPowerColor = {r = 0.2, g = 0.4, b = 0.9},
    petPowerColorMode = "POWER",
    petShowBorder = true,
    petShowBuffs = false,
    petShowDebuffs = true,
    petShowHealthText = true,
    petShowPowerBar = false,
    petTexture = "Interface\\AddOns\\DandersFrames\\Media\\DF_Minimalist",

    -- Phased Icon
    phasedIconAlpha = 1,
    phasedIconAnchor = "CENTER",
    phasedIconEnabled = true,
    phasedIconFrameLevel = 30,
    phasedIconHideInCombat = true,
    phasedIconScale = 1.5,
    phasedIconShowLFGEye = true,
    phasedIconShowText = false,
    phasedIconText = "Phased",
    phasedIconTextColor = {r = 0.5, g = 0.5, b = 1},
    phasedIconX = 0,
    phasedIconY = 0,

    -- Power Bar
    powerBarHeight = 4,
    showPowerBar = false,

    -- Raid Layout
    raidAnchorX = -6.666610717773438,
    raidAnchorY = -25,
    raidEnabled = true,
    raidFlatColumnAnchor = "START",
    raidFlatFrameAnchor = "START",
    -- ☠ "START", not the legacy anchor point "TOPLEFT". The dropdown's keys are
    -- START/CENTER/END, so seeding a raw point here left it showing an unmapped value
    -- and made the presence-gated migration in Options.lua dead on arrival -- the
    -- default filled the key, so it was never nil. Same resolved anchor either way.
    raidFlatGrowthAnchor = "START",
    raidFlatHorizontalSpacing = 2,
    -- ☠ raidFlatPlayerAnchor was here, seeded "CENTER". No control has ever written it;
    -- it was a duplicate of raidFlatFrameAnchor ("Players Grow From"), and seeding it
    -- pinned every reader in Headers.lua to a constant while the dropdown moved only the
    -- geometry. Readers now use raidFlatFrameAnchor. The key is left out on purpose --
    -- re-adding a default is what made the duplicate invisible for so long.
    raidFlatReverseFillOrder = false,
    raidFlatVerticalSpacing = 2,
    raidGroupAnchor = "CENTER",
    -- "Center Mode" for the centred grouped layout, once the groups wrap.
    --   "ALL"  (default) — the whole reserved frame area stays centred on the saved
    --                      anchor, so the groups shift sideways as more fill in. This
    --                      is the shipped behaviour.
    --   "MAIN"           — the FIRST wrap unit's centreline is pinned to the anchor and
    --                      the overflow extends one way without moving it.
    -- ☠ Every quantity that implements MAIN is a constant of the SETTINGS, never of the
    -- roster — that is the design line separating it from the retired, roster-dependent
    -- compensation. ⚠ A STRING, not a boolean: it is written by a dropdown, and the
    -- AutoProfiles override paths store whatever the control hands them.
    raidGroupCenterMode = "ALL",
    raidGroupDisplayOrder = {1, 2, 3, 4, 5, 6, 7, 8},
    raidGroupOrder = "NORMAL",
    raidGroupRowGrowth = "START",
    raidGroupSpacing = -1,
    raidGroupVisible = {true, true, true, true, true, true, true, true},
    raidGroupsPerRow = 8,
    raidLocked = true,
    raidPlayerAnchor = "START",
    raidPlayersPerRow = 5,
    raidRoleIconAlpha = 1,
    raidRoleIconAnchor = "BOTTOMLEFT",
    raidRoleIconEnabled = false,
    raidRoleIconFrameLevel = 30,
    raidRoleIconHideInCombat = true,
    raidRoleIconScale = 1.400000095367432,
    raidRoleIconShowAssist = true,
    raidRoleIconShowTank = true,
    raidRoleIconShowText = false,
    raidRoleIconTextAssist = "MA",
    raidRoleIconTextColor = {r = 1, g = 1, b = 0},
    raidRoleIconTextTank = "MT",
    raidRoleIconX = 5,
    raidRoleIconY = 3,
    raidRowColSpacing = 30,
    raidTargetIconAlpha = 1,
    raidTargetIconAnchor = "TOP",
    raidTargetIconEnabled = true,
    raidTargetIconFrameLevel = 30,
    raidTargetIconHideInCombat = false,
    -- 1. The old value was 1.1000000238419 — a float32 round-trip
    -- of a slider drag committed as the baseline, the same shape as missingBuffIconScale.
    raidTargetIconScale = 1,
    raidTargetIconX = 36,
    raidTargetIconY = 5,
    raidTestFrameCount = 40,
    raidUseGroups = true,

    -- Frame Fade: a whole-frame base opacity every unit frame carries, multiplied
    -- with the range / health fades. Global by default; the split swaps in an
    -- out-of-combat and an in-combat value (hover can borrow the in-combat one so a
    -- receded frame is still readable while you interact with it).
    -- ⚠ TRUE, so nobody's frames change on upgrade: the migration fills this in for
    -- every existing profile, and a profile that had fade set up has to keep it.
    -- The resolver reads it as `== false` for the same reason -- a table that has not
    -- been migrated yet holds nil, and nil has to mean on (Features/ElementAppearance.lua).
    frameFadeEnabled = true,
    frameFadeAlpha = 1,
    frameFadeSplitCombat = false,
    frameFadeAlphaOutOfCombat = 1,
    frameFadeAlphaInCombat = 1,
    frameFadeHoverUsesCombat = false,
    frameFadeHoverScope = "ALL",   -- "ALL" = every frame lifts while any is hovered; "FRAME" = just the hovered one
    frameFadeInstanceUsesCombat = false,   -- inside a dungeon/raid/arena/BG, hold the in-combat value between pulls
    frameFadeRevealUnhappyPet = false,     -- WoW Forever: your pet's frame shows through Frame Fade while it is not happy

    -- Ping Icon (mirror of Blizzard's 12.1 frame pings; see Features/PingMirror.lua)
    pingIconAlpha = 1,
    pingIconAnchor = "CENTER",
    pingIconEnabled = true,
    pingIconFrameLevel = 30,
    pingIconHideInCombat = false,
    pingIconScale = 1,
    pingIconX = 0,
    pingIconY = 0,

    -- Range Check
    rangeAlpha = 0.5,
    rangeCheckSpellID = 0,
    rangeFadeAlpha = 0.40000000596046,
    rangeUpdateInterval = 0.5,

    -- Ready Check Icon
    readyCheckIconAlpha = 1,
    readyCheckIconAnchor = "CENTER",
    readyCheckIconEnabled = true,
    readyCheckIconFrameLevel = 30,
    readyCheckIconHideInCombat = false,
    readyCheckIconPersist = 6,
    readyCheckIconScale = 1.6000000238419,
    readyCheckIconX = 0,
    readyCheckIconY = 0,

    -- Resource Bar
    resourceBarAnchor = "BOTTOM",
    resourceBarBackgroundColor = {r = 0, g = 0, b = 0, a = 0.80000001192093},
    resourceBarBackgroundEnabled = true,
    resourceBarBorderBlendMode = "BLEND",
    resourceBarBorderColor = {r = 0, g = 0, b = 0, a = 1},
    resourceBarBorderColorSource = "STATIC",
    resourceBarBorderEnabled = false,
    resourceBarBorderGradientDirection = "HORIZONTAL",
    resourceBarBorderGradientEndColor = {r = 0.5, g = 0.5, b = 0.5, a = 1},
    resourceBarBorderGradientStartColor = {r = 0, g = 0, b = 0, a = 1},
    resourceBarBorderInset = 0,
    resourceBarBorderShadowColor = {r = 0, g = 0, b = 0, a = 0.8},
    resourceBarBorderShadowEnabled = false,
    resourceBarBorderShadowOffsetX = 1,
    resourceBarBorderShadowOffsetY = -1,
    resourceBarBorderShadowSize = 1,
    resourceBarBorderSize = 1,
    resourceBarBorderStyle = "SOLID",
    resourceBarBorderTexture = "SOLID",
    resourceBarShowBorder = false,
    resourceBarClassFilter = {
        DEATHKNIGHT = true,
        DEMONHUNTER = true,
        DRUID = true,
        EVOKER = true,
        HUNTER = true,
        MAGE = true,
        MONK = true,
        PALADIN = true,
        PRIEST = true,
        ROGUE = true,
        SHAMAN = true,
        WARLOCK = true,
        WARRIOR = true,
    },
    resourceBarClassColor = false,
    resourceBarColorMode = "POWER_TYPE",
    resourceBarCustomColor = {r = 0, g = 0.5, b = 1, a = 1},
    resourceBarEnabled = true,
    resourceBarFrameLevel = 20,
    resourceBarHeight = 4,
    resourceBarMatchWidth = true,
    -- Only consulted while resourceBarMatchWidth is on: true = the matched bar tucks
    -- inside the FRAME border band; false = full health-bar length, the border
    -- overlaps its ends (see the edgeInset block in Frames/Bars.lua). Deterministic
    -- on purpose -- an earlier alpha-gated auto version of this key
    -- (resourceBarMatchAdjustBorder, never released) read as doing nothing.
    -- ⚠ Default TRUE, and the defaults backfill seeds it into EXISTING profiles too
    -- -- deliberately: stable 5.2.0 ships the always-inset
    -- behaviour, so true is what every upgrading profile already looks like. False
    -- here would have silently lengthened every matched bar on upgrade.
    resourceBarMatchAdjustFrameBorder = true,
    -- Power bar type per specialization, for the PLAYER's own bar only
    -- (DF:GetBarPowerType in Core.lua): { [specID] = "MANA" }, WoW Forever druids
    -- under the fixed key "FOREVER". Sparse -- a missing key is "Match Form", the
    -- display power. Raw tokens, never localized.
    resourceBarPowerBySpec = {},
    -- The player's mana strip (DF:ShouldShowManaStrip in Core.lua, drawn by
    -- DF:UpdateManaStrip in Frames/Bars.lua): a thin bar along the PLAYER's power bar
    -- showing mana while the bar shows another power (druid forms, Shadow, Elemental,
    -- a vehicle). Off on group frames; the unit frames' player frame turns it on
    -- (DandersFrames_UnitFrames/Defaults.lua). Position is a raw token: ABOVE | BELOW.
    resourceBarManaStripEnabled = false,
    resourceBarManaStripHeight = 2,
    resourceBarManaStripPosition = "ABOVE",
    -- OVER draws the bar on top of a full-size health bar; BOTTOM / TOP / LEFT / RIGHT give
    -- it a strip along that side, and the health bar stops at the strip on frames that carry
    -- one (DF:GetResourceBarRoomEdge, DF:GetHealthBarInsets in Frames/HealthRect.lua).
    resourceBarPlacement = "OVER",
    -- A Placement strip's own offsets, from its seat on its side (DF:LayoutResourceBar).
    resourceBarStripX = 0,
    resourceBarStripY = 0,
    -- A Placement strip's own Frame Level: under the frame border (+14), see
    -- DF:ResolveResourceBarLevelOffset.
    resourceBarStripFrameLevel = 12,
    resourceBarOrientation = "HORIZONTAL",
    resourceBarReverseFill = false,
    resourceBarShowDPS = false,
    resourceBarShowHealer = true,
    resourceBarShowInSoloMode = true,
    resourceBarShowTank = false,
    resourceBarSmooth = true,
    resourceBarTexture = "Interface\\AddOns\\DandersFrames\\Media\\DF_Minimalist",
    resourceBarWidth = 60,
    resourceBarX = 0,
    resourceBarY = 1,

    -- Rested Indicator
    restedIndicator = false,
    restedIndicatorGlow = false,
    restedIndicatorIcon = true,
    restedIndicatorOffsetX = -18,
    restedIndicatorOffsetY = -14,
    restedIndicatorSize = 20,

    -- Resurrection Icon
    resurrectionIconAlpha = 1,
    resurrectionIconAnchor = "CENTER",
    resurrectionIconEnabled = true,
    resurrectionIconFrameLevel = 30,
    resurrectionIconScale = 1.600000023841858,
    resurrectionIconShowText = false,
    resurrectionIconTextCasting = "Res...",
    resurrectionIconTextColor = {r = 0.2, g = 1, b = 0.2},
    resurrectionIconX = 0,
    resurrectionIconY = 0,

    -- Role Icon
    roleIconAlpha = 1,
    roleIconAnchor = "TOPLEFT",
    roleIconFrameLevel = 30,
    roleIconExternalDPS = "",
    roleIconExternalHealer = "",
    roleIconExternalTank = "",
    roleIconHideInCombat = false,
    roleIconScale = 1,
    roleIconShowDPS = true,
    roleIconShowHealer = true,
    roleIconShowTank = true,
    roleIconStyle = "CUSTOM",
    roleIconX = 2,
    roleIconY = -2,

    -- Selection Highlight
    selectionHighlightFrameLevel = 77,   -- see the aggroHighlightFrameLevel note
    selectionHighlightAlpha = 1,
    selectionHighlightColor = {r = 1, g = 1, b = 1, a = 1},
    selectionHighlightInset = 0,
    selectionHighlightMode = "SOLID",
    selectionHighlightThickness = 1,

    -- Smooth Bars & Solo Mode
    smoothBars = true,
    soloMode = true,

    -- Sorting
    sortAlphabetical = false,
    sortByClass = false,
    sortClassOrder = {
        "DEATHKNIGHT",
        "DEMONHUNTER",
        "DRUID",
        "EVOKER",
        "HUNTER",
        "MAGE",
        "MONK",
        "PALADIN",
        "PRIEST",
        "SHAMAN",
        "ROGUE",
        "WARLOCK",
        "WARRIOR",
    },
    sortEnabled = true,
    sortRoleOrder = {"TANK", "HEALER", "MELEE", "RANGED"},
    sortSelfPosition = "SORTED",
    sortSeparateMeleeRanged = false,
    useFrameSort = false,

    -- Status Icon & Text
    statusIconFont = "DF Roboto SemiBold",
    statusIconFontOutline = "SHADOW",
    statusIconFontSize = 11,
    statusTextAnchor = "CENTER",
    statusTextColor = {r = 1, g = 1, b = 1, a = 1},
    statusTextEnabled = true,
    statusTextFont = "DF Roboto SemiBold",
    -- The "Dead / Offline / Ghost" size for BOTH surfaces: the legacy status text, and
    -- the Text Designer's `status_text` element — TextDesigner/Migration.lua seeds that
    -- element's fontSize from this key, so one value is the default for both.
    statusTextFontSize = 12,
    statusTextOutline = "SHADOW",
    statusTextX = 0,
    statusTextY = 6,

    -- Summon Icon
    summonIconAlpha = 1,
    summonIconAnchor = "CENTER",
    summonIconEnabled = true,
    summonIconFrameLevel = 30,
    summonIconHideInCombat = false,
    summonIconScale = 1.5,
    summonIconShowText = false,
    summonIconTextAccepted = "Accepted",
    summonIconTextColor = {r = 0.6, g = 0.2, b = 1},
    summonIconTextDeclined = "Declined",
    summonIconTextPending = "Summon",
    summonIconX = 0,
    summonIconY = 0,

    -- BG Objective Carrier Icon (flag / orb carrier)
    -- ★ TOPRIGHT, NOT THE CENTRE BUS. afkIcon, readyCheckIcon, summonIcon, resurrectionIcon
    -- and phasedIcon are ALL "CENTER", 0, 0 at frame level 30 -- five icons at one point,
    -- resolved only by draw order. That is survivable for states that cannot co-occur, but a
    -- flag carrier who goes AFK, or dies and is being resurrected, is ordinary BG behaviour.
    -- TOPRIGHT is clear of leaderIcon and roleIcon (both TOPLEFT); ⚠ raidTargetIcon sits at
    -- TOP +36, which is close on a narrow frame.
    -- ⚠ The other five are STILL on the bus, so the ready-check/AFK collision noted in the
    -- party test data remains.
    bgCarrierIconAlpha = 1,
    bgCarrierIconAnchor = "TOPRIGHT",
    -- OFF by default. Opt-in like combatIcon and
    -- raidRoleIcon -- it is a PvP-only cue and the detection ticker only runs inside a
    -- BG anyway, so leaving it on bought nothing for the majority who never see it.
    bgCarrierIconEnabled = false,
    bgCarrierIconFrameLevel = 30,
    bgCarrierIconScale = 1,
    bgCarrierIconShowText = false,
    bgCarrierIconText = "FC",
    bgCarrierIconTextColor = {r = 1, g = 0.82, b = 0},
    -- Small inset off the TOPRIGHT corner — see the anchor note above.
    bgCarrierIconX = -2,
    bgCarrierIconY = -2,
    -- Combat icon (crossed swords shown when a unit is in combat)
    combatIconAlpha = 1,
    combatIconAnchor = "TOP",
    combatIconEnabled = false,
    combatIconFrameLevel = 30,
    combatIconScale = 1.2,
    combatIconX = 0,
    combatIconY = 6,

    -- ⚰ DEPRECATED-TARGETED-SPELLS — this whole block goes when the feature does
    -- See the block comment at the top of Features\TargetedSpells.lua.
    -- Targeted Spells (on-frame)

    -- Targeted List (party-mode only)
    -- Stacked cast-bar display showing enemy casts targeting party members.
    -- User-facing name ("Targeted List") is intentionally decoupled from the
    -- internal `targetedList*` db prefix so the feature can be renamed later
    -- by editing locale strings only. Party-mode only by design.
    -- Position uses an absolute mover (targetedListX/Y), not an anchor point.
    targetedListBackgroundAlpha = 0.5,
    targetedListBorderBlendMode = "BLEND",
    targetedListBorderColor = {r = 0.18, g = 0.18, b = 0.18, a = 1},
    targetedListBorderGradientDirection = "HORIZONTAL",
    targetedListBorderGradientEndColor = {r = 0.5, g = 0.5, b = 0.5, a = 1},
    targetedListBorderGradientStartColor = {r = 0, g = 0, b = 0, a = 1},
    targetedListBorderInset = 0,
    targetedListBorderShadowColor = {r = 0, g = 0, b = 0, a = 0.8},
    targetedListBorderShadowEnabled = false,
    targetedListBorderShadowOffsetX = 1,
    targetedListBorderShadowOffsetY = -1,
    targetedListBorderShadowSize = 1,
    targetedListBorderSize = 1,
    targetedListBorderStyle = "SOLID",
    targetedListBorderTexture = "SOLID",
    targetedListEnabled = false,
    targetedListFadeOutDuration = 0.25,
    targetedListFont = "DF Roboto SemiBold",
    targetedListFontOutline = "SHADOW",
    targetedListFontSize = 11,
    targetedListSpellNameFontSize = 0,
    targetedListTargetNameFontSize = 0,
    targetedListGrowth = "DOWN",
    targetedListHeight = 22,
    targetedListHideOwnCasts = false,
    targetedListHideOutOfCombat = true,
    targetedListHighlightImportant = true,
    targetedListHighlightColor = {r = 1, g = 0.8, b = 0, a = 1},
    targetedListIconPosition = "LEFT",
    targetedListImportantOnly = false,
    targetedListInArena = true,
    targetedListInBattlegrounds = true,
    targetedListInDungeons = true,
    targetedListInOpenWorld = true,
    targetedListInRaids = false,
    targetedListInterruptedFlashDuration = 2.0,
    targetedListInterruptibleColor = {r = 1, g = 0.494, b = 0.137, a = 1},
    targetedListMaxBars = 6,
    targetedListShowArrowPrefix = true,
    targetedListShowArrowSuffix = false,
    targetedListShowBorder = true,
    targetedListShowUntargeted = true,
    targetedListShowDuration = true,
    targetedListShowIcon = true,
    targetedListShowSpellName = true,
    targetedListShowTargetName = true,
    targetedListSortOrder = "OLDEST",
    targetedListSpacing = 6,
    targetedListStylePreset = "DEFAULT",
    targetedListTargetNameClassColor = true,
    -- DF Minimalist — matching every other DF bar fill.
    targetedListTexture = "Interface\\AddOns\\DandersFrames\\Media\\DF_Minimalist",
    targetedListUninterruptibleColor = {r = 0.8, g = 0.302, b = 0.302, a = 1},
    targetedListSelfTargetColorEnabled = true,
    targetedListSelfTargetColor = {r = 0.02, g = 0.776, b = 0.4, a = 0.2},
    targetedListWidth = 240,
    targetedListX = 0,
    targetedListY = -10,
    -- DandersMover position RECORD (see personalTargetedPosition). Party-only for free:
    -- PARTY_ONLY_PREFIX strips every targetedList* key from the generated RaidDefaults.
    targetedListPosition = { point = "CENTER", x = 0, y = -10 },
    targetedListZoomIcon = true,
    -- Per-text-element anchor + offset. Anchor is a point name
    -- (LEFT / CENTER / RIGHT) applied within the bar's progress
    -- region. X / Y are pixel offsets from that anchor.
    targetedListSpellNameAnchor = "LEFT",
    targetedListSpellNameAlign = "LEFT",
    targetedListSpellNameWidth = 0,
    targetedListSpellNameX = 4,
    targetedListSpellNameY = 0,
    targetedListTargetNameAnchor = "RIGHT",
    targetedListTargetNameAlign = "RIGHT",
    targetedListTargetNameWidth = 0,
    targetedListTargetNameX = -4,
    targetedListTargetNameY = 0,
    targetedListDurationAnchor = "RIGHT",
    targetedListDurationAlign = "RIGHT",
    targetedListDurationFontSize = 17,
    targetedListDurationX = 30,
    targetedListDurationY = 0,
    targetedListInterruptTextAnchor = "CENTER",
    targetedListInterruptTextAlign = "CENTER",
    targetedListInterruptTextFontSize = 12,
    targetedListInterruptTextWidth = 0,
    targetedListInterruptTextX = 0,
    targetedListInterruptTextY = 0,

    -- Test Mode
    -- testShowTargetedList drives the Targeted List demo bars in party
    -- test mode. There is no raid-mode equivalent because the
    -- Targeted List itself is party-only.
    --
    -- The toggle defaults below MIRROR TEST_PRESETS.DEFAULT (TestMode/TestMode.lua),
    -- so a fresh profile actually matches the preset the panel shows as selected
    -- (testPreset = "DEFAULT"). They drifted apart once; if DEFAULT changes, change
    -- these to match. The sliders (testBuffCount/testDebuffCount/testDefensiveCount/
    -- testFrameCount) are deliberately outside the preset - a working preference, not
    -- part of its visual identity - so they have no DEFAULT counterpart.
    testShowTargetedList = true,
    testAnimateTargetedList = true,
    testAnimateHealth = false,
    testBuffCount = 2,
    testDebuffCount = 2,
    -- ☠ 0 = the defensive row does not preview, and that is DELIBERATE: this key
    -- replaced the `testShowExternalDef` checkbox, which shipped OFF, and these defaults
    -- must mirror TEST_PRESETS.DEFAULT (see the note further down) or a fresh profile
    -- matches no preset and the panel highlights nothing.
    -- The row previews this many icons - 1 is the natural working value, since the
    -- defensive icon is a single-slot cue in the common case and this row only previews on
    -- TANK/HEALER frames. Before the key existed the preview borrowed testBuffCount and
    -- drew 2 whatever the row's own Max Icons said.
    --
    -- ☠ 1, NOT 0 — AND TEST_PRESETS.DEFAULT LISTS IT TO MATCH. It shipped at 0, inherited
    -- from the `testShowExternalDef` checkbox it replaced, which also shipped off. A COUNT
    -- reads differently from a checkbox though: 0 is indistinguishable from a broken
    -- feature, and three of the five presets (Default, Auras, Combat) re-zero it on click
    -- because the preset tables are exhaustive. Net effect was "Defensive Icons don't show
    -- up in test mode frames — ever" (Aphoex 6), which is what a whole feature looks like
    -- when its only control is off and nothing says so.
    -- ⚠ This is a DEFAULT CHANGE, not a bug fix, and it is Krathe's to reverse: set this to
    -- 0 and drop the key from TEST_PRESETS.DEFAULT to restore the old behaviour exactly.
    testDefensiveCount = 1,
    testFrameCount = 5,
    testPreset = "DEFAULT",
    testShowAbsorbs = false,
    testShowAggro = false,
    testShowAuras = false,
    testShowDispelGlow = false,
    -- (Removed) testShowExternalDef — the defensive preview is `testDefensiveCount`
    -- above, where 0 is off. Stale copies survive in existing saved profiles and are
    -- harmless: nothing reads the key any more.
    testShowHealPrediction = false,
    testShowMissingBuff = false,
    testShowOutOfRange = true,
    testShowPets = true,
    testShowReducedMaxHealth = false,
    testShowSelection = false,
    testShowStatusIcons = false,
    testShowPersonalTargeted = true,
    testShowAuraDesigner = false,
    testShowTextDesigner = true,
    -- Test-mode indicator identification: highlights whichever element the cursor is
    -- over and names it, with the settings page that owns it.
    -- ★ ON by default. It shipped OFF on the reasoning that test mode
    -- is also how people pixel-tune spacing — but the marks are HOVER-ONLY and mark ONE
    -- element at a time, so an untouched cursor shows nothing and the tuning case is
    -- unaffected. Off by default mostly meant nobody found the feature.
    -- ⚠ NOT in TEST_TOGGLE_KEYS, deliberately: the quick presets force every key in that
    -- list off unless they name it, and this is a working preference like the count
    -- sliders, not part of a preset's visual identity. Pressing Auras must not silently
    -- take the labels away. Adding it there would undo this default on the first preset click.
    -- (A separate testShowLabelTips key existed for one build; the two were merged into this
    -- one, since nobody wants half the answer.)
    testShowLabels = true,

    -- Tooltip settings
    -- ★ VISIBILITY IS ONE VOCABULARY, EVALUATED PER COMBAT STATE.
    --   SHOW | SHIFT | CTRL | ALT | HIDE
    -- Two keys per tooltip type: which of those applies out of combat, and which
    -- applies in combat. "Alt out of combat, never in combat" is then just
    -- OutOfCombat = ALT, Combat = HIDE.
    --
    -- ☠ REPLACES a boolean DisableInCombat plus a separate hold-to-show key. That
    -- pair could not express the above without the two controls silently arguing:
    -- one said "never in combat", the other said "show when Alt is held", and
    -- which won depended on the order the checks happened to sit in. A single
    -- vocabulary resolved against the current combat state has no such gap.
    --
    -- Defaults mirror the retired booleans' behaviour: binding SHOW/SHOW, frame
    -- SHOW out of combat but HIDE in combat (its DisableInCombat defaulted true).
    --
    -- ⚠ ONLY THE TWO DF-DRAWN TYPES GET THIS, and that is a capability limit
    -- rather than a decision. The buff / debuff / defensive rows are drawn by
    -- Blizzard's own AuraButton mixin (ShouldShowTooltip -> ShowTooltip, a PRIVATE
    -- mixin behind UseSecureEnvironment, so not overridable), and DF's only lever
    -- over those buttons is SetMouseMotionEnabled -- secret and WRITE-LOCKED IN
    -- COMBAT (see the note at that call in Frames/AuraContainer.lua). They keep a
    -- plain Disable In Combat, which is exactly the one thing the engine does
    -- expose for them via SetHideTooltipInCombat.
    tooltipFrameOutOfCombat = "SHOW",     -- SHOW | SHIFT | CTRL | ALT | HIDE
    -- ⚠ HIDE, matching the retired tooltipFrameDisableInCombat default (true): a
    -- profile born on 5.4 gets the same no-frame-tooltip-in-combat behaviour every
    -- older profile migrates to. Safe to seed BECAUSE the migration gates on the
    -- OLD keys existing, not on this one being absent (DF:MigrateTooltipVisibility).
    tooltipFrameCombat = "HIDE",
    tooltipBindingOutOfCombat = "SHOW",
    tooltipBindingCombat = "SHOW",
    tooltipBuffAnchor = "FRAME",
    tooltipBuffAnchorPos = "BOTTOMRIGHT",
    tooltipBuffDisableInCombat = true,
    tooltipBuffEnabled = true,
    tooltipBuffX = 0,
    tooltipBuffY = -10,
    tooltipDebuffAnchor = "FRAME",
    tooltipDebuffAnchorPos = "BOTTOMLEFT",
    tooltipDebuffDisableInCombat = false,
    tooltipDebuffEnabled = true,
    tooltipDebuffX = 0,
    tooltipDebuffY = -10,
    tooltipDefensiveAnchor = "CURSOR",
    tooltipDefensiveAnchorPos = "BOTTOMRIGHT",
    tooltipDefensiveDisableInCombat = false,
    tooltipDefensiveEnabled = true,
    tooltipResurrectionEnabled = false,
    tooltipDefensiveX = 0,
    tooltipDefensiveY = 0,
    -- Aura Designer tooltips. All OFF: AD surfaces are things you built, so a
    -- tooltip is opt-in rather than the sensible default the aura ROWS get.
    -- Groups are the ones worth turning on — their contents come from a filter,
    -- so you did not pick the individual icons. Indicators/Bars are exposed
    -- anyway; there is no harm in someone wanting them, and withholding the
    -- option is a judgement call we do not need to make for them.
    tooltipADGroupsEnabled = false,       -- Filter Groups + Debuff Groups
    tooltipADIndicatorsEnabled = false,   -- placed icon / square indicators
    tooltipADBarsEnabled = false,         -- the Aura Designer bar
    tooltipBindingAnchor = "FRAME",
    tooltipBindingAnchorPos = "TOPRIGHT",
    -- (Retired) tooltipBindingDisableInCombat -> tooltipBindingCombat. Absent from
    -- defaults on purpose so the one-shot migration can tell a value the user set
    -- from one the backfill seeded; see the note in Core.lua.
    tooltipBindingEnabled = false,
    tooltipBindingX = 4,
    tooltipBindingY = 0,
    tooltipFrameAnchor = "DEFAULT",
    tooltipFrameAnchorPos = "BOTTOMRIGHT",
    -- (Retired) tooltipFrameDisableInCombat -> tooltipFrameCombat. Same reason as
    -- the binding key above -- absent from defaults on purpose.
    -- ☠ Its default was TRUE, so the migration must map a MISSING key to HIDE, not
    -- to SHOW: every profile that never touched it was silently getting "no frame
    -- tooltip in combat", and reading absence as SHOW would hand them all a
    -- behaviour change they never asked for.
    tooltipFrameEnabled = true,
    tooltipFrameX = 0,
    tooltipFrameY = 0,

    -- Secure Headers
    useSecureHeaders = true,

    -- Vehicle Icon
    vehicleIconAlpha = 1,
    vehicleIconAnchor = "BOTTOMRIGHT",
    vehicleIconEnabled = true,
    vehicleIconFrameLevel = 30,
    vehicleIconHideInCombat = false,
    vehicleIconScale = 1.5,
    vehicleIconShowText = true,
    vehicleIconText = "Vehicle",
    vehicleIconTextColor = {r = 0.4, g = 0.8, b = 1},
    vehicleIconX = -12,
    vehicleIconY = 1,

    -- Pinned Frames
    -- NOTE: scale and width/height are intentionally omitted — pinned frames
    -- INHERIT those from the Based-on mode's main frames unless the user overrides
    -- them per set (set.scale / customWidth / customHeight). growDirection,
    -- unitsPerRow, spacing and the frame/column anchors are pinned-ONLY settings.
    pinnedFrames = {
        -- Keep pinned frames dormant in all instanced PvP (arena + battlegrounds).
        -- The runtime gate reads the current mode's copy (arena resolves to party
        -- config, BG to raid), so the "Disable in PvP" toggle writes both modes in
        -- lockstep to act as one global switch — hence the key lives in each mode's
        -- defaults. Default true: pinned is a party/raid feature and the PvP event
        -- storm could exhaust the per-frame budget ("script ran too long").
        disableInPvP = true,
        -- Pinned position records are in DandersMover semantics (point = growth corner,
        -- x/y = offsets from UIParent CENTER, frames glue in `anchor`). A profile whose
        -- pinnedFrames table lacks this marker is normalised ONCE by
        -- PinnedFrames.MigrateProfileRecords. It lives INSIDE the table, not as a
        -- profile flag, so it travels with the table through export/import and a
        -- pinnedFrames-category import of an old string is converted exactly once too.
        positionsV2 = true,
        sets = {
            [1] = {
                enabled = false,
                frameType = "player",
                testCount = 3,
                name = "Pinned 1",
                players = {},
                growDirection = "HORIZONTAL",
                unitsPerRow = 5,
                horizontalSpacing = 2,
                verticalSpacing = 2,
                position = { point = "CENTER", x = 0, y = 200 },
                showLabel = false,
                columnAnchor = "START",
                frameAnchor = "START",
                autoAddTanks = false,
                autoAddHealers = false,
                autoAddDPS = false,
                keepOfflinePlayers = false,
                manualPlayers = {},
            },
            [2] = {
                enabled = false,
                frameType = "player",
                testCount = 3,
                name = "Pinned 2",
                players = {},
                growDirection = "HORIZONTAL",
                unitsPerRow = 5,
                horizontalSpacing = 2,
                verticalSpacing = 2,
                position = { point = "CENTER", x = 0, y = -200 },
                showLabel = false,
                columnAnchor = "START",
                frameAnchor = "START",
                autoAddTanks = false,
                autoAddHealers = false,
                autoAddDPS = false,
                keepOfflinePlayers = false,
                manualPlayers = {},
            },
        },
    },

    -- Aura Designer
    auraDesigner = {
        enabled = false,
        spec = "auto",
        previewScale = 1.0,
        soundEnabled = true,
        soundChannel = "Master",
        defaults = {
            iconSize = 24,
            iconScale = 1.0,
            showDuration = true,
            showStacks = true,
            durationFont = "DF Roboto SemiBold",
            durationScale = 1.2,
            durationOutline = "SHADOW;OUTLINE",
            durationAnchor = "CENTER",
            durationX = 0,
            durationY = 0,
            stackFont = "DF Roboto SemiBold",
            stackScale = 1.0,
            stackOutline = "SHADOW;OUTLINE",
            stackAnchor = "BOTTOMRIGHT",
            stackX = 2,
            stackY = -2,
            iconBorderEnabled = true,
            iconBorderThickness = 1,
            durationColorByTime = true,
            durationColor = {r = 1, g = 1, b = 1, a = 1},
            stackColor = {r = 1, g = 1, b = 1, a = 1},
            hideIcon = false,
            -- Global AD indicator z-order defaults. The stored number is an ABSOLUTE
            -- offset from the unit frame — the render uses it as-is (resolveDefs in
            -- AuraDesigner\Factory.lua, `or 40`), it does not add a base to it. 40 is
            -- therefore a no-op at its shipped value: an indicator that has never had a
            -- level set renders exactly where it does today, below the defensive row.
            -- Was 30 — which the editor displayed as the default while the render ignored
            -- it entirely. Baseline changed rather than migrated: saved profiles keep
            -- whatever they hold. Keep this in step with the render fallback and with the
            -- backfill seed in Core.lua; all three must agree.
            indicatorFrameLevel = 40,
            indicatorFrameStrata = "INHERIT",
        },
        auras = {},
        layoutGroups = {},
        nextLayoutGroupID = 1,
    },

}

-- ============================================================
-- TEXTURE LAYER DEFAULTS
-- ============================================================
-- Two extra layers per bar plus a Tile override and tile size for the bar's own
-- texture (Frames/TextureLayers.lua); the layers sit behind one per-bar switch. Every
-- default leaves a bar exactly as it was: Tile "AUTO" is the texture's own tiling, tile
-- size 0 is Auto (the texture's preset size, else its own), and the switch is off.
DF.TEXTURE_LAYER_BARS = { "absorbBar", "healAbsorbBar", "healPrediction", "reducedMaxHealth", "health", "resourceBar" }
DF.TEXTURE_LAYER_EXTRA = { 2, 3 }
do
    local MEDIA = "Interface\\AddOns\\DandersFrames\\Media\\"
    local LAYER_DEFAULTS = {
        [2] = { texture = MEDIA .. "DF_Layer_Diagonal.png", color = { r = 1, g = 1, b = 1, a = 0.5 } },
        [3] = { texture = MEDIA .. "DF_Layer_Shade_Top.png", color = { r = 1, g = 1, b = 1, a = 0.35 } },
    }
    for _, prefix in ipairs(DF.TEXTURE_LAYER_BARS) do
        DF.PartyDefaults[prefix .. "TextureLayersEnabled"] = false
        DF.PartyDefaults[prefix .. "TextureLook"] = "CUSTOM"
        DF.PartyDefaults[prefix .. "TileMode"] = "AUTO"
        DF.PartyDefaults[prefix .. "TileSize"] = 0
        DF.PartyDefaults[prefix .. "TileMirror"] = false
        for _, n in ipairs(DF.TEXTURE_LAYER_EXTRA) do
            local p, d = prefix .. "Layer" .. n, LAYER_DEFAULTS[n]
            DF.PartyDefaults[p .. "Enabled"] = false
            DF.PartyDefaults[p .. "Texture"] = d.texture
            DF.PartyDefaults[p .. "Color"] = { r = d.color.r, g = d.color.g, b = d.color.b, a = d.color.a }
            DF.PartyDefaults[p .. "BlendMode"] = "BLEND"
            DF.PartyDefaults[p .. "TileMode"] = "AUTO"
            DF.PartyDefaults[p .. "TileSize"] = 0
            DF.PartyDefaults[p .. "TileMirror"] = false
        end
    end
end

-- ============================================================
-- TEXTURE LAYER LOOKS (Quick Start)
-- ============================================================
-- One-click starting points. Each sets only the layer settings -- never the bar's own
-- texture or colour -- so a look sits on whatever the card already shows. A bar
-- remembers the look picked (<bar>TextureLook), and while it is a look the layer
-- settings' changed-dots and resets measure against THAT look instead of the shipped
-- defaults (Core/Defaults.lua, DF.DEFAULT_BASELINES). "CUSTOM" has nothing to measure
-- against, so it dots nothing. The Texture Layers switch still dots against its default.
do
    local MEDIA = "Interface\\AddOns\\DandersFrames\\Media\\"
    local function Layer(texture, r, g, b, a)
        return { texture = MEDIA .. texture .. ".png", color = { r = r, g = g, b = b, a = a } }
    end
    DF.TEXTURE_LAYER_LOOKS = {
        DIAGONAL = { [2] = Layer("DF_Layer_Diagonal", 1, 1, 1, 0.45) },
        DOTS     = { [2] = Layer("DF_Layer_Dots", 1, 1, 1, 0.45) },
        GRID     = { [2] = Layer("DF_Layer_Grid", 1, 1, 1, 0.35) },
        GLOSS    = { [3] = Layer("DF_Layer_Shade_Top", 1, 1, 1, 0.35) },
        BEVEL    = { [3] = Layer("DF_Layer_Shade_Bevel", 1, 1, 1, 0.3) },
        TUBE     = { [3] = Layer("DF_Layer_Shade_Tube", 1, 1, 1, 0.3) },
        SHADOW   = { [3] = Layer("DF_Layer_Shade_Bottom", 0, 0, 0, 0.45) },
        DIAGONAL_GLOSS = {
            [2] = Layer("DF_Layer_Diagonal", 1, 1, 1, 0.4),
            [3] = Layer("DF_Layer_Shade_Top", 1, 1, 1, 0.3),
        },
    }

    -- Per bar, the settings a look owns, in write order; and per key, where it sits.
    local FIELDS = { "Enabled", "Texture", "Color", "BlendMode", "TileMode", "TileSize", "TileMirror" }
    local where = {}
    DF.TEXTURE_LOOK_KEYS = {}
    DF.DEFAULT_BASELINES = DF.DEFAULT_BASELINES or {}
    for _, prefix in ipairs(DF.TEXTURE_LAYER_BARS) do
        local keys = {}
        for _, n in ipairs(DF.TEXTURE_LAYER_EXTRA) do
            for _, field in ipairs(FIELDS) do
                local key = prefix .. "Layer" .. n .. field
                keys[#keys + 1] = key
                where[key] = { n = n, field = field }
            end
        end
        DF.TEXTURE_LOOK_KEYS[prefix] = keys
        local lookKey = prefix .. "TextureLook"
        for _, key in ipairs(keys) do
            DF.DEFAULT_BASELINES[key] = function(stored) return DF:TextureLookValue(stored[lookKey], key) end
        end
    end

    -- What look `id` sets `key` to: nil for Custom, an unknown look, or a setting of a
    -- layer the look leaves off. ⚠ A colour comes back as the look's own table.
    function DF:TextureLookValue(id, key)
        local look, w = id and DF.TEXTURE_LAYER_LOOKS[id], where[key]
        if not (look and w) then return nil end
        local l = look[w.n]
        if w.field == "Enabled" then return l ~= nil end
        if not l then return nil end
        if w.field == "Texture" then return l.texture end
        if w.field == "Color" then return l.color end
        if w.field == "BlendMode" then return "BLEND" end
        if w.field == "TileMode" then return "AUTO" end
        if w.field == "TileMirror" then return false end
        return 0
    end
end

-- ============================================================
-- RAID DEFAULTS — GENERATED from PartyDefaults
-- ============================================================
-- Party and raid share every default except the handful below, and the old
-- hand-maintained ~1,250-line raid copy was pure duplication that could
-- silently drift (a key added to party but forgotten for raid). The raid
-- table is now BUILT from PartyDefaults at load time, so drift is impossible
-- by construction:
--   * RAID_DEFAULT_OVERRIDES  — keys whose raid default VALUE differs
--   * party-only keys         — the Targeted List feature family (party-scoped)
--     via prefix, plus three named stragglers
-- Table values are deep-copied so party/raid never share table references.

local RAID_DEFAULT_OVERRIDES = {
    defensiveBarMax = 3,      -- party: 4
    -- 24 to MATCH THE RAID MISSING-BUFF STRIP. The two sit in
    -- the same band on a raid frame and read as one row, so a 4px difference looked like a
    -- mistake rather than a distinction. ⚠ Kept as a raid OVERRIDE rather than folded into
    -- the party default: party stays 26.
    -- ⚠ Comparable only because both scales default to 1 (defensiveIconScale,
    -- missingBuffIconScale). missingBuffIconSize has no raid override, so 24 is its value
    -- in both modes — change that and this stops matching silently.
    defensiveIconSize = 24,   -- party: 26; matches missingBuffIconSize (24)
    -- Raid's container sits in a different place than party's. Mirrors the legacy
    -- raidAnchorX/raidAnchorY defaults above (-6.666610717773438 / -25) exactly, so a
    -- fresh profile's record and its scalar mirror agree from the first frame.
    position = { point = "CENTER", x = -6.666610717773438, y = -25 },
}

local PARTY_ONLY_PREFIX = "targetedList"
local PARTY_ONLY_KEYS = {
    testAnimateTargetedList = true,
    testShowTargetedList = true,
}

local function CopyDefaultsDeep(src)
    local t = {}
    for k, v in pairs(src) do
        if type(v) == "table" then
            t[k] = CopyDefaultsDeep(v)
        else
            t[k] = v
        end
    end
    return t
end

DF.RaidDefaults = (function()
    local t = CopyDefaultsDeep(DF.PartyDefaults)
    local remove = {}
    for k in pairs(t) do
        if k:sub(1, #PARTY_ONLY_PREFIX) == PARTY_ONLY_PREFIX or PARTY_ONLY_KEYS[k] then
            remove[#remove + 1] = k
        end
    end
    for _, k in ipairs(remove) do t[k] = nil end
    -- Deep-copy here too, not just for the inherited keys above: `position` is the first
    -- TABLE-valued override, and a raw assignment would make DF.RaidDefaults.position and
    -- RAID_DEFAULT_OVERRIDES.position the same table -- one stray mutation of the "default"
    -- would then rewrite the shipped default for the rest of the session.
    for k, v in pairs(RAID_DEFAULT_OVERRIDES) do
        t[k] = (type(v) == "table") and CopyDefaultsDeep(v) or v
    end
    return t
end)()

-- ============================================================
-- RAID AUTO PROFILES DEFAULTS
-- ============================================================
-- Auto profiles allow automatic switching of raid frame settings
-- based on content type (instanced, open world, mythic) and raid size

DF.RaidAutoProfilesDefaults = {
    enabled = false,  -- Master enable for auto profiles feature
    
    -- Instanced/PvP content (raids, dungeons, battlegrounds, arenas)
    -- Range: 1-40 players
    instanced = {
        profiles = {}  -- Array of profiles: {name, min, max, overrides = {}}
    },
    
    -- Open World content (world bosses, outdoor groups)
    -- Range: 1-40 players
    openWorld = {
        profiles = {}  -- Array of profiles: {name, min, max, overrides = {}}
    },
    
    -- Mythic raiding (difficulty ID 16)
    -- Fixed at 20 players, no range needed
    mythic = {
        profile = nil  -- Single profile: {name = "Mythic Setup", overrides = {}} or nil if not configured
    },
}

function DF:GetGlobalDB()
    DandersFramesDB_v2 = DandersFramesDB_v2 or {}
    DandersFramesDB_v2.global = DandersFramesDB_v2.global or {}
    for k, v in pairs(DF.GlobalDefaults) do
        if DandersFramesDB_v2.global[k] == nil then
            -- DeepCopy table defaults so the SavedVariable never shares a reference with
            -- DF.GlobalDefaults (else editing the saved value would mutate the template).
            DandersFramesDB_v2.global[k] = (type(v) == "table" and DF.DeepCopy) and DF:DeepCopy(v) or v
        end
    end
    return DandersFramesDB_v2.global
end

