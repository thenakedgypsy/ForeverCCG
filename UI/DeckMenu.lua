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

-- =========================================================================
-- YOUR DECKS
-- TTS_SavedDecks is a plain list of { name, cards }, as long as the player likes, with no gaps
-- and never empty. TTS_ActiveDeckIndex is the one being edited and played. An index can move
-- when a deck is deleted: anything that waits (a dialog) keeps the deck's own table and asks
-- TTS:DeckIndex for its place.
-- =========================================================================
local function NumberedName(n)
    return L("deck.numbered", n)
end

-- "Default Deck" for the first, then "Deck <n>", skipping names in use
local function NewDeckName()
    local decks = TTS_SavedDecks
    if #decks == 0 then return L("deck.defaultName") end
    local used = {}
    for _, deck in ipairs(decks) do used[deck.name or ""] = true end
    local n = #decks + 1
    while used[NumberedName(n)] do n = n + 1 end
    return NumberedName(n)
end

function TTS:EnsureDeckSlots()
    if type(TTS_SavedDecks) ~= "table" then TTS_SavedDecks = {} end
    local decks = TTS_SavedDecks
    local active = tonumber(TTS_ActiveDeckIndex) or 1

    -- Close any gap, keeping the order (and the active deck the active one)
    local total, valid = 0, 0
    for i, deck in pairs(decks) do
        total = total + 1
        if type(i) == "number" and type(deck) == "table" then valid = valid + 1 end
    end
    local inOrder = total == valid
    for i = 1, valid do
        if type(decks[i]) ~= "table" then inOrder = false break end
    end
    if not inOrder then
        local places, kept = {}, {}
        for i, deck in pairs(decks) do
            if type(i) == "number" and type(deck) == "table" then places[#places + 1] = i end
        end
        table.sort(places)
        local newActive = 1
        for n, i in ipairs(places) do
            kept[n] = decks[i]
            if i == active then newActive = n end
        end
        wipe(decks)
        for n, deck in ipairs(kept) do decks[n] = deck end
        active = newActive
    end

    if #decks == 0 then decks[1] = { name = L("deck.defaultName"), cards = {} } end
    for i, deck in ipairs(decks) do
        if type(deck.cards) ~= "table" then deck.cards = {} end
        if not deck.name then deck.name = (i == 1) and L("deck.defaultName") or NumberedName(i) end
    end
    if not decks[active] then active = 1 end
    TTS_ActiveDeckIndex = active
end

-- A deck's place in the list (nil once it's deleted)
function TTS:DeckIndex(deck)
    for i, d in ipairs(TTS_SavedDecks or {}) do
        if d == deck then return i end
    end
end

-- Adds a deck at the end of the list; returns its place. name, cards: optional
function TTS:AddDeck(name, cards)
    self:EnsureDeckSlots()
    if not name or name == "" then name = NewDeckName() end
    local i = #TTS_SavedDecks + 1
    TTS_SavedDecks[i] = { name = name, cards = cards or {} }
    return i
end

-- Deletes a deck. The active deck stays active; if it's the one deleted, the next one is (or
-- the last). There is always a deck left: the only one is replaced by an empty one.
function TTS:DeleteDeck(index)
    self:EnsureDeckSlots()
    if not TTS_SavedDecks[index] then return false end
    table.remove(TTS_SavedDecks, index)
    if index < TTS_ActiveDeckIndex then TTS_ActiveDeckIndex = TTS_ActiveDeckIndex - 1 end
    TTS_ActiveDeckIndex = math.max(1, math.min(TTS_ActiveDeckIndex, #TTS_SavedDecks))
    self:EnsureDeckSlots()
    return true
end

-- =========================================================================
-- LIST SCROLLING
-- A thin scroll bar for a list that shows a few of its rows at a time.
--   local bar = TTS.CreateListScroll(parent, onScroll)
--   bar:Fit(total, visible [, offset])  returns the offset to draw from; hides the bar when
--                                       everything fits
--   bar:Wheel(delta)                    from the list's OnMouseWheel
--   bar:Reveal(i, visible)              the offset that has row i in view, for Fit
-- onScroll() redraws the list (which calls Fit again).
-- =========================================================================
function TTS.CreateListScroll(parent, onScroll)
    local bar = CreateFrame("Slider", nil, parent)
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(8)
    bar:SetFrameLevel(parent:GetFrameLevel() + 5)   -- over the rows' ends
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    bar:EnableMouse(true)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(1, 1, 1, 0.08)
    local thumb = bar:CreateTexture(nil, "ARTWORK")
    thumb:SetColorTexture(0.85, 0.75, 0.45, 0.8)
    thumb:SetSize(8, 28)
    bar:SetThumbTexture(thumb)
    bar.offset, bar.max = 0, 0

    local function Clamp(self, offset)
        return math.max(0, math.min(offset, self.max))
    end

    function bar:Fit(total, visible, offset)
        self.max = math.max(0, total - visible)
        self.offset = Clamp(self, offset or self.offset)
        self.fitting = true   -- (setting it isn't the player moving it)
        self:SetMinMaxValues(0, self.max)
        self:SetValue(self.offset)
        self.fitting = false
        self:SetShown(self.max > 0)
        return self.offset
    end

    function bar:Wheel(delta)
        local offset = Clamp(self, self.offset - delta)
        if offset == self.offset then return end
        self.offset = offset
        onScroll()
    end

    function bar:Reveal(i, visible)
        return math.max(math.min(self.offset, i - 1), i - visible)
    end

    bar:SetScript("OnValueChanged", function(self, value)
        value = math.floor(value + 0.5)
        if self.fitting or value == self.offset then return end
        self.offset = value
        onScroll()
    end)
    return bar
end

-- =========================================================================
-- DECK MENU
-- The list of your decks that opens under a button: one menu, shared by every button that
-- opens it (the Deckbuilder's, the deck viewer's). A click anywhere else closes it, and so does
-- hiding the button.
--   TTS.DeckMenu:Attach(button, opts)   clicking the button opens and closes the menu
-- opts:
--   onPick(i)       a deck was clicked
--   onNew()         optional: "New Deck", under the list
--   onRename(i)     optional: a right-click
--   onDelete(i)     optional: the X at the end of each deck's line
--   disabled(i)     optional: true for a deck that can't be picked
--   ticked          true: tick the active deck
--   hint            optional: locale key of the text under a deck's name in its tooltip
-- =========================================================================
local GOLD, GREY, GREEN = "|cFFFFD200", "|cFF8A8A8A", "|cFF33DD33"
local ROW_H, MAX_ROWS, MIN_W = 20, 14, 220

local DM = { rows = {} }
TTS.DeckMenu = DM

local menu, catcher, scroll, owner, opts

function DM:Close()
    if menu then menu:Hide() end
end

function DM:IsOpen()
    return owner ~= nil
end

-- What a line does once the menu is out of the way
local function Act(fn, i)
    DM:Close()
    if fn then fn(i) end
end

local function Refresh(offset)
    local decks = TTS_SavedDecks
    local shown = math.min(#decks, MAX_ROWS)
    local first = scroll:Fit(#decks, MAX_ROWS, offset)
    local hasBar = #decks > MAX_ROWS
    for n, row in ipairs(DM.rows) do
        local i = first + n
        local deck = n <= shown and decks[i] or nil
        row.index = deck and i or nil
        row:SetShown(deck ~= nil)
        if deck then
            local off = opts.disabled and opts.disabled(i) or false
            local active = opts.ticked and i == TTS_ActiveDeckIndex
            row:SetEnabled(not off)
            row.check:SetShown(active and true or false)
            row.text:SetText((off and GREY or active and GOLD or "|cFFFFFFFF") .. deck.name .. "|r")
            row.count:SetText((TTS:IsDeckPlayable(deck) and GREEN or GREY) .. TTS:DeckCardCount(deck) .. "|r")
            row.delete:SetShown(opts.onDelete ~= nil)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, -6 - (n - 1) * ROW_H)
            row:SetPoint("TOPRIGHT", menu, "TOPRIGHT", hasBar and -18 or -6, -6 - (n - 1) * ROW_H)
            row.count:ClearAllPoints()
            row.count:SetPoint("RIGHT", row, "RIGHT", opts.onDelete and -22 or -4, 0)
        end
    end

    local h = 12 + shown * ROW_H
    scroll:SetHeight(shown * ROW_H)
    DM.newRow:SetShown(opts.onNew ~= nil)
    if opts.onNew then
        DM.newRow:ClearAllPoints()
        DM.newRow:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, -10 - shown * ROW_H)
        DM.newRow:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -6, -10 - shown * ROW_H)
        h = h + ROW_H + 4
    end
    menu:SetHeight(h)
end

local function Row(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_H)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(row)
    hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    hl:SetBlendMode("ADD")
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 18, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    return row
end

local function DeckRow()
    local row = Row(menu)
    row.check = row:CreateTexture(nil, "OVERLAY")
    row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    row.check:SetSize(14, 14)
    row.check:SetPoint("LEFT", 2, 0)
    row.count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("RIGHT", row.count, "LEFT", -6, 0)

    row.delete = CreateFrame("Button", nil, row)
    row.delete:SetSize(14, 14)
    row.delete:SetPoint("RIGHT", -3, 0)
    row.delete:SetNormalTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
    row.delete:SetHighlightTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Highlight")
    row.delete:SetScript("OnClick", function() Act(opts.onDelete, row.index) end)
    row.delete:SetScript("OnEnter", function(self)
        TTS.Tooltip:ShowText(self, "ANCHOR_RIGHT", L("db.deleteDeck"))
    end)
    row.delete:SetScript("OnLeave", function(self) TTS.Tooltip:Hide(self) end)

    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if opts.onRename then Act(opts.onRename, self.index) end
            return
        end
        Act(opts.onPick, self.index)
    end)
    row:SetScript("OnEnter", function(self)
        local deck = opts.hint and self.index and TTS_SavedDecks[self.index]
        if deck then TTS.Tooltip:ShowText(self, "ANCHOR_RIGHT", deck.name, L(opts.hint)) end
    end)
    row:SetScript("OnLeave", function(self) TTS.Tooltip:Hide(self) end)
    return row
end

local function Build()
    catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    TTS.SetLayer(catcher, "FULLSCREEN_DIALOG")
    catcher:SetFrameLevel(1)
    catcher:RegisterForClicks("AnyUp")
    catcher:SetScript("OnClick", function() DM:Close() end)
    catcher:Hide()

    menu = CreateFrame("Frame", "TTS_DeckMenu", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    DM.frame = menu
    TTS.SetLayer(menu, "FULLSCREEN_DIALOG")
    menu:SetFrameLevel(10)
    menu:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 }
    })
    menu:SetBackdropColor(0.02, 0.02, 0.02, 0.95)
    menu:SetBackdropBorderColor(0.85, 0.75, 0.45, 1)
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu:EnableMouseWheel(true)
    menu:Hide()
    menu:SetScript("OnHide", function()
        catcher:Hide()
        TTS.Tooltip:Hide()
        owner = nil
    end)

    scroll = TTS.CreateListScroll(menu, function() Refresh() end)
    scroll:SetPoint("TOPRIGHT", -7, -6)
    DM.scroll = scroll
    menu:SetScript("OnMouseWheel", function(_, delta) scroll:Wheel(delta) end)

    for n = 1, MAX_ROWS do DM.rows[n] = DeckRow() end

    DM.newRow = Row(menu)
    local plus = DM.newRow:CreateTexture(nil, "OVERLAY")
    plus:SetTexture("Interface\\Buttons\\UI-PlusButton-Up")
    plus:SetSize(14, 14)
    plus:SetPoint("LEFT", 2, 0)
    DM.newRow.text:SetPoint("RIGHT", -4, 0)
    DM.newRow.text:SetTextColor(0.2, 0.87, 0.2)
    Loc:Bind(DM.newRow.text, "db.newDeck")
    DM.newRow:SetScript("OnClick", function() Act(opts.onNew) end)
    local line = DM.newRow:CreateTexture(nil, "ARTWORK")
    line:SetPoint("BOTTOMLEFT", DM.newRow, "TOPLEFT", 2, 1)
    line:SetPoint("BOTTOMRIGHT", DM.newRow, "TOPRIGHT", -2, 1)
    line:SetHeight(1)
    line:SetColorTexture(1, 0.82, 0, 0.30)
end

function DM:Open(button, options)
    if not menu then Build() end
    local again = owner == button
    self:Close()
    if again then return end   -- (a second click closes it)
    TTS:EnsureDeckSlots()
    TTS.Tooltip:Hide()
    owner, opts = button, options
    -- Drawn at the size of the window it's opened from (the Deckbuilder can be scaled)
    menu:SetScale(button:GetEffectiveScale() / UIParent:GetEffectiveScale())
    menu:SetWidth(math.max(button:GetWidth(), MIN_W))
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -2)
    Refresh(scroll:Reveal(TTS_ActiveDeckIndex, MAX_ROWS))
    catcher:Show()
    menu:Show()
end

function DM:Attach(button, options)
    button:SetScript("OnClick", function(self) DM:Open(self, options) end)
    button:HookScript("OnHide", function(self)
        if owner == self then DM:Close() end
    end)
end
