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
local DC = TTS.DeckCode
local DB = TTS.DeckBuilderFrame

-- =========================================================================
-- DECK VIEWER
-- Shows a deck: one of yours (Share Deck in the Deckbuilder), one linked in chat, or one from
-- a pasted code (Import Deck). From it the deck can be linked, copied as a code, or saved to
-- your own decks (a new one, or over one of them) with the copies of its cards you own.
-- Links work as card links do (UI\CardLinks.lua): the deck travels in chat as plain text, its
-- tag (Core\DeckCode.lua), and a chat filter turns that into a gold [Deck: <name>] link
-- (|Hgarrmission:ForeverCCG:deck:<code>:<name>|h). The whole deck is in the link, so it opens
-- even when its sender has logged out.
--   TTS:ShowDeck(name, cards, unknown, slot)   slot: its place in your decks, if it's yours
--   TTS:LinkDeck(name, cards)                  puts it in the chat box, opening one if needed
-- =========================================================================
local LINK_PREFIX = "garrmission:ForeverCCG:deck:"
local CHAT_BYTES = 255       -- the longest message chat sends
local NAME_LETTERS = 24      -- as the Deckbuilder's rename popup

local GOLD, GREY, GREEN, RED = "|cFFFFD200", "|cFF8A8A8A", "|cFF33DD33", "|cFFFF4444"
local PAD, LIST_W, LIST_H, ROW_H, COL_GAP = 20, 344, 388, 15, 8
local GROUP_ORDER = { "Creature", "Spell", "Trap", "Settlement", "Gear", "Prayer" }
local SPHERE_RGB = {
    W = { 1.00, 0.82, 0.00 }, U = { 0.40, 0.73, 1.00 }, B = { 0.60, 0.40, 1.00 },
    R = { 1.00, 0.27, 0.27 }, G = { 0.27, 1.00, 0.27 },
}
local NEUTRAL_RGB = { 0.55, 0.55, 0.58 }

local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage(msg) end

local function ShownName(name)
    return (name and name ~= "") and name or L("deckview.unnamed")
end

-- The first letters of a name (a letter can be several bytes)
local function CutLetters(s, letters)
    local n = 0
    for pos = 1, #s do
        local b = s:byte(pos)
        if b < 128 or b >= 192 then
            n = n + 1
            if n > letters then return s:sub(1, pos - 1) end
        end
    end
    return s
end

-- The deck as you could build it: the Deckbuilder's own rules, copy by copy
local function Buildable(cards)
    local deck, ids = { cards = {} }, {}
    for id in pairs(cards) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        for _ = 1, cards[id] do
            if DB.CheckAdd(id, TTS.Cards[id], deck) then break end
            deck.cards[id] = (deck.cards[id] or 0) + 1
        end
    end
    return deck.cards
end

-- =========================================================================
-- LINKING
-- =========================================================================
local function ActiveChatBox()
    local get = (ChatFrameUtil and ChatFrameUtil.GetActiveWindow) or ChatEdit_GetActiveWindow
    return get and get() or nil
end

function TTS:LinkDeck(name, cards)
    local box = ActiveChatBox()
    local tag = DC:Tag(name, cards, CHAT_BYTES - (box and #(box:GetText() or "") or 0))
    if not tag then
        Print(L(DC:Encode(cards) and "deckview.noRoom" or "deckview.empty"))
    elseif box then
        box:Insert(tag)
    else
        local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
        if open then open(tag) end
    end
end

-- Shift-clicking one of your decks while a chat box is open links it. Returns true when the
-- click was for that, so it doesn't also switch to the deck.
function TTS:TryLinkDeck(slot)
    if not (IsShiftKeyDown and IsShiftKeyDown() and ActiveChatBox()) then return false end
    local deck = TTS_SavedDecks and TTS_SavedDecks[slot]
    if not deck then return false end
    self:LinkDeck(deck.name, deck.cards)
    return true
end

-- =========================================================================
-- WINDOW
-- =========================================================================
local V = CreateFrame("Frame", "TTS_DeckViewer", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
TTS.DeckViewer = V
V:SetSize(LIST_W + 2 * PAD, 682)
V:SetPoint("CENTER", -310, 0)   -- clear of the card preview a click on a card opens
V:SetFrameStrata("DIALOG")
V:SetToplevel(true)
V:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 }
})
V:SetClampedToScreen(true)
V:EnableMouse(true)
V:SetMovable(true)
V:RegisterForDrag("LeftButton")
V:SetScript("OnDragStart", V.StartMoving)
V:SetScript("OnDragStop", V.StopMovingOrSizing)
V:Hide()
tinsert(UISpecialFrames, "TTS_DeckViewer")   -- Escape closes it

local close = CreateFrame("Button", nil, V, "UIPanelCloseButton")
close:SetScript("OnClick", TTS.CloseParent)   -- (not HideUIPanel: blocked in combat)
close:SetPoint("TOPRIGHT", -4, -4)

local title = V:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", PAD, -18)
title:SetWidth(LIST_W - 24)
title:SetJustifyH("LEFT")
title:SetWordWrap(false)

local countText = V:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
countText:SetPoint("TOPLEFT", PAD, -42)
local ownedText = V:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
ownedText:SetPoint("TOPRIGHT", -PAD, -42)

local divider = V:CreateTexture(nil, "ARTWORK")
divider:SetPoint("TOPLEFT", PAD, -58)
divider:SetPoint("TOPRIGHT", -PAD, -58)
divider:SetHeight(1)
divider:SetColorTexture(1, 0.82, 0, 0.25)

local listArea = CreateFrame("Frame", nil, V)
listArea:SetPoint("TOPLEFT", PAD, -64)
listArea:SetSize(LIST_W, LIST_H)

local stats = TTS.CreateDeckStats(V, LIST_W)
stats.frame:SetPoint("TOPLEFT", listArea, "BOTTOMLEFT", 0, -8)

local function CreateButton(parent, w, key, tipTitle, tipText)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetNormalFontObject("GameFontNormalSmall")
    b:SetHighlightFontObject("GameFontHighlightSmall")
    b:SetDisabledFontObject("GameFontDisableSmall")
    if key then Loc:Bind(b, key) end
    b:SetScript("OnEnter", function(self) TT:ShowText(self, "ANCHOR_TOP", L(tipTitle), L(tipText)) end)
    b:SetScript("OnLeave", function(self) TT:Hide(self) end)
    return b
end

-- What's shown: { name, cards, unknown, source = the deck of yours it is, code = the link's it came from,
-- mine = the cards as you could build it }
local shown

-- =========================================================================
-- CARD LIST (grouped, flowing into two columns when needed, as the Deckbuilder's)
-- =========================================================================
local rows = {}

local function Row_OnEnter(self)
    if not (self.cardId and shown) then return end
    local want, have = shown.cards[self.cardId], shown.mine[self.cardId] or 0
    TT:ShowCard(self, "ANCHOR_CURSOR", self.cardId, {
        hint = L("deckview.rowHint"),
        header = function(tip)
            if have < want then tip:AddLine(L("deckview.youHave", have, want), 1, 0.27, 0.27) end
            -- Where it's found (CardLinks.lua; the secret cards only give their riddle)
            local how = TTS.CardHow and TTS:CardHow(TTS.Cards[self.cardId])
            if how then tip:AddLine(how, 0.73, 0.73, 0.73, true) end
        end,
    })
end

local function GetRow(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame("Button", nil, listArea)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(r)
    hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    hl:SetBlendMode("ADD")

    r.stripe = r:CreateTexture(nil, "ARTWORK")
    r.stripe:SetPoint("TOPLEFT", 0, -1)
    r.stripe:SetPoint("BOTTOMLEFT", 0, 1)
    r.stripe:SetWidth(3)

    r.count = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r.count:SetPoint("LEFT", 6, 0)
    r.count:SetWidth(20)
    r.count:SetJustifyH("RIGHT")
    r.cost = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.cost:SetPoint("RIGHT", -4, 0)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", r.count, "RIGHT", 6, 0)
    r.name:SetPoint("RIGHT", r.cost, "LEFT", -4, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)

    r.header = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r.header:SetPoint("BOTTOMLEFT", 2, 2)
    r.headerCount = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.headerCount:SetPoint("BOTTOMRIGHT", -4, 2)
    r.headerLine = r:CreateTexture(nil, "ARTWORK")
    r.headerLine:SetPoint("BOTTOMLEFT", 0, 0)
    r.headerLine:SetPoint("BOTTOMRIGHT", 0, 0)
    r.headerLine:SetHeight(1)
    r.headerLine:SetColorTexture(1, 0.82, 0, 0.30)

    r:SetScript("OnEnter", Row_OnEnter)
    r:SetScript("OnLeave", function(self) TT:Hide(self) end)
    r:SetScript("OnClick", function(self)
        if not self.cardId or TTS:TryLinkCard(self.cardId) then return end
        TTS:ShowCardPreview(self.cardId)
        if TTS.CardLinkPreview then TTS.CardLinkPreview:Raise() end
    end)
    rows[i] = r
    return r
end

-- e: { group, count } for a header, { id, count } for a card
local function SetupRow(r, e)
    local isCard = e.id ~= nil
    r.cardId = e.id
    r:EnableMouse(isCard)
    for _, part in ipairs({ r.stripe, r.count, r.cost, r.name }) do part:SetShown(isCard) end
    for _, part in ipairs({ r.header, r.headerCount, r.headerLine }) do part:SetShown(not isCard) end
    if not isCard then
        r.header:SetText(L("db.group." .. e.group))
        r.headerCount:SetText(e.count)
        return
    end
    local card = TTS.Cards[e.id]
    local rgb = not card.isHero and SPHERE_RGB[card.color] or NEUTRAL_RGB
    r.stripe:SetColorTexture(rgb[1], rgb[2], rgb[3], 0.9)
    r.count:SetText(e.count .. "x")
    local cost = card.cost or ""
    r.cost:SetText(cost ~= "" and TTS.FormatCost and TTS:FormatCost(cost, 12) or cost)
    -- A hero card is whoever plays the deck, so someone else's deck has yours
    local name = card.isHero and L("deckview.hero") or TTS:CardName(card) or e.id
    local short = (shown.mine[e.id] or 0) < e.count
    r.name:SetText(short and (RED .. name .. "|r") or name)
end

local function RefreshList()
    local groups, totals = {}, {}
    for id, count in pairs(shown.cards) do
        local g = DB.GetTypeGroup(TTS.Cards[id])
        groups[g] = groups[g] or {}
        table.insert(groups[g], id)
        totals[g] = (totals[g] or 0) + count
    end
    local entries = {}
    for _, g in ipairs(GROUP_ORDER) do
        if groups[g] then
            table.sort(groups[g], function(a, b) return DB.CompareCardsBy("COST", a, b) end)
            table.insert(entries, { group = g, count = totals[g] })
            for _, id in ipairs(groups[g]) do table.insert(entries, { id = id, count = shown.cards[id] }) end
        end
    end

    local n = #entries
    local cols, perCol, rowH = 1, n, ROW_H
    if n > math.floor(LIST_H / ROW_H) then
        cols, perCol = 2, math.ceil(n / 2)
        if entries[perCol].group then perCol = perCol - 1 end   -- no header at the foot of a column
        rowH = math.min(ROW_H, math.floor(LIST_H / math.max(perCol, n - perCol)))
    end
    local colW = (cols == 1) and LIST_W or math.floor((LIST_W - COL_GAP) / 2)
    for i, e in ipairs(entries) do
        local r = GetRow(i)
        local col = (i > perCol) and 1 or 0
        r:ClearAllPoints()
        r:SetSize(colW, rowH)
        r:SetPoint("TOPLEFT", listArea, "TOPLEFT", col * (colW + COL_GAP), -(i - 1 - col * perCol) * rowH)
        SetupRow(r, e)
        r:Show()
    end
    for i = n + 1, #rows do
        rows[i].cardId = nil
        rows[i]:Hide()
    end
end

-- =========================================================================
-- SAVING IT TO YOUR DECKS
-- =========================================================================
local function InMatch()
    return (TTS.Engine and TTS.Engine.inMatch) or (TTS.DeckPicker and TTS.DeckPicker:IsPending())
end

-- target: the deck of yours to replace, or nil for a new one
local function SaveTo(target, deck)
    if InMatch() then
        Print(L("deckview.inMatch"))
        return
    end
    TTS:EnsureDeckSlots()
    local cards = Buildable(deck.cards)
    local count = TTS:DeckCardCount({ cards = cards })
    if count == 0 then
        Print(L("deckview.ownNone"))
        return
    end
    local slot
    if target then
        slot = TTS:DeckIndex(target)
        if not slot then return end   -- deleted since it was picked
        if DB.BreaksLastPlayableDeck(target, count) then return end   -- (says so itself)
    else
        slot = TTS:AddDeck()
    end
    local saved = TTS_SavedDecks[slot]
    saved.cards = cards
    if deck.name ~= "" then saved.name = CutLetters(deck.name, NAME_LETTERS) end
    TTS_ActiveDeckIndex = slot
    local missing = TTS:DeckCardCount(deck) + deck.unknown - count
    if missing > 0 then
        Print(L("deckview.savedMissing", saved.name, count, missing))
    else
        Print(L("deckview.saved", saved.name, count))
    end
    if DB:IsShown() then
        DB:RefreshAll()
    elseif TTS.MainFrame and TTS.MainFrame.UpdatePlayState then
        TTS.MainFrame:UpdatePlayState()
    end
    V:Refresh()
end

-- (The addon's own dialog: UI\Dialog.lua)
TTS.Dialog:Register("TTS_REPLACE_DECK", {
    text = "%s",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function(_, data) if data then SaveTo(data.target, data.deck) end end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
})

local saveLabel = V:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
saveLabel:SetPoint("TOPLEFT", stats.frame, "BOTTOMLEFT", 2, -8)
Loc:Bind(saveLabel, "deckview.saveTo")

local SAVE_W = math.floor((LIST_W - 7) / 2)
local newBtn = CreateButton(V, SAVE_W, "deckview.saveNew", "deckview.saveNew", "deckview.saveNew.desc")
newBtn:SetPoint("TOPLEFT", stats.frame, "BOTTOMLEFT", 0, -24)
newBtn:SetScript("OnClick", function() SaveTo(nil, shown) end)
V.saveNewBtn = newBtn

local overBtn = CreateButton(V, SAVE_W, "deckview.saveOver", "deckview.saveOver", "deckview.saveOver.desc")
overBtn:SetPoint("TOPRIGHT", stats.frame, "BOTTOMRIGHT", 0, -24)
V.saveOverBtn = overBtn
TTS.DeckMenu:Attach(overBtn, {
    disabled = function(i) return TTS_SavedDecks[i] == shown.source end,   -- not over itself
    onPick = function(i)
        local target = TTS_SavedDecks[i]
        local count = TTS:DeckCardCount(target)
        if count == 0 then
            SaveTo(target, shown)
        else
            TTS.Dialog:Popup("TTS_REPLACE_DECK", L("deckview.replace", target.name, count), nil, { target = target, deck = shown })
        end
    end,
})

-- =========================================================================
-- SHARING
-- =========================================================================
local linkBtn = CreateButton(V, 130, "deckview.link", "deckview.link", "deckview.link.desc")
linkBtn:SetPoint("TOPRIGHT", stats.frame, "BOTTOM", -4, -54)
linkBtn:SetScript("OnClick", function() TTS:LinkDeck(shown.name, shown.cards) end)

local copyBtn = CreateButton(V, 130, "deckview.copy", "deckview.copy", "deckview.copy.desc")
copyBtn:SetPoint("TOPLEFT", stats.frame, "BOTTOM", 4, -54)
copyBtn:SetScript("OnClick", function()
    local tag = DC:Tag(shown.name, shown.cards)
    if tag then TTS.MainFrame:ShowLink(L("deckview.copyPopup"), tag) end
end)

-- =========================================================================
-- SHOWING A DECK
-- =========================================================================
function V:Refresh()
    if not shown then return end
    TTS:EnsureDeckSlots()
    shown.mine = Buildable(shown.cards)
    title:SetText(ShownName(shown.name))

    local all = TTS:DeckCardCount(shown) + shown.unknown
    local text = all == 1 and L("db.oneCard") or L("db.nCards", all)
    if shown.unknown > 0 then text = text .. "  " .. RED .. L("deckview.unknown", shown.unknown) .. "|r" end
    countText:SetText(text)
    local have = TTS:DeckCardCount({ cards = shown.mine })
    ownedText:SetText((have >= all and GREEN or GREY) .. L("deckview.owned", have, all) .. "|r")

    RefreshList()
    stats:Update(shown.cards)
end

function TTS:ShowDeck(name, cards, unknown, slot)
    local deck = { name = DC:CleanName(name), cards = {}, unknown = unknown or 0,
        source = slot and TTS_SavedDecks[slot] or nil }
    for id, count in pairs(cards or {}) do
        if TTS.Cards[id] and count > 0 then deck.cards[id] = count end
    end
    if not next(deck.cards) and deck.unknown == 0 then
        Print(L("deckview.empty"))
        return
    end
    shown = deck
    V:Refresh()
    V:Show()
    V:Raise()
end

-- One of your own decks
function TTS:ShareDeck(slot)
    self:EnsureDeckSlots()
    local deck = TTS_SavedDecks[slot]
    if deck then self:ShowDeck(deck.name, deck.cards, 0, slot) end
end

-- =========================================================================
-- IMPORT (paste a tag or a bare code: it opens in the viewer, to save from there)
-- =========================================================================
TTS.Dialog:Register("TTS_IMPORT_DECK", {
    text = "%s",
    button1 = ACCEPT or "Accept",
    button2 = CANCEL or "Cancel",
    hasEditBox = true,
    editBoxWidth = 320,
    OnShow = function(self) self.editBox:SetFocus() end,
    OnAccept = function(self)
        local name, cards, unknown = DC:Read(self.editBox:GetText())
        if name then
            TTS:ShowDeck(name, cards, unknown)
        else
            -- Asked again once this dialog has closed
            C_Timer.After(0, function()
                TTS.Dialog:Popup("TTS_IMPORT_DECK", RED .. L("deckview.invalid") .. "|r\n\n" .. L("deckview.importPopup"))
            end)
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
})

function TTS:ImportDeck()
    TTS.Dialog:Popup("TTS_IMPORT_DECK", L("deckview.importPopup"))
end

-- The Deckbuilder's buttons, at the right end of its header
do
    local importBtn = CreateButton(DB, 96, "deckview.import", "deckview.import", "deckview.import.desc")
    importBtn:SetPoint("TOPRIGHT", DB, "TOPRIGHT", -40, -21)
    importBtn:SetScript("OnClick", function() TTS:ImportDeck() end)
    local shareBtn = CreateButton(DB, 96, "deckview.share", "deckview.share", "deckview.share.desc")
    shareBtn:SetPoint("RIGHT", importBtn, "LEFT", -4, 0)
    shareBtn:SetScript("OnClick", function() TTS:ShareDeck(TTS_ActiveDeckIndex) end)
    local wizardBtn = CreateButton(DB, 140, "wiz.button", "wiz.button", "wiz.button.desc")   -- UI\DeckWizard.lua
    wizardBtn:SetPoint("RIGHT", shareBtn, "LEFT", -4, 0)
    wizardBtn:SetScript("OnClick", function() TTS:ToggleDeckWizard() end)
end

-- =========================================================================
-- CHAT: tag -> clickable link
-- =========================================================================
local function ReplaceTag(name, code)
    if not DC:Decode(code) then return nil end   -- damaged, or a newer kind of code: left as it is
    name = DC:CleanName(name)
    return GOLD .. "|H" .. LINK_PREFIX .. code .. ":" .. name .. "|h[" .. L("deckview.chatLink", ShownName(name)) .. "]|h|r"
end

local function ChatFilter(_, _, msg, ...)
    -- Chat text can arrive as a secret value: type() still says "string", but reading it is an error
    if (issecretvalue and issecretvalue(msg)) or type(msg) ~= "string" or not msg:find(DC.TAG_START, 1, true) then
        return false
    end
    return false, (msg:gsub(DC.TAG_PATTERN, ReplaceTag)), ...
end

local addFilter = ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
if addFilter then
    for _, event in ipairs({
        "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE",
        "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
        "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
        "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
        "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL",
    }) do
        addFilter(event, ChatFilter)
    end
end

-- A secure post-hook on SetItemRef, as card links do: Blizzard's handler runs untouched, then
-- we act on our own links
local function OnLinkClicked(link)
    if (issecretvalue and issecretvalue(link)) or type(link) ~= "string" or link:sub(1, #LINK_PREFIX) ~= LINK_PREFIX then
        return
    end
    local code, name = link:sub(#LINK_PREFIX + 1):match("^(%w+):(.*)$")
    local cards, unknown = DC:Decode(code)
    if not cards then return end
    -- Shift-click a link while typing: pass the deck on
    if IsShiftKeyDown and IsShiftKeyDown() and ActiveChatBox() then
        TTS:LinkDeck(name, cards)
        return
    end
    -- A second click closes it
    if V:IsShown() and shown and shown.code == code then
        V:Hide()
        return
    end
    TTS:ShowDeck(name, cards, unknown)
    shown.code = code
end
if hooksecurefunc and SetItemRef then
    hooksecurefunc("SetItemRef", OnLinkClicked)
end
