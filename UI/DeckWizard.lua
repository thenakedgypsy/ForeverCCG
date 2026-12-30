--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
TTS = TTS or {}
local L = TTS.L
local Loc = TTS.Locale
local TT = TTS.Tooltip
local DB = TTS.DeckBuilderFrame
local SD = TTS.SmartDeck
local UI = DB.UI
local STYLE = UI.STYLE

-- =========================================================================
-- DECK WIZARD
-- The simple deck wizard, over the Deckbuilder's card pool. Three screens: colours (one or
-- two, or "Choose for me"), a theme out of up to six your cards have enough of (or "Strongest
-- cards"), and a preview of the deck. "Use This Deck" saves it over the open deck and "Save as
-- New Deck" adds one; nothing is saved before that. "More options" opens the longer wizard (UI\SmartDeck.lua), which
-- comes back here for its preview. The deck itself is built by UI\SmartDeck.lua.
--   TTS:ToggleDeckWizard()
--   TTS.DeckWizard:Preview(picks, fromMore)   builds from the longer wizard's picks
-- =========================================================================
local MAX_COLORS = 2
local PAD = 22
local INNER = UI.LAYOUT.POOL_W - 2 * PAD
local GAP = 8
local GOLD, GREY, ORANGE = "|cFFFFD200", "|cFF8A8A8A", "|cFFFFA500"

local W = CreateFrame("Frame", "TTS_DeckWizard", DB)
TTS.DeckWizard = W
W:Hide()
W:SetSize(UI.LAYOUT.POOL_W, UI.LAYOUT.PANEL_H)
W:SetPoint("TOPLEFT", DB, "TOPLEFT", UI.LAYOUT.PAD, UI.LAYOUT.PANEL_TOP)
TTS.SetLayer(W, "HIGH")   -- over the cards of the pool
UI.Skin(W, STYLE.windowBg, STYLE.windowBorder, "dialog")
W:EnableMouse(true)
W:EnableMouseWheel(true)   -- (or the pool under it turns its pages)
W:SetScript("OnMouseWheel", function() end)

local screen = 1           -- 1 colours, 2 themes, 3 preview
local colors = {}          -- { W = true, ... }
local themes               -- those on screen 2
local job, decks, shown    -- the build under way; its decks, and which is on show
local fromMore             -- the preview is of the longer wizard's picks

local function ColorList()
    local list = {}
    for _, col in ipairs(SD.COLORS) do
        if colors[col] then list[#list + 1] = col end
    end
    return list
end

local function Highlight(b, rgb)
    if rgb then
        UI.SetBg(b, rgb[1] * 0.28, rgb[2] * 0.28, rgb[3] * 0.28, 1)
        UI.SetBorder(b, rgb[1], rgb[2], rgb[3], 1)
    else
        local bg, border = STYLE.controlBg, STYLE.controlBorder
        UI.SetBg(b, bg[1], bg[2], bg[3], 1)
        UI.SetBorder(b, border[1], border[2], border[3], 1)
    end
end

-- =========================================================================
-- FRAME
-- =========================================================================
do
    -- Nothing of the pool shows through
    local bg = W:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", 11, -11)
    bg:SetPoint("BOTTOMRIGHT", -11, 11)
    bg:SetColorTexture(0.07, 0.06, 0.05, 1)

    local close = CreateFrame("Button", nil, W, "UIPanelCloseButton")
    close:SetScript("OnClick", TTS.CloseParent)
    close:SetPoint("TOPRIGHT", -4, -4)
end

local stepText = W:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
stepText:SetPoint("TOPRIGHT", -44, -22)
local title = W:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", PAD, -20)
local desc = W:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
desc:SetPoint("TOPLEFT", PAD, -44)
desc:SetWidth(INNER)
desc:SetJustifyH("LEFT")

-- A big button: its name, and a smaller line under it
local function BigButton(parent, w, h)
    local b = UI.CreateFlatButton(parent, w, h, "")
    Loc:Unbind(b.label)   -- set below
    b.label:SetFontObject("GameFontNormal")
    b.label:ClearAllPoints()
    b.label:SetPoint("BOTTOMLEFT", b, "LEFT", 8, 2)
    b.label:SetPoint("BOTTOMRIGHT", b, "RIGHT", -8, 2)
    b.label:SetJustifyH("CENTER")
    b.sub = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    b.sub:SetPoint("TOPLEFT", b, "LEFT", 8, -3)
    b.sub:SetPoint("TOPRIGHT", b, "RIGHT", -8, -3)
    b.sub:SetJustifyH("CENTER")
    b.sub:SetWordWrap(false)
    return b
end

-- =========================================================================
-- SCREEN 1: COLOURS
-- =========================================================================
local colorScreen = CreateFrame("Frame", nil, W)
colorScreen:SetPoint("TOPLEFT", PAD, -90)
colorScreen:SetSize(INNER, 400)
local colorBtns = {}

local anyBtn = BigButton(colorScreen, INNER, 60)
anyBtn:SetPoint("TOPLEFT", 0, -100 - GAP)
anyBtn:SetScript("OnClick", function()
    wipe(colors)
    W:GoTo(2)
end)

do
    local w = math.floor((INNER - (#SD.COLORS - 1) * GAP) / #SD.COLORS)
    for i, col in ipairs(SD.COLORS) do
        local b = BigButton(colorScreen, w, 100)
        b:SetPoint("TOPLEFT", (i - 1) * (w + GAP), 0)
        b:SetScript("OnClick", function()
            if colors[col] then
                colors[col] = nil
            elseif #ColorList() < MAX_COLORS then
                colors[col] = true
            end
            W:Refresh()
        end)
        colorBtns[col] = b
    end
end

local function RefreshColors()
    local counts, all = SD.ColorCounts()
    local full = #ColorList() >= MAX_COLORS
    for col, b in pairs(colorBtns) do
        b.label:SetText(SD.ValueName("colors", col))
        b.sub:SetText(L("wiz.themeCards", counts[col]))
        b.tooltipTitle, b.tooltipText = SD.ValueName("colors", col), SD.ValueText("colors", col)
        Highlight(b, colors[col] and SD.SPHERE_RGB[col])
        b:SetAlpha((full and not colors[col] or counts[col] == 0) and 0.5 or 1)
    end
    anyBtn.label:SetText(L("wiz.any"))
    anyBtn.sub:SetText(L("wiz.any.desc"))
    return all
end

-- =========================================================================
-- SCREEN 2: THEMES
-- =========================================================================
local themeScreen = CreateFrame("Frame", nil, W)
themeScreen:SetPoint("TOPLEFT", PAD, -90)
themeScreen:SetSize(INNER, 400)
local themeBtns = {}
local THEME_W, THEME_H = math.floor((INNER - 2 * GAP) / 3), 70

local noThemes = themeScreen:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
noThemes:SetPoint("TOPLEFT", 0, 0)
noThemes:SetWidth(INNER)
noThemes:SetJustifyH("LEFT")
Loc:Bind(noThemes, "wiz.noThemes")

-- theme: { cat, value }, or nil for the strongest cards
local function BuildTheme(theme)
    local picks = { colors = {}, types = {}, factions = {}, zones = {}, keywords = {}, effects = {}, classes = {},
        pace = "balanced", mix = "balanced" }
    for col in pairs(colors) do picks.colors[col] = true end
    if theme then picks[theme.cat][theme.value] = true end
    W:Preview(picks)
end

local strongBtn = BigButton(themeScreen, INNER, 60)
strongBtn:SetScript("OnClick", function() BuildTheme(nil) end)

local function RefreshThemes()
    themes = themes or SD.SuggestThemes(colors)
    for i, theme in ipairs(themes) do
        local b = themeBtns[i]
        if not b then
            b = BigButton(themeScreen, THEME_W, THEME_H)
            b:SetPoint("TOPLEFT", ((i - 1) % 3) * (THEME_W + GAP), -math.floor((i - 1) / 3) * (THEME_H + GAP))
            b:SetScript("OnClick", function(self) BuildTheme(self.theme) end)
            themeBtns[i] = b
        end
        b.theme = theme
        local name = SD.ValueName(theme.cat, theme.value)
        b.label:SetText(name)
        b.sub:SetText(L("wiz.themeCards", theme.count))
        local text = SD.ValueText(theme.cat, theme.value)
        if text and TTS.FormatSymbols then text = TTS:FormatSymbols(text, 14) end
        b.tooltipTitle, b.tooltipText = name, text
        b:Show()
    end
    for i = #themes + 1, #themeBtns do themeBtns[i]:Hide() end
    noThemes:SetShown(#themes == 0)
    strongBtn:ClearAllPoints()
    strongBtn:SetPoint("TOPLEFT", 0, -math.max(1, math.ceil(#themes / 3)) * (THEME_H + GAP))
    strongBtn.label:SetText(L("wiz.strongest"))
    strongBtn.sub:SetText(L("wiz.strongest.desc"))
end

-- =========================================================================
-- SCREEN 3: THE DECK
-- =========================================================================
local preview = CreateFrame("Frame", nil, W)
preview:SetPoint("TOPLEFT", PAD, -66)
preview:SetSize(INNER, 480)

local LIST_H, ROW_H, COL_GAP = 300, 16, 14
local COL_W = math.floor((INNER - COL_GAP) / 2)
local GROUPS = { "Creature", "Spell", "Trap", "Settlement", "Gear", "Prayer" }
local rows = {}

local stats = TTS.CreateDeckStats(preview, 380)
stats.frame:SetPoint("TOPLEFT", 0, -LIST_H - 6)

local note = preview:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
note:SetPoint("TOPLEFT", stats.frame, "TOPRIGHT", 12, -6)
note:SetWidth(INNER - 380 - 12)
note:SetJustifyH("LEFT")
note:SetSpacing(2)

local message = W:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
message:SetPoint("TOPLEFT", PAD, -100)
message:SetWidth(INNER)
message:SetJustifyH("LEFT")

local function Row(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame("Button", nil, preview)
    r.cost = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.cost:SetPoint("RIGHT", -4, 0)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", 4, 0)
    r.name:SetPoint("RIGHT", r.cost, "LEFT", -4, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    r:SetScript("OnEnter", function(self)
        if self.cardId then TT:ShowCard(self, "ANCHOR_RIGHT", self.cardId, { foil = TTS:HasFoil(self.cardId) }) end
    end)
    r:SetScript("OnLeave", function(self) TT:Hide(self) end)
    rows[i] = r
    return r
end

local function ShowList(cards)
    local groups, totals = {}, {}
    for id, count in pairs(cards) do
        local g = DB.GetTypeGroup(TTS.Cards[id])
        groups[g] = groups[g] or {}
        table.insert(groups[g], id)
        totals[g] = (totals[g] or 0) + count
    end
    local entries = {}
    for _, g in ipairs(GROUPS) do
        if groups[g] then
            table.sort(groups[g], function(a, b) return DB.CompareCardsBy("COST", a, b) end)
            entries[#entries + 1] = { group = g, count = totals[g] }
            for _, id in ipairs(groups[g]) do entries[#entries + 1] = { id = id, count = cards[id] } end
        end
    end

    local perCol = math.ceil(#entries / 2)
    if entries[perCol] and entries[perCol].group then perCol = perCol - 1 end   -- no header at a column's foot
    local rowH = math.min(ROW_H, math.floor(LIST_H / math.max(1, perCol, #entries - perCol)))
    for i, e in ipairs(entries) do
        local r = Row(i)
        local second = i > perCol
        r:ClearAllPoints()
        r:SetSize(COL_W, rowH)
        r:SetPoint("TOPLEFT", second and (COL_W + COL_GAP) or 0, -((second and i - perCol or i) - 1) * rowH)
        r.cardId = e.id
        r:EnableMouse(e.id ~= nil)
        if e.group then
            r.name:SetText(GOLD .. L("db.group." .. e.group) .. "|r " .. GREY .. e.count .. "|r")
            r.cost:SetText("")
        else
            local card = TTS.Cards[e.id]
            r.name:SetText(GREY .. e.count .. "x|r " .. TTS:CardName(card))
            r.cost:SetText(card.cost and TTS.FormatSymbols and TTS:FormatSymbols(card.cost, 12) or card.cost or "")
        end
        r:Show()
    end
    for i = #entries + 1, #rows do
        rows[i].cardId = nil
        rows[i]:Hide()
    end
end

-- Builds a deck a frame, so the game keeps running
W:SetScript("OnUpdate", function()
    if not (job and not decks) then return end
    if job:Step() then
        decks, shown = job.decks, 1
        W:Refresh()
    end
end)

function W:Preview(picks, more)
    fromMore = more and true or false
    self.anyColors = next(picks.colors) == nil
    job, decks, shown = SD.NewJob(picks), nil, nil
    screen = 3
    TTS.SmartWizard:Hide()
    if self:IsShown() then self:Refresh() else self:Show() end
end

-- -------------------------------------------------------------------------
-- Saving it
-- -------------------------------------------------------------------------
-- saved: the deck of yours to fill
local function Save(saved, cards)
    saved.cards = {}
    for id, n in pairs(cards) do saved.cards[id] = n end
    DEFAULT_CHAT_FRAME:AddMessage(L("wiz.saved", saved.name))
    if TTS.Sound then TTS.Sound:PlayUI("deckCard") end
    W:Hide()
    DB:RefreshDeck()
end

-- (The addon's own dialog: UI\Dialog.lua)
TTS.Dialog:Register("TTS_WIZARD_DECK", {
    text = "%s",
    button1 = YES or "Yes",
    button2 = NO or "No",
    -- Only while that deck is still the open one, and the Deckbuilder with it
    OnAccept = function(_, data)
        if data and data.deck == TTS_SavedDecks[TTS_ActiveDeckIndex] and DB:IsShown() then Save(data.deck, data.cards) end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
})

-- =========================================================================
-- BUTTONS ALONG THE BOTTOM
-- =========================================================================
local moreBtn = UI.CreatePanelButton(W, 120, 24, "wiz.more")
moreBtn:SetPoint("BOTTOMLEFT", PAD, 18)
moreBtn.tooltipTitle, moreBtn.tooltipText = "wiz.more", "wiz.more.desc"
moreBtn:SetScript("OnClick", function()
    W:Hide()
    TTS.SmartWizard:Show()
end)

local nextBtn = UI.CreatePanelButton(W, 130, 24, "smart.next")
nextBtn:SetPoint("BOTTOMRIGHT", -PAD, 18)
nextBtn:SetScript("OnClick", function() W:GoTo(2) end)

local useBtn = UI.CreatePanelButton(W, 130, 24, "wiz.use")
useBtn:SetPoint("BOTTOMRIGHT", -PAD, 18)
useBtn.tooltipTitle = "wiz.use"
useBtn.tooltipText = function() return L("wiz.use.desc", TTS_SavedDecks[TTS_ActiveDeckIndex].name) end
useBtn:SetScript("OnClick", function()
    local deck = decks and decks[shown]
    if not deck then return end
    TTS:EnsureDeckSlots()
    local saved = TTS_SavedDecks[TTS_ActiveDeckIndex]
    local count = TTS:DeckCardCount(saved)
    if count == 0 then
        Save(saved, deck.cards)
    else
        TTS.Dialog:Popup("TTS_WIZARD_DECK", L("wiz.replace", saved.name, count), nil, { deck = saved, cards = deck.cards })
    end
end)

local newBtn = UI.CreatePanelButton(W, 150, 24, "wiz.useNew")
newBtn:SetPoint("RIGHT", useBtn, "LEFT", -6, 0)
newBtn.tooltipTitle, newBtn.tooltipText = "wiz.useNew", "wiz.useNew.desc"
newBtn:SetScript("OnClick", function()
    local deck = decks and decks[shown]
    if not deck then return end
    TTS_ActiveDeckIndex = TTS:AddDeck()
    Save(TTS_SavedDecks[TTS_ActiveDeckIndex], deck.cards)
end)
W.useBtn, W.newBtn = useBtn, newBtn

local anotherBtn = UI.CreatePanelButton(W, 120, 24, "wiz.another")
anotherBtn:SetPoint("RIGHT", newBtn, "LEFT", -6, 0)
anotherBtn.tooltipTitle, anotherBtn.tooltipText = "wiz.another", "wiz.another.desc"
anotherBtn:SetScript("OnClick", function()
    if not (decks and #decks > 1) then return end
    shown = shown % #decks + 1
    W:Refresh()
end)

local backBtn = UI.CreatePanelButton(W, 90, 24, "smart.back")
backBtn:SetScript("OnClick", function()
    if screen == 3 and fromMore then
        W:Hide()
        TTS.SmartWizard:Show()
    else
        W:GoTo(screen - 1)
    end
end)

-- =========================================================================
-- SHOWING IT
-- =========================================================================
function W:GoTo(n)
    screen = n
    job, decks, shown = nil, nil, nil
    if n < 3 then themes = nil end
    self:Refresh()
end

function W:Refresh()
    if not self:IsShown() then return end
    TTS:EnsureDeckSlots()
    colorScreen:SetShown(screen == 1)
    themeScreen:SetShown(screen == 2)
    stepText:SetText(L("wiz.step", screen))
    moreBtn:SetShown(screen < 3)
    nextBtn:SetShown(screen == 1)
    useBtn:SetShown(screen == 3)
    newBtn:SetShown(screen == 3)
    anotherBtn:SetShown(screen == 3)
    backBtn:SetShown(screen > 1)
    backBtn:ClearAllPoints()
    if screen == 3 then
        backBtn:SetPoint("BOTTOMLEFT", PAD, 18)
    else
        backBtn:SetPoint("BOTTOMRIGHT", -PAD, 18)
    end

    local deck = screen == 3 and decks and decks[shown] or nil
    preview:SetShown(deck ~= nil)
    message:SetText("")
    if screen == 1 then
        title:SetText(L("wiz.colors"))
        desc:SetText(L("wiz.colors.desc"))
        RefreshColors()
        nextBtn:SetEnabled(next(colors) ~= nil)
        return
    elseif screen == 2 then
        title:SetText(L("wiz.themes"))
        desc:SetText(L("wiz.themes.desc"))
        RefreshThemes()
        return
    end

    title:SetText(L("wiz.preview"))
    desc:SetText(L("wiz.preview.desc"))
    useBtn:SetEnabled(deck ~= nil)
    newBtn:SetEnabled(deck ~= nil)
    anotherBtn:SetEnabled(decks ~= nil and #decks > 1)
    if not decks then
        message:SetText(L("wiz.building"))
    elseif not deck then
        message:SetText(L(self.anyColors and "smart.noneOwned" or "smart.noneInColors"))
    else
        ShowList(deck.cards)
        stats:Update(deck.cards)
        local total = TTS:DeckCardCount(deck)
        local lines = { GOLD .. L("wiz.count", shown, #decks) .. "|r",
            L("wiz.full", total, deck.filled, total - deck.filled) }
        local missing = job.others - deck.filled
        if missing > 0 then lines[#lines + 1] = ORANGE .. L("wiz.missing", missing) .. "|r" end
        note:SetText(table.concat(lines, "\n\n"))
    end
end

W:SetScript("OnShow", function(self)
    TTS.SmartWizard:Hide()
    themes = nil   -- (your cards may have changed)
    self:Refresh()
end)
-- Closed: it starts again from the colours (still picked) next time
W:SetScript("OnHide", function()
    screen, job, decks, shown = 1, nil, nil, nil
end)
TTS.SmartWizard:HookScript("OnShow", function() W:Hide() end)
DB:HookScript("OnHide", function() W:Hide() end)

function TTS:ToggleDeckWizard()
    if TTS.SmartWizard:IsShown() then
        TTS.SmartWizard:Hide()
    else
        W:SetShown(not W:IsShown())
    end
end

-- Offered on an empty deck slot as well, under its "this deck is empty" line
local emptyBtn = UI.CreatePanelButton(DB.deckEmptyText:GetParent(), 170, 26, "wiz.button")
emptyBtn:SetPoint("TOP", DB.deckEmptyText, "BOTTOM", 0, -14)
emptyBtn.tooltipTitle, emptyBtn.tooltipText = "wiz.button", "wiz.button.desc"
emptyBtn:SetScript("OnClick", function() W:Show() end)
emptyBtn:Hide()
if hooksecurefunc then
    hooksecurefunc(DB, "RefreshDeck", function() emptyBtn:SetShown(DB.deckEmptyText:IsShown()) end)
end
