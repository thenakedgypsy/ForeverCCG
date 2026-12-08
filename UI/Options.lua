--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
TTS = TTS or {}
TTS.Options = TTS.Options or {}
local O = TTS.Options
local L = TTS.L
local Loc = TTS.Locale

-- =========================================================================
-- SAVED SETTINGS (TTS_Options)
-- =========================================================================
local DEFAULTS = {
    tooltipDelay = 0,       -- seconds before a tooltip appears
    extendedTooltipDelay = 0.8,  -- seconds between each further layer of detail after that
    tooltipScale = 1,       -- size of tooltips and their detail panels (Tooltips.lua)
    mobCardPreview = true,  -- card shown beside creature tooltips (MobTooltip.lua)
    mobCardDetached = false,    -- that card in a window of its own instead (MobTooltip.lua)
    mobCardManualScale = false, -- that card at mobCardScale instead of the tooltip's height
    mobCardScale = 1,           -- (1 = 150 x 212 at the UI's scale)
    mobCardMaxHeight = 0,       -- tallest the card grows following the tooltip, in UI pixels (0 = no limit)
    mobCardWindow = {},         -- the detached window's x, y, scale and minimised state
    tooltipPanels = {       -- kinds of detail panel stacked beside tooltips (Tooltips.lua)
        keyword  = true,
        ability  = true,
        effect   = true,
        status   = true,
        symbol   = true,
        attached = true,    -- cards attached to a permanent or affecting it
    },
    boardScale = 1,         -- game board size (Board.lua)
    deckBuilderScale = 1,   -- Deckbuilder size (DeckBuilder.lua)
    mainScale = 1,          -- main window size (MainFrame.lua, TTS:AddScaleGrip in Dialog.lua)
    guideScale = 1,         -- Collection Guide size (CollectionGuide.lua)
    endlessScale = 1,       -- Eternity Draft window size (Endless.lua)
    optionsScale = 1,       -- Settings window size (Options.lua)
    boardBackgrounds = true, -- themed image behind the battlefield in solo encounters (Board.lua)
    cardControls = "both",   -- "click", "drag" or "both" (CardDrag.lua)
    cardZoneArt = true,      -- a piece of its zone's map behind each creature's model (Board.lua)
    animateCards = true,     -- played cards fly from the hand to the battlefield (Board.lua)
    cardEffects = true,      -- animations and spell visuals on battlefield models (CardFX.lua)
    autoPayMana = true,      -- casting taps the prayers it needs (the board's Auto-pay checkbox)
    autoPassBlocks = true,   -- no blocks possible: pass on blocking after a second (the board's Auto-pass checkbox)
    gameLogFolded = false,   -- the board's game log folded up to its title (Board.lua)
    boardLocked = false,     -- the board can't be dragged (the board's Lock checkbox)
    actNudge = true,         -- "It's you to act" flashes after a wait on us (Board.lua)
    actNudgeWait = 10,       -- seconds of that wait
    windowOpacity = 1,       -- factor on every window's background opacity (WINDOWS SECTION)
    windowLayer = 0,         -- steps every window's strata moves (Core\Layer.lua)
    npcMinimap = true,       -- card NPCs on the minimap (UI\NpcTracker.lua)
    npcWorldMap = true,      -- card NPCs on the world map
    cardToasts = true,       -- a rare, boss or foil card found pops up at the screen's edge (UI\CardToast.lua)
    toastTier = "all",       -- which cards pop up: "all", "rare" (rare kinds and up) or "big" (foils and boss cards)
    toastSound = true,       -- the pop-up's loot sound and the creature's voice
    toastHoverHold = true,   -- a pop-up stays while the mouse is over it (up to a limit)
    toastDuration = 6,       -- seconds a pop-up stays once turned over (foils and boss cards 2 more)
    toastScale = 1,          -- the pop-up's size
    -- toastPos: where it was dragged to, { x, y } of its right edge from the screen's (unset: the default)
    guildShouts = true,      -- foils and boss cards told to the guild, and theirs shown to us
    emotes = {               -- the /e emotes the addon sends (TTS.Dialog:EmoteAllowed)
        enabled     = true,  -- master switch
        matchStart  = true,  -- a PvP game accepted
        matchResult = true,  -- PvP results, NPC duels, cleared dungeons
        cards       = true,  -- pack foils, NPC gifts, prize and beta cards
        animations  = true,  -- the /cheer, /cry or /thank after one
    },
    uiMotion = true,         -- windows and buttons animate a little (UI\Motion.lua)
    mainExpand = {},         -- the main window's sections (collect, build, battle, pve, pvp): false = folded (MainFrame.lua)
    sound = {
        enabled   = true,   -- master switch (also the board's Sounds checkbox)
        creatures = true,
        cards     = true,
        ui        = true,
        combat    = true,
        turn      = true,
    },
}

local DELAY_MIN, DELAY_MAX, DELAY_STEP = 0, 2, 0.1
local EXTENDED_MAX = 3
local SCALE_MIN, SCALE_MAX, SCALE_STEP = 0.5, 2, 0.05
local NUDGE_MIN, NUDGE_MAX = 5, 60   -- "It's you to act" wait, in seconds

-- Sound categories shown under the master switch, in order (label / tooltip: options.sound.<key>[.desc])
O.SOUND_CATEGORIES = { "creatures", "cards", "ui", "combat", "turn" }

-- Tooltip detail panels that can be switched off, in order (label / tooltip: options.tipPanel.<key>[.desc])
O.TOOLTIP_PANELS = { "keyword", "ability", "effect", "status", "symbol", "attached" }

local function MergeDefaults(db, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(db[k]) ~= "table" then db[k] = {} end
            MergeDefaults(db[k], v)
        elseif db[k] == nil then
            db[k] = v
        end
    end
end

function O:GetDB()
    if type(TTS_Options) ~= "table" then TTS_Options = {} end
    MergeDefaults(TTS_Options, DEFAULTS)
    -- The NPC markers started out off by default; saves from then hold that "off", so they're
    -- switched on once (npcMarkersOn marks it done, and a player's own choice after it stands)
    if not TTS_Options.npcMarkersOn then
        TTS_Options.npcMarkersOn = true
        TTS_Options.npcMinimap, TTS_Options.npcWorldMap = true, true
    end
    return TTS_Options
end

function O:Get(key)
    return self:GetDB()[key]
end

function O:Set(key, value)
    self:GetDB()[key] = value
end

function O:GetSound(category)
    return self:GetDB().sound[category]
end

function O:SetSound(category, on)
    self:GetDB().sound[category] = on and true or false
end

-- =========================================================================
-- SOUND SWITCHES
-- Sound.lua's master switch (S.enabled) is saved here, and each category
-- gates the entry points that play it.
-- =========================================================================
local S = TTS.Sound
local E = TTS.Engine

-- True if sounds of this category may play (category nil = master switch only)
function S:IsOn(category)
    if not self.enabled then return false end
    if not category then return true end
    return O:GetSound(category) ~= false
end

local origSetEnabled = S.SetEnabled
function S:SetEnabled(on)
    origSetEnabled(self, on)
    O:SetSound("enabled", self.enabled)
    if O.SyncControls then O:SyncControls() end
end

local origPlayUI = S.PlayUI
function S:PlayUI(name)
    if not self:IsOn("ui") then return end
    return origPlayUI(self, name)
end

local origQueueCreature = S.QueueCreature
function S:QueueCreature(kind, cardId, perm)
    if not self:IsOn("creatures") then return end
    return origQueueCreature(self, kind, cardId, perm)
end

if E and E.PlayNonCreatureCardSound then
    local origPrayerSound = E.PlayNonCreatureCardSound
    function E:PlayNonCreatureCardSound()
        if not S:IsOn("cards") then return end
        return origPrayerSound(self)
    end
end

if E and E.PlaySpellCastSound then
    local origSpellSound = E.PlaySpellCastSound
    function E:PlaySpellCastSound(...)
        if not S:IsOn("cards") then return end
        return origSpellSound(self, ...)
    end
end

-- =========================================================================
-- OPTIONS WINDOW (same look as the main window)
-- =========================================================================
local backdropTemplate = BackdropTemplateMixin and "BackdropTemplate" or nil
local PANEL_BG     = { 0.04, 0.04, 0.04, 0.70 }
local PANEL_BORDER = { 0.60, 0.56, 0.48, 1 }

local F = CreateFrame("Frame", "TTS_OptionsFrame", UIParent, backdropTemplate)
TTS.OptionsFrame = F
F:SetSize(362, 640)
F:SetPoint("CENTER")
TTS.SetLayer(F, "DIALOG")
F:SetToplevel(true)
F:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 }
})
F:EnableMouse(true)
F:SetMovable(true)
F:RegisterForDrag("LeftButton")
F:SetScript("OnDragStart", F.StartMoving)
F:SetScript("OnDragStop", F.StopMovingOrSizing)
F:Hide()
tinsert(UISpecialFrames, "TTS_OptionsFrame")   -- Escape closes it

local titleBar = F:CreateTexture(nil, "ARTWORK")
titleBar:SetPoint("TOPLEFT", 12, -12)
titleBar:SetPoint("TOPRIGHT", -12, -12)
titleBar:SetHeight(25)
titleBar:SetColorTexture(0, 0, 0, 0.35)

local titleLine = F:CreateTexture(nil, "ARTWORK")
titleLine:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", 0, 0)
titleLine:SetPoint("TOPRIGHT", titleBar, "BOTTOMRIGHT", 0, 0)
titleLine:SetHeight(1)
titleLine:SetColorTexture(1, 0.82, 0, 0.55)

local title = F:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -11)
Loc:Bind(title, "options.title")
do  -- the grey Forever: CCG tag after the title, as on Rules & Guide
    local tag = F:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    tag:SetPoint("LEFT", title, "RIGHT", 10, -1)
    tag:SetText("Forever: CCG")
end

local closeBtn = CreateFrame("Button", nil, F, "UIPanelCloseButton")
closeBtn:SetScript("OnClick", TTS.CloseParent)   -- (not HideUIPanel: blocked in combat)
closeBtn:SetPoint("TOPRIGHT", -2, -2)

local footer = F:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
footer:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -20, 14)
footer:SetText("Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy")

-- The sections scroll between the title and the footer (the mouse wheel scrolls them too);
-- the content's height is set once they're all made (end of DEVELOPER SECTION)
local WHEEL_STEP = 60   -- px per notch
local scroll = CreateFrame("ScrollFrame", "TTS_OptionsScroll", F, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", F, "TOPLEFT", 14, -42)
scroll:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -34, 32)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(312, 1)
scroll:SetScrollChild(content)
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(self, delta)
    local v = self:GetVerticalScroll() - delta * WHEEL_STEP
    self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), v)))
end)

-- Tooltip-bordered panel with a gold section header (locale key) and divider
local function CreateSection(labelKey, h)
    local p = CreateFrame("Frame", nil, content, backdropTemplate)
    p:SetSize(312, h)
    p:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 }
    })
    p:SetBackdropColor(PANEL_BG[1], PANEL_BG[2], PANEL_BG[3], PANEL_BG[4])
    p:SetBackdropBorderColor(PANEL_BORDER[1], PANEL_BORDER[2], PANEL_BORDER[3], PANEL_BORDER[4])

    local header = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    header:SetPoint("TOPLEFT", 10, -9)
    Loc:Bind(header, labelKey)

    local line = p:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", 8, -24)
    line:SetPoint("TOPRIGHT", -8, -24)
    line:SetHeight(1)
    line:SetColorTexture(1, 0.82, 0, 0.30)
    return p
end

-- Checkbox labelled with locale key (tooltip: key .. ".desc"); the label is part of the click area
local function CreateCheck(parent, x, y, key)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 1)
    Loc:Bind(cb.label, key)
    Loc:OnReady(function() cb:SetHitRectInsets(0, -(cb.label:GetStringWidth() + 4), 0, 0) end)
    do
        cb:SetScript("OnEnter", function(self)
            if TTS.Tooltip then TTS.Tooltip:ShowText(self, "ANCHOR_RIGHT", L(key), L(key .. ".desc")) end
        end)
        cb:SetScript("OnLeave", function(self)
            if TTS.Tooltip then TTS.Tooltip:Hide(self) end
        end)
    end
    return cb
end

local function SetCheckEnabled(cb, enabled)
    if enabled then
        cb:Enable()
        cb.label:SetFontObject("GameFontHighlightSmall")
    else
        cb:Disable()
        cb.label:SetFontObject("GameFontDisableSmall")
    end
end

-- =========================================================================
-- SOUND SECTION
-- =========================================================================
local soundSection = CreateSection("options.sound", 182)
soundSection:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -4)

local masterCheck = CreateCheck(soundSection, 10, -30, "options.sound.enable")
masterCheck:SetScript("OnClick", function(self)
    S:SetEnabled(self:GetChecked())
end)

local categoryChecks = {}
for i, cat in ipairs(O.SOUND_CATEGORIES) do
    local cb = CreateCheck(soundSection, 30, -30 - i * 24, "options.sound." .. cat)
    cb:SetScript("OnClick", function(self)
        O:SetSound(cat, self:GetChecked())
    end)
    categoryChecks[cat] = cb
end

-- =========================================================================
-- TOOLTIP SECTION
-- =========================================================================
local tipSection = CreateSection("options.tooltips", 308)
tipSection:SetPoint("TOPLEFT", soundSection, "BOTTOMLEFT", 0, -8)

-- Slider labelled with locale labelKey (tooltip: labelKey .. ".desc"), snapped to step and saved
-- under key. Its ends are labelled with edgeKey (value * edgeMul); ShowValue is set by the caller.
-- parent: the section it sits in (default the tooltip section).
local function CreateSlider(name, labelKey, y, minValue, maxValue, step, key, edgeKey, edgeMul, parent)
    parent = parent or tipSection
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, y)
    Loc:Bind(text, labelKey)

    local value = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    value:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -14, y)

    local slider = CreateFrame("Slider", name, parent, backdropTemplate)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(284, 17)
    slider:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, y - 18)
    slider:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 }
    })
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:SetMinMaxValues(minValue, maxValue)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end

    local lowText = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    lowText:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 2, 0)
    Loc:Bind(lowText, edgeKey, minValue * (edgeMul or 1))

    local highText = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    highText:SetPoint("TOPRIGHT", slider, "BOTTOMRIGHT", -2, 0)
    Loc:Bind(highText, edgeKey, maxValue * (edgeMul or 1))

    slider.valueText = value
    slider.parts = { text, value, lowText, highText }   -- (font strings on the section; shown with it)
    slider:SetScript("OnValueChanged", function(self, v)
        v = math.floor(v / step + 0.5) * step
        O:Set(key, v)
        self:ShowValue(v)
    end)
    slider:SetScript("OnEnter", function(self)
        if TTS.Tooltip then TTS.Tooltip:ShowText(self, "ANCHOR_RIGHT", L(labelKey), L(labelKey .. ".desc")) end
    end)
    slider:SetScript("OnLeave", function(self)
        if TTS.Tooltip then TTS.Tooltip:Hide(self) end
    end)
    slider.key = key
    return slider
end

-- Slider for a delay setting, in seconds from DELAY_MIN
local function CreateDelaySlider(name, labelKey, y, maxValue, key)
    local slider = CreateSlider(name, labelKey, y, DELAY_MIN, maxValue, DELAY_STEP, key, "options.secondsShort")
    function slider:ShowValue(v)
        if v <= 0 then
            self.valueText:SetText(L("options.instant"))
        else
            self.valueText:SetText(L("options.seconds", v))
        end
    end
    return slider
end

local scaleSlider = CreateSlider("TTS_OptionsTooltipScaleSlider", "options.tooltipScale",
    -34, SCALE_MIN, SCALE_MAX, SCALE_STEP, "tooltipScale", "options.percent", 100)
function scaleSlider:ShowValue(v)
    self.valueText:SetText(L("options.percent", math.floor(v * 100 + 0.5)))
end

local delaySlider = CreateDelaySlider("TTS_OptionsDelaySlider", "options.tooltipDelay",
    -92, DELAY_MAX, "tooltipDelay")

local extendedSlider = CreateDelaySlider("TTS_OptionsExtendedDelaySlider", "options.extendedDelay",
    -150, EXTENDED_MAX, "extendedTooltipDelay")

-- The creature tooltip's card (MobTooltip.lua): on or off, detached into its own window,
-- and a manual size (its slider, and the size preview, only while that's ticked)
local LayoutTipSection   -- (below, once the panel switches are made)

local function MobCardChanged()
    if TTS.MobTooltip and TTS.MobTooltip.OptionsChanged then TTS.MobTooltip:OptionsChanged() end
    if LayoutTipSection then LayoutTipSection() end
end

local mobCardCheck = CreateCheck(tipSection, 10, -202, "options.mobCardPreview")
mobCardCheck:SetScript("OnClick", function(self)
    O:Set("mobCardPreview", self:GetChecked() and true or false)
    MobCardChanged()
end)

local detachCheck = CreateCheck(tipSection, 30, -226, "options.mobCardDetached")
detachCheck:SetScript("OnClick", function(self)
    O:Set("mobCardDetached", self:GetChecked() and true or false)
    MobCardChanged()
end)

local function ShowCardSizePreview()
    if TTS.MobTooltip and TTS.MobTooltip.ShowScalePreview then TTS.MobTooltip:ShowScalePreview(F) end
end

local manualScaleCheck = CreateCheck(tipSection, 30, -250, "options.mobCardManualScale")
manualScaleCheck:SetScript("OnClick", function(self)
    O:Set("mobCardManualScale", self:GetChecked() and true or false)
    MobCardChanged()
    if self:GetChecked() then ShowCardSizePreview() end
end)

local CARD_SCALE_MIN, CARD_SCALE_MAX = 0.4, 2
local cardScaleSlider = CreateSlider("TTS_OptionsMobCardScaleSlider", "options.mobCardScale",
    -278, CARD_SCALE_MIN, CARD_SCALE_MAX, SCALE_STEP, "mobCardScale", "options.percent", 100)
function cardScaleSlider:ShowValue(v)
    self.valueText:SetText(L("options.percent", math.floor(v * 100 + 0.5)))
end
-- The preview shows while the slider is hovered or moved, and a moment after
local syncingCardScale = false   -- (set by SyncControls)
cardScaleSlider:HookScript("OnValueChanged", function(self)
    if self:IsVisible() and not syncingCardScale then
        ShowCardSizePreview()
        if TTS.MobTooltip and TTS.MobTooltip.OptionsChanged then TTS.MobTooltip:OptionsChanged() end
    end
end)
cardScaleSlider:HookScript("OnUpdate", function(self)
    if self:IsMouseOver() then ShowCardSizePreview() end
end)

-- The tallest the card grows while it follows the tooltip's height (manual size off), in the
-- same place as the size slider (only one of them shows). Far right: no limit (saved as 0).
local CARD_HEIGHT_MIN, CARD_HEIGHT_MAX = 100, 500   -- (MAX = no limit)
local cardHeightSlider = CreateSlider("TTS_OptionsMobCardHeightSlider", "options.mobCardMaxHeight",
    -278, CARD_HEIGHT_MIN, CARD_HEIGHT_MAX, 10, "mobCardMaxHeight", "options.pixels")
function cardHeightSlider:ShowValue(v)
    if not v or v <= 0 or v >= CARD_HEIGHT_MAX then
        self.valueText:SetText(L("options.noLimit"))
    else
        self.valueText:SetText(L("options.pixels", v))
    end
end
Loc:Bind(cardHeightSlider.parts[4], "options.noLimit")   -- (its right end)
cardHeightSlider:HookScript("OnValueChanged", function(self, v)
    if v >= CARD_HEIGHT_MAX then O:Set("mobCardMaxHeight", 0) end
    if self:IsVisible() and TTS.MobTooltip and TTS.MobTooltip.OptionsChanged then TTS.MobTooltip:OptionsChanged() end
end)

-- Which kinds of detail panel stack beside tooltips: three columns of switches
local panelsText = tipSection:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
Loc:Bind(panelsText, "options.tipPanels")

local panelChecks = {}
for i, kind in ipairs(O.TOOLTIP_PANELS) do
    local cb = CreateCheck(tipSection, 0, 0, "options.tipPanel." .. kind)
    cb:SetScript("OnClick", function(self)
        O:GetDB().tooltipPanels[kind] = self:GetChecked() and true or false
    end)
    panelChecks[kind] = cb
    cb.index = i
end

-- =========================================================================
-- BOARD SECTION
-- =========================================================================
local boardSection = CreateSection("options.board", 260)
boardSection:SetPoint("TOPLEFT", tipSection, "BOTTOMLEFT", 0, -8)

local backgroundCheck = CreateCheck(boardSection, 10, -30, "options.backgrounds")
backgroundCheck:SetScript("OnClick", function(self)
    O:Set("boardBackgrounds", self:GetChecked() and true or false)
    if TTS.BoardFrame and TTS.BoardFrame.RefreshBackground then TTS.BoardFrame:RefreshBackground() end
end)

-- Zone art behind each creature's model (Board.lua, CARD ZONE ART): the cards on show
-- repaint at once, the rest when next drawn
local zoneArtCheck = CreateCheck(boardSection, 10, -54, "options.cardZoneArt")
zoneArtCheck:SetScript("OnClick", function(self)
    O:Set("cardZoneArt", self:GetChecked() and true or false)
    if TTS.Engine and TTS.Engine.inMatch then TTS.Engine:RefreshUI() end
    local D = TTS.DeckBuilderFrame
    if D and D:IsShown() and D.RefreshAll then D:RefreshAll() end
end)

local animateCheck = CreateCheck(boardSection, 10, -78, "options.animate")
animateCheck:SetScript("OnClick", function(self)
    O:Set("animateCards", self:GetChecked() and true or false)
end)

local effectsCheck = CreateCheck(boardSection, 10, -102, "options.cardEffects")
effectsCheck:SetScript("OnClick", function(self)
    O:Set("cardEffects", self:GetChecked() and true or false)
    if TTS.CardFX then TTS.CardFX:OptionChanged() end
end)

-- "It's you to act" and how long the game waits on you before it shows (greyed out while off)
local nudgeSlider = CreateSlider("TTS_OptionsActNudgeSlider", "options.actNudgeWait",
    -154, NUDGE_MIN, NUDGE_MAX, 1, "actNudgeWait", "options.secondsShort", nil, boardSection)
function nudgeSlider:ShowValue(v)
    self.valueText:SetText(L("options.secondsWhole", v))
end

local nudgeCheck = CreateCheck(boardSection, 10, -126, "options.actNudge")
nudgeCheck:SetScript("OnClick", function(self)
    O:Set("actNudge", self:GetChecked() and true or false)
    nudgeSlider:SetAlpha(self:GetChecked() and 1 or 0.4)
end)

local controlsText = boardSection:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
controlsText:SetPoint("TOPLEFT", boardSection, "TOPLEFT", 14, -214)
Loc:Bind(controlsText, "options.controls")

-- One choice of how cards are played; saved as cardControls (label / tooltip: options.controls.<mode>[.desc])
local CONTROL_MODES = { "click", "drag", "both" }
local controlRadios = {}
for i, mode in ipairs(CONTROL_MODES) do
    local key = "options.controls." .. mode
    local rb = CreateFrame("CheckButton", nil, boardSection, "UIRadioButtonTemplate")
    rb:SetPoint("TOPLEFT", boardSection, "TOPLEFT", 14 + (i - 1) * 90, -232)
    rb.label = rb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rb.label:SetPoint("LEFT", rb, "RIGHT", 4, 1)
    Loc:Bind(rb.label, key)
    Loc:OnReady(function() rb:SetHitRectInsets(0, -(rb.label:GetStringWidth() + 6), 0, 0) end)
    rb:SetScript("OnClick", function()
        O:Set("cardControls", mode)
        for _, other in ipairs(controlRadios) do other:SetChecked(other == rb) end
        if TTS.ApplyCardControls then TTS.ApplyCardControls() end
    end)
    rb:SetScript("OnEnter", function(self)
        if TTS.Tooltip then TTS.Tooltip:ShowText(self, "ANCHOR_RIGHT", L(key), L(key .. ".desc")) end
    end)
    rb:SetScript("OnLeave", function(self)
        if TTS.Tooltip then TTS.Tooltip:Hide(self) end
    end)
    rb.key = mode
    controlRadios[i] = rb
end

-- =========================================================================
-- WINDOWS SECTION
-- Window opacity: one factor on the background of every Forever: CCG window and panel in
-- it, from each one's own (so a see-through panel stays lighter than a solid one); cards,
-- text and borders are untouched. Each frame with a backdrop gets a SetBackdropColor that
-- applies the factor, so colours painted later (hover, highlights) keep it. Windows are
-- walked when they show and every OPACITY_WALK seconds while shown, for panels made since.
-- =========================================================================
-- =========================================================================
-- CARD NPCS SECTION
-- Where the card game's NPCs are (UI\NpcTracker.lua), each way off until switched on.
-- (Kept on O rather than in locals: the file's main chunk has many already.)
-- =========================================================================
O.npcSection = CreateSection("options.npcs", 82)
O.npcSection:SetPoint("TOPLEFT", boardSection, "BOTTOMLEFT", 0, -8)
O.npcChecks = {}
for i, key in ipairs({ "npcMinimap", "npcWorldMap" }) do
    local cb = CreateCheck(O.npcSection, 10, -30 - (i - 1) * 24, "options." .. key)
    cb:SetScript("OnClick", function(self)
        O:Set(key, self:GetChecked() and true or false)
        if TTS.NpcTracker then TTS.NpcTracker:Refresh(key) end
    end)
    O.npcChecks[key] = cb
end

-- =========================================================================
-- COLLECTION SECTION
-- The weekly backup reminder (Core\CollectionCode.lua). (On O: few locals left here.)
-- =========================================================================
O.collectionSection = CreateSection("options.collection", 58)
O.collectionSection:SetPoint("TOPLEFT", O.npcSection, "BOTTOMLEFT", 0, -8)
O.backupCheck = CreateCheck(O.collectionSection, 10, -30, "options.backupReminder")
O.backupCheck:SetScript("OnClick", function(self)
    O:Set("backupReminder", self:GetChecked() and true or false)
end)

-- =========================================================================
-- CARD POP-UPS SECTION
-- The toasts for rare, boss and foil cards found (UI\CardToast.lua): on or off, foils and
-- boss cards only, their sound, holding while hovered, how long they stay and their size,
-- with a test button (it can be dragged where it should go) and one putting it back at the
-- screen's right edge. The guild shout-outs too. (In a function of its own: the file's main
-- chunk is near Lua's 200 locals.)
-- =========================================================================
;(function()
    local s = CreateSection("options.toasts", 310)
    s:SetPoint("TOPLEFT", O.collectionSection, "BOTTOMLEFT", 0, -8)
    O.toastSection = s
    O.toastChecks = {}
    local checks = {
        { "cardToasts", 10, -30 },
        { "toastSound", 30, -98 },
        { "toastHoverHold", 30, -122 },
        { "guildShouts", 10, -146 },
    }

    -- Which cards pop up: every card, rare kinds and up, or foils and boss cards only
    -- (toastTier; label / tooltip: options.toastTier.<tier>[.desc])
    local tierText = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tierText:SetPoint("TOPLEFT", s, "TOPLEFT", 34, -58)
    Loc:Bind(tierText, "options.toastTier")
    O.toastTierRadios = {}
    for i, tier in ipairs({ "all", "rare", "big" }) do
        local key = "options.toastTier." .. tier
        local rb = CreateFrame("CheckButton", nil, s, "UIRadioButtonTemplate")
        rb:SetPoint("TOPLEFT", s, "TOPLEFT", 34 + (i - 1) * 90, -74)
        rb.label = rb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rb.label:SetPoint("LEFT", rb, "RIGHT", 4, 1)
        Loc:Bind(rb.label, key)
        Loc:OnReady(function() rb:SetHitRectInsets(0, -(rb.label:GetStringWidth() + 6), 0, 0) end)
        rb:SetScript("OnClick", function()
            O:Set("toastTier", tier)
            O:SyncToastControls()
        end)
        rb:SetScript("OnEnter", function(self)
            if TTS.Tooltip then TTS.Tooltip:ShowText(self, "ANCHOR_RIGHT", L(key), L(key .. ".desc")) end
        end)
        rb:SetScript("OnLeave", function(self) if TTS.Tooltip then TTS.Tooltip:Hide(self) end end)
        rb.tier, rb.text = tier, tierText
        O.toastTierRadios[i] = rb
    end
    for _, c in ipairs(checks) do
        local key = c[1]
        local cb = CreateCheck(s, c[2], c[3], "options." .. key)
        cb:SetScript("OnClick", function(self)
            O:Set(key, self:GetChecked() and true or false)
            if O.SyncToastControls then O:SyncToastControls() end
        end)
        O.toastChecks[key] = cb
    end

    local duration = CreateSlider("TTS_OptionsToastDurationSlider", "options.toastDuration",
        -178, 3, 15, 1, "toastDuration", "options.secondsShort", 1, s)
    function duration:ShowValue(v) self.valueText:SetText(L("options.secondsShort", v)) end
    local size = CreateSlider("TTS_OptionsToastScaleSlider", "options.toastScale",
        -226, 0.6, 1.6, 0.05, "toastScale", "options.percent", 100, s)
    function size:ShowValue(v) self.valueText:SetText(L("options.percent", math.floor(v * 100 + 0.5))) end
    size:HookScript("OnValueChanged", function() if TTS.CardToast then TTS.CardToast:ApplyPlacement() end end)
    O.toastSliders = { duration, size }

    local function Button(key, x, onClick)
        local b = CreateFrame("Button", nil, s, "UIPanelButtonTemplate")
        b:SetSize(140, 22)
        b:SetPoint("TOPLEFT", s, "TOPLEFT", x, -276)
        Loc:Bind(b, key)
        b:SetScript("OnClick", onClick)
        b:SetScript("OnEnter", function(self)
            if TTS.Tooltip then TTS.Tooltip:ShowText(self, "ANCHOR_RIGHT", L(key), L(key .. ".desc")) end
        end)
        b:SetScript("OnLeave", function(self) if TTS.Tooltip then TTS.Tooltip:Hide(self) end end)
        return b
    end
    O.toastTestBtn = Button("options.toastTest", 12, function()
        if TTS.CardToast then TTS.CardToast:SlashCommand("") end
    end)
    O.toastResetBtn = Button("options.toastReset", 160, function()
        if TTS.CardToast then TTS.CardToast:ResetPosition() end
    end)

    -- The pop-up's own settings grey out while pop-ups are off
    function O:SyncToastControls()
        local db = self:GetDB()
        for key, cb in pairs(self.toastChecks) do cb:SetChecked(db[key] ~= false) end
        local on = db.cardToasts ~= false
        for _, key in ipairs({ "toastSound", "toastHoverHold" }) do
            SetCheckEnabled(self.toastChecks[key], on)
        end
        local tier = TTS.CardToast and TTS.CardToast:TierSetting() or "all"
        for _, rb in ipairs(self.toastTierRadios) do
            rb:SetChecked(rb.tier == tier)
            if on then rb:Enable() else rb:Disable() end
            rb.label:SetFontObject(on and "GameFontHighlightSmall" or "GameFontDisableSmall")
        end
        self.toastTierRadios[1].text:SetFontObject(on and "GameFontHighlightSmall" or "GameFontDisableSmall")
        for _, sl in ipairs(self.toastSliders) do
            local v = tonumber(db[sl.key]) or (sl.key == "toastScale" and 1 or 6)
            sl:SetValue(v)
            sl:ShowValue(v)
            sl:SetAlpha(on and 1 or 0.4)
        end
        if on then self.toastTestBtn:Enable() else self.toastTestBtn:Disable() end
    end
end)()

-- =========================================================================
-- EMOTES SECTION
-- The /e emotes the addon sends (TTS.Dialog:EmoteAllowed): a master switch and one per
-- kind, under a note asking players to leave them on. The note wraps, so the switches
-- hang from it and the section's height follows it (SyncEmoteControls).
-- =========================================================================
O.EMOTE_KINDS = { "matchStart", "matchResult", "cards", "animations" }
;(function()
    local s = CreateSection("options.emotes", 200)
    s:SetPoint("TOPLEFT", O.toastSection, "BOTTOMLEFT", 0, -8)
    O.emoteSection = s

    local note = s:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    note:SetPoint("TOPLEFT", s, "TOPLEFT", 12, -32)
    note:SetWidth(288)
    note:SetJustifyH("LEFT")
    note:SetTextColor(0.55, 0.85, 0.55)
    Loc:Bind(note, "options.emotes.note")
    O.emoteNote = note

    local function Toggle(cb, kind)
        cb:SetScript("OnClick", function(self)
            O:GetDB().emotes[kind] = self:GetChecked() and true or false
            O:SyncEmoteControls()
        end)
    end

    local master = CreateCheck(s, 0, 0, "options.emotes.enabled")
    master:ClearAllPoints()
    master:SetPoint("TOPLEFT", note, "BOTTOMLEFT", -2, -6)
    Toggle(master, "enabled")
    O.emoteMaster = master

    O.emoteChecks = {}
    for i, kind in ipairs(O.EMOTE_KINDS) do
        local cb = CreateCheck(s, 0, 0, "options.emotes." .. kind)
        cb:ClearAllPoints()
        cb:SetPoint("TOPLEFT", master, "TOPLEFT", 20, -i * 24)
        Toggle(cb, kind)
        O.emoteChecks[kind] = cb
    end

    -- The kinds grey out while the master switch is off
    function O:SyncEmoteControls()
        local db = self:GetDB().emotes
        local on = db.enabled ~= false
        self.emoteMaster:SetChecked(on)
        for kind, cb in pairs(self.emoteChecks) do
            cb:SetChecked(db[kind] ~= false)
            SetCheckEnabled(cb, on)
        end
        local h = 32 + math.ceil(self.emoteNote:GetStringHeight()) + 6 + (#self.EMOTE_KINDS + 1) * 24 + 10
        if math.abs(self.emoteSection:GetHeight() - h) > 0.5 then
            self.emoteSection:SetHeight(h)
            if self.UpdateContentHeight then self.UpdateContentHeight() end
        end
    end
end)()

local windowSection = CreateSection("options.windows", 148)
windowSection:SetPoint("TOPLEFT", O.emoteSection, "BOTTOMLEFT", 0, -8)

local OPACITY_ROOTS = { "TTS_MainDialog", "TTS_BoardFrame", "TTS_BoardRestoreFrame", "TTS_OptionsFrame",
    "TTS_DeckBuilderFrame", "TTS_DeckPicker", "TTS_RulesFrame", "TTS_SoloSelectFrame", "TTS_DungeonEntryFrame",
    "TTS_WaitingRoomFrame", "TTS_ChoicePopup", "TTS_HeroChoice", "TTS_QuickStart", "TTS_TutorialCoach",
    "TTS_NpcGossipPanel", "TTS_CardLinkPreview", "TTS_MatchLogCopyFrame", "TTS_PvPRecordFrame", "TTS_MobCardWindow", "TTS_KeybindFrame" }
local OPACITY_WALK = 1   -- seconds
local adopted = setmetatable({}, { __mode = "k" })   -- frame -> its own colour { r, g, b, a, set }

local function OpacityFactor() return tonumber(O:Get("windowOpacity")) or 1 end

local function PaintOpacity(f, c)
    c.set(f, c[1], c[2], c[3], math.min(1, (c[4] or 1) * OpacityFactor()))
end

-- Takes over a frame's background colour (once it has a backdrop)
local function Adopt(f)
    if adopted[f] or not (f.GetBackdropColor and f.SetBackdropColor) then return end
    local ok, r, g, b, a = pcall(f.GetBackdropColor, f)
    if not ok or not r then return end
    local c = { r, g, b, a or 1, set = f.SetBackdropColor }
    adopted[f] = c
    f.SetBackdropColor = function(self, r2, g2, b2, a2)
        c[1], c[2], c[3], c[4] = r2, g2, b2, a2 or 1
        PaintOpacity(self, c)
    end
    PaintOpacity(f, c)
end

local function Walk(f)
    Adopt(f)
    for _, child in ipairs({ f:GetChildren() }) do Walk(child) end
end

-- Walks every shown window (frames made since are taken over too)
function O:WalkWindows()
    for _, name in ipairs(OPACITY_ROOTS) do
        local f = _G[name]
        if f and f.IsShown and f:IsShown() then Walk(f) end
    end
end

-- Repaints everything taken over with the current factor
function O:ApplyOpacity()
    self:WalkWindows()
    for f, c in pairs(adopted) do PaintOpacity(f, c) end
end

local opacitySlider = CreateSlider("TTS_OptionsOpacitySlider", "options.windowOpacity",
    -30, 0.2, 1.5, 0.05, "windowOpacity", "options.percent", 100, windowSection)
function opacitySlider:ShowValue(v)
    self.valueText:SetText(L("options.percent", math.floor(v * 100 + 0.5)))
end
opacitySlider:HookScript("OnValueChanged", function() O:ApplyOpacity() end)

-- The layer every window sits on, against the rest of the UI (Core\Layer.lua). (On O: few
-- locals left here.)
;(function()
    local Layer = TTS.Layer
    local NAMES = { [-2] = "options.windowLayer.lowest", [-1] = "options.windowLayer.low",
        [0] = "options.windowLayer.normal", [1] = "options.windowLayer.high" }
    local s = CreateSlider("TTS_OptionsLayerSlider", "options.windowLayer",
        -88, Layer.MIN, Layer.MAX, 1, "windowLayer", NAMES[Layer.MIN], nil, windowSection)
    Loc:Bind(s.parts[4], NAMES[Layer.MAX])   -- (its right end)
    function s:ShowValue(v)
        self.valueText:SetText(L(NAMES[math.floor((v or 0) + 0.5)] or NAMES[0]))
    end
    s:HookScript("OnValueChanged", function() Layer:Apply() end)
    O.layerSlider = s
end)()

-- Windows opening, buttons and panels moving a little (UI\Motion.lua)
O.motionCheck = CreateCheck(windowSection, 10, -122, "options.uiMotion")
O.motionCheck:SetScript("OnClick", function(self) O:Set("uiMotion", self:GetChecked() and true or false) end)

-- =========================================================================
-- KEY BINDINGS SECTION
-- A button opening the Key Bindings popout beside this window (UI\Keybinds.lua). (On O: few
-- locals left here.)
-- =========================================================================
;(function()
    local s = CreateSection("options.keybinds", 66)
    s:SetPoint("TOPLEFT", windowSection, "BOTTOMLEFT", 0, -8)
    O.keybindSection = s
    local b = CreateFrame("Button", nil, s, "UIPanelButtonTemplate")
    b:SetSize(170, 22)
    b:SetPoint("TOPLEFT", s, "TOPLEFT", 12, -32)
    Loc:Bind(b, "options.keybinds.open")
    b:SetScript("OnClick", function() if TTS.Keybinds then TTS.Keybinds:Toggle(F) end end)
    b:SetScript("OnEnter", function(self)
        if TTS.Tooltip then TTS.Tooltip:ShowText(self, "ANCHOR_RIGHT", L("options.keybinds.open"), L("options.keybinds.open.desc")) end
    end)
    b:SetScript("OnLeave", function(self) if TTS.Tooltip then TTS.Tooltip:Hide(self) end end)
end)()

-- =========================================================================
-- LANGUAGE SECTION
-- A button showing the saved choice; clicking it lists the installed
-- languages (English plus the ForeverCCG_Languages pack). A new choice is
-- used after a /reload.
-- =========================================================================
local langSection = CreateSection("options.language", 66)
langSection:SetPoint("TOPLEFT", O.keybindSection, "BOTTOMLEFT", 0, -8)

local langButton = CreateFrame("Button", nil, langSection, "UIPanelButtonTemplate")
langButton:SetSize(170, 22)
langButton:SetPoint("TOPLEFT", langSection, "TOPLEFT", 12, -32)

local reloadButton = CreateFrame("Button", nil, langSection, "UIPanelButtonTemplate")
reloadButton:SetSize(110, 22)
reloadButton:SetPoint("LEFT", langButton, "RIGHT", 8, 0)
Loc:Bind(reloadButton, "options.language.reloadNow")
reloadButton:SetScript("OnClick", function() if ReloadUI then ReloadUI() end end)
reloadButton:Hide()

local function ChoiceLabel(choice)
    if choice == "auto" then
        return L("locale.auto", Loc:NameOf(Loc:Resolve("auto")))
    end
    return Loc:NameOf(choice)
end

-- (on the window, not the button: inside the scrolled content it would be cut off at the
-- scroll area's edge; it closes when the options scroll)
local langList = CreateFrame("Frame", nil, F, backdropTemplate)
TTS.SetLayer(langList, "FULLSCREEN_DIALOG")
langList:SetPoint("TOPLEFT", langButton, "BOTTOMLEFT", 0, -2)
langList:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 }
})
langList:SetBackdropColor(0, 0, 0, 0.95)
langList:Hide()
scroll:HookScript("OnVerticalScroll", function() langList:Hide() end)
local langRows = {}

local function PickLanguage(choice)
    langList:Hide()
    Loc:SetChoice(choice)
    langButton:SetText(ChoiceLabel(choice))
    local changed = choice ~= Loc.loadedChoice
    reloadButton:SetShown(changed)
    if changed and DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cFFFFD200[TTSE]|r " .. L("locale.reload"))
    end
end

local function OpenLanguageList()
    local choices = { "auto" }
    for _, lang in ipairs(Loc:Available()) do choices[#choices + 1] = lang.code end
    for i, choice in ipairs(choices) do
        local row = langRows[i]
        if not row then
            row = CreateFrame("Button", nil, langList)
            row:SetSize(160, 18)
            row:SetPoint("TOPLEFT", langList, "TOPLEFT", 6, -6 - (i - 1) * 18)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.text:SetPoint("LEFT", 4, 0)
            langRows[i] = row
        end
        row.text:SetText(ChoiceLabel(choice))
        row:SetScript("OnClick", function() PickLanguage(choice) end)
        row:Show()
    end
    for i = #choices + 1, #langRows do langRows[i]:Hide() end
    langList:SetSize(172, 12 + #choices * 18)
    langList:Show()
end

langButton:SetScript("OnClick", function()
    if langList:IsShown() then langList:Hide() else OpenLanguageList() end
end)
langButton:SetScript("OnEnter", function(self)
    if TTS.Tooltip then TTS.Tooltip:ShowText(self, "ANCHOR_RIGHT", L("options.language"), L("options.language.desc")) end
end)
langButton:SetScript("OnLeave", function(self)
    if TTS.Tooltip then TTS.Tooltip:Hide(self) end
end)

-- =========================================================================
-- DEVELOPER SECTION
-- The last game's log, for bug reports (MatchRecorder.lua)
-- =========================================================================
local devSection = CreateSection("options.dev", 66)
devSection:SetPoint("TOPLEFT", langSection, "BOTTOMLEFT", 0, -8)

local copyLogButton = CreateFrame("Button", nil, devSection, "UIPanelButtonTemplate")
copyLogButton:SetSize(170, 22)
copyLogButton:SetPoint("TOPLEFT", devSection, "TOPLEFT", 12, -32)
Loc:Bind(copyLogButton, "options.dev.copyLog")
copyLogButton:SetScript("OnClick", function()
    if TTS.MatchRecorder then TTS.MatchRecorder:ShowCopyWindow() end
end)
copyLogButton:SetScript("OnEnter", function(self)
    if TTS.Tooltip then TTS.Tooltip:ShowText(self, "ANCHOR_RIGHT", L("options.dev.copyLog"), L("options.dev.copyLog.desc")) end
end)
copyLogButton:SetScript("OnLeave", function(self)
    if TTS.Tooltip then TTS.Tooltip:Hide(self) end
end)

-- The scrolled content: every section, the gaps between them, and a little room at each end
local function UpdateContentHeight()
    local h = 8
    for _, section in ipairs({ soundSection, tipSection, boardSection, O.npcSection, O.collectionSection, O.toastSection, O.emoteSection, windowSection, O.keybindSection, langSection, devSection }) do
        h = h + section:GetHeight() + 8
    end
    content:SetHeight(h)
end
O.UpdateContentHeight = UpdateContentHeight

-- The tooltip section below the creature card switches: the card size slider shows only
-- while manual scaling is ticked (and can apply), and the detail panel switches follow it.
-- Switches that can't apply are greyed out (no card, or a detached one sized by its window).
LayoutTipSection = function()
    local db = O:GetDB()
    local cardOn = db.mobCardPreview ~= false
    local detached = db.mobCardDetached == true
    SetCheckEnabled(detachCheck, cardOn)
    SetCheckEnabled(manualScaleCheck, cardOn and not detached)

    local showSlider = cardOn and not detached and db.mobCardManualScale == true
    cardScaleSlider:SetShown(showSlider)
    for _, part in ipairs(cardScaleSlider.parts) do part:SetShown(showSlider) end
    if not showSlider and TTS.MobTooltip and TTS.MobTooltip.HideScalePreview then
        TTS.MobTooltip:HideScalePreview()
    end

    -- Following the tooltip's height instead: its height limit, in the same place
    local showHeight = cardOn and not detached and not showSlider
    cardHeightSlider:SetShown(showHeight)
    for _, part in ipairs(cardHeightSlider.parts) do part:SetShown(showHeight) end

    local panelsY = (showSlider or showHeight) and -342 or -282
    panelsText:ClearAllPoints()
    panelsText:SetPoint("TOPLEFT", tipSection, "TOPLEFT", 14, panelsY)
    for _, cb in pairs(panelChecks) do
        local col, row = (cb.index - 1) % 3, math.floor((cb.index - 1) / 3)
        cb:ClearAllPoints()
        cb:SetPoint("TOPLEFT", tipSection, "TOPLEFT", 10 + col * 100, panelsY - 16 - row * 24)
    end
    tipSection:SetHeight(-panelsY + 74)
    UpdateContentHeight()
end
-- (laid out by SyncControls once the saved settings have loaded)
UpdateContentHeight()

-- =========================================================================
-- SYNC
-- =========================================================================
function O:SyncControls()
    local db = self:GetDB()
    local master = db.sound.enabled and true or false
    masterCheck:SetChecked(master)
    for _, cat in ipairs(O.SOUND_CATEGORIES) do
        local cb = categoryChecks[cat]
        cb:SetChecked(db.sound[cat] ~= false)
        SetCheckEnabled(cb, master)
    end
    for _, sl in ipairs({ delaySlider, extendedSlider }) do
        sl:SetValue(db[sl.key] or 0)
        sl:ShowValue(db[sl.key] or 0)
    end
    scaleSlider:SetValue(db.tooltipScale or 1)
    scaleSlider:ShowValue(db.tooltipScale or 1)
    mobCardCheck:SetChecked(db.mobCardPreview ~= false)
    detachCheck:SetChecked(db.mobCardDetached == true)
    manualScaleCheck:SetChecked(db.mobCardManualScale == true)
    syncingCardScale = true   -- (setting the slider here doesn't call up the size preview)
    cardScaleSlider:SetValue(db.mobCardScale or 1)
    syncingCardScale = false
    cardScaleSlider:ShowValue(db.mobCardScale or 1)
    local maxH = tonumber(db.mobCardMaxHeight) or 0
    cardHeightSlider:SetValue(maxH > 0 and maxH or CARD_HEIGHT_MAX)
    cardHeightSlider:ShowValue(maxH)
    LayoutTipSection()
    for kind, cb in pairs(panelChecks) do cb:SetChecked(db.tooltipPanels[kind] ~= false) end
    if TTS.BoardFrame and TTS.BoardFrame.soundCheck then
        TTS.BoardFrame.soundCheck:SetChecked(master)
    end
    backgroundCheck:SetChecked(db.boardBackgrounds ~= false)
    animateCheck:SetChecked(db.animateCards ~= false)
    effectsCheck:SetChecked(db.cardEffects ~= false)
    zoneArtCheck:SetChecked(db.cardZoneArt ~= false)
    for key, cb in pairs(O.npcChecks) do cb:SetChecked(db[key] == true) end
    O.backupCheck:SetChecked(db.backupReminder ~= false)
    O:SyncToastControls()
    O:SyncEmoteControls()
    nudgeCheck:SetChecked(db.actNudge ~= false)
    nudgeSlider:SetValue(db.actNudgeWait or 10)
    nudgeSlider:ShowValue(db.actNudgeWait or 10)
    nudgeSlider:SetAlpha(db.actNudge ~= false and 1 or 0.4)
    opacitySlider:SetValue(db.windowOpacity or 1)
    opacitySlider:ShowValue(db.windowOpacity or 1)
    O.layerSlider:SetValue(db.windowLayer or 0)
    O.layerSlider:ShowValue(db.windowLayer or 0)
    O.motionCheck:SetChecked(db.uiMotion ~= false)
    local mode = TTS.CardControls and TTS.CardControls() or "both"
    for _, rb in ipairs(controlRadios) do rb:SetChecked(rb.key == mode) end
    langButton:SetText(ChoiceLabel(Loc:GetChoice()))
end

F:SetScript("OnShow", function()
    O:SyncControls()
end)

F:SetScript("OnHide", function()
    langList:Hide()
    if TTS.MobTooltip and TTS.MobTooltip.HideScalePreview then TTS.MobTooltip:HideScalePreview() end
    if TTS.Tooltip then TTS.Tooltip:Hide() end
end)

-- Resizing: drag the bottom-right grip to scale the whole window (saved). After the
-- SetScript("OnShow") above, as the grip hooks OnShow to put the saved size back
F:SetClampedToScreen(true)
TTS:AddScaleGrip(F, "optionsScale")

-- =========================================================================
-- LOADING
-- Saved settings arrive with ADDON_LOADED; button click sounds are hooked at
-- login like the other windows (Sound.lua).
-- =========================================================================
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == "ForeverCCG" then
        S.enabled = O:GetDB().sound.enabled and true or false
        O:SyncControls()
    elseif event == "PLAYER_LOGIN" then
        S:HookButtons(F)
        -- Window opacity (WINDOWS SECTION): every window is made by now. Each is taken
        -- over as it shows, and panels made later on are picked up while it's shown.
        for _, name in ipairs(OPACITY_ROOTS) do
            local f = _G[name]
            if f and f.HookScript then f:HookScript("OnShow", function(self) Walk(self) end) end
        end
        O:ApplyOpacity()
        local walker, since = CreateFrame("Frame"), 0
        walker:SetScript("OnUpdate", function(_, elapsed)
            since = since + elapsed
            if since < OPACITY_WALK then return end
            since = 0
            O:WalkWindows()
        end)
    end
end)