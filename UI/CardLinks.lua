--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
TTS = TTS or {}
local L = TTS.L

-- =========================================================================
-- CARD LINKS IN CHAT
-- Shift-click a card while typing in chat to insert "[Forever CCG: <card name> #<id>]".
-- The server won't pass custom hyperlinks, so it travels as plain text: players
-- without the addon see exactly that. With the addon, a chat filter turns it into
-- a gold [Card Name] link (|Hgarrmission:ForeverCCG:card:<id>|h) that shows the card tooltip on hover and opens a card
-- preview window on click. The id lets players using different languages read each
-- other's links (each sees the card's name in their own language); tags from older
-- versions carry only the English name, which is still recognised.
-- A foil (BossTracker.lua) is linked with an F straight after its id ("#ELW03F", and
-- "...:card:ELW03:F" in the link): it shows as "[Foil <name>]" in the card's colour, and its
-- preview window shows it as a foil.
-- =========================================================================
local TAG_PATTERN = "%[Forever CCG: ([^%]]+)%]"
-- Borrowed "garrmission" link type (as WeakAuras does): Blizzard's handler finds no valid
-- mission id in it and quietly does nothing, so we only need to react after it
local LINK_PREFIX = "garrmission:ForeverCCG:card:"
local LINK_COLOR = "|cFFFFD200"

local cardIdByName -- [lower name] = card id, built on first use (all card files and the language are loaded by then)

local function FindCardByName(name)
    if not cardIdByName then
        cardIdByName = {}
        for id, card in pairs(TTS.Cards or {}) do
            if card.name then cardIdByName[card.name:lower()] = id end
            if card.nameHorde then cardIdByName[card.nameHorde:lower()] = id end
            local shown = TTS:CardName(card)
            if shown then cardIdByName[shown:lower()] = id end
        end
    end
    return cardIdByName[name:lower()]
end

-- foil: the tag is for the card's foil
local function CardTag(card, foil)
    return "[Forever CCG: " .. TTS:CardName(card) .. " #" .. card.id .. (foil and "F" or "") .. "]"
end

-- The tag for a card, for chat the addon sends itself (e.g. the gift emotes)
function TTS:CardTag(cardId, foil)
    local card = TTS.Cards and TTS.Cards[cardId]
    if not (card and card.name) then return tostring(cardId) end
    return CardTag(card, foil)
end

-- Shift-clicking a card while a chat box is open inserts its tag (foil: the card shown is a
-- foil). Returns true when it did, so click handlers can stop there instead of also
-- playing / adding the card.
function TTS:TryLinkCard(cardId, foil)
    if not (cardId and IsShiftKeyDown and IsShiftKeyDown()) then return false end
    local card = TTS.Cards and TTS.Cards[cardId]
    if not (card and card.name) then return false end
    local editBox = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if not editBox then return false end
    editBox:Insert(CardTag(card, foil))
    return true
end

-- =========================================================================
-- INCOMING CHAT: tag -> clickable link
-- =========================================================================
-- Clickable gold [Card Name] link for local chat messages (e.g. unlock notices); a foil's
-- reads [Foil Card Name], in the card's colour (TTS.FoilColors, UI\Board.lua)
function TTS:CardLink(cardId, foil)
    local card = TTS.Cards and TTS.Cards[cardId]
    if not (card and card.name) then return tostring(cardId) end
    local color, name = LINK_COLOR, TTS:CardName(card)
    foil = foil or card.alwaysFoil   -- only comes as a foil (Cards\Special.lua)
    if foil then
        local rgb = TTS.FoilColors and TTS.FoilColors(card)[1]
        if rgb then color = string.format("|cFF%02X%02X%02X", rgb[1] * 255, rgb[2] * 255, rgb[3] * 255) end
        name = L("link.foilName", name)
    end
    return color .. "|H" .. LINK_PREFIX .. cardId .. (foil and ":F" or "") .. "|h[" .. name .. "]|h|r"
end

local function ReplaceTag(inner)
    local id = inner:match("#([%w_]+)%s*$")
    local foil = false
    -- "#<id>F" is the card's foil (an id that is itself a card wins)
    if id and TTS.Cards and not TTS.Cards[id] and id:sub(-1) == "F" and TTS.Cards[id:sub(1, -2)] then
        id, foil = id:sub(1, -2), true
    end
    if not (id and TTS.Cards and TTS.Cards[id]) then
        id = FindCardByName(inner)
    end
    if not id then return nil end -- not a card we know: leave the text as it is
    return TTS:CardLink(id, foil)
end

local function ChatFilter(self, event, msg, ...)
    -- Chat text can arrive as a secret value: type() still says "string", but reading it is an error
    if (issecretvalue and issecretvalue(msg)) or type(msg) ~= "string" or not msg:find("[Forever CCG: ", 1, true) then return false end
    return false, msg:gsub(TAG_PATTERN, ReplaceTag), ...
end

local CHAT_EVENTS = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE",
    "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL",
}
if ChatFrame_AddMessageEventFilter then
    for _, event in ipairs(CHAT_EVENTS) do
        ChatFrame_AddMessageEventFilter(event, ChatFilter)
    end
end

-- The card id in one of our links, and whether it is the foil
local function LinkCardId(link)
    if type(link) ~= "string" then return nil end
    local id, foil = link:match("^" .. LINK_PREFIX:gsub("%p", "%%%0") .. "([%w_]+)(:?F?)")
    if not (id and TTS.Cards and TTS.Cards[id]) then return nil end
    return id, foil == ":F"
end

-- =========================================================================
-- PREVIEW WINDOW (opened by clicking a link)
-- =========================================================================
local backdropTemplate = BackdropTemplateMixin and "BackdropTemplate" or nil
local CARD_TOP = -78 -- the card's name and cost are drawn above its frame

local P = CreateFrame("Frame", "TTS_CardLinkPreview", UIParent, backdropTemplate)
P:SetSize(190, 360)
P:SetPoint("CENTER", 0, 60)
P:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 }
})
P:SetFrameStrata("DIALOG")
P:SetClampedToScreen(true)
P:EnableMouse(true)
P:SetMovable(true)
P:RegisterForDrag("LeftButton")
P:SetScript("OnDragStart", P.StartMoving)
P:SetScript("OnDragStop", P.StopMovingOrSizing)
P:Hide()
tinsert(UISpecialFrames, "TTS_CardLinkPreview") -- Escape closes it
TTS.CardLinkPreview = P

local title = P:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("Forever CCG")

local closeBtn = CreateFrame("Button", nil, P, "UIPanelCloseButton")
closeBtn:SetScript("OnClick", TTS.CloseParent)   -- (not HideUIPanel: blocked in combat)
closeBtn:SetPoint("TOPRIGHT", -4, -4)

local statusText = P:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
statusText:SetPoint("BOTTOMLEFT", 18, 18)
statusText:SetPoint("BOTTOMRIGHT", -18, 18)
statusText:SetJustifyH("CENTER")
statusText:SetWordWrap(true)

local previewCard

-- How the player stands with this card: owned copies, or how to get it
local function CollectionStatus(card)
    if card.type == "Land" and not card.isGift and not card.isProfession then
        return "|cFF00FF00" .. L("link.alwaysAvailable") .. "|r"
    end
    if card.isBoss or card.isReward or card.isGift or card.isProfession or card.isBeta or card.isPrize or card.campaignPrize then
        local copies = TTS:GetOwnedCopies(card) or 0
        -- A beta card is one copy at most (DataStamp.lua)
        if card.isBeta and copies > 0 then
            return "|cFF00FF00" .. L("link.ownedOf", copies, 1) .. "|r"
        end
        local max = TTS:CardMaxCopies(card)
        if copies >= max then
            return "|cFF00FF00" .. (max == 4 and L("link.mastered") or L("link.masteredOf", max, max)) .. "|r"
        elseif copies > 0 then
            return "|cFFFFFFFF" .. (max == 4 and L("link.owned", copies) or L("link.ownedOf", copies, max)) .. "|r"
        end
        local how
        if card.isReward then
            local enc = TTS.GetRewardEncounter and TTS:GetRewardEncounter(card.id)
            if enc and enc.kind == "duel" then
                how = TTS:DuelHow(enc)
            else
                how = enc and L("link.winEncounter", TTS:EncounterName(enc)) or L("link.winItsEncounter")
            end
        elseif card.isGift or card.isProfession then
            how = TTS:GiftHow(card)
        elseif card.isBeta then
            how = L("link.betaOnly")
        elseif card.isPrize then
            how = L("link.prizeOnly")
        elseif card.campaignPrize then
            how = L(card.campaignPrize == "all" and "link.campaignAll" or "link.campaignZones")
        elseif card.unlockOnDeath then
            how = L("link.dieToUnlock")
        elseif card.critterUnlock then
            how = L("link.critterSecret")
        elseif card.packOnly and card.packDrop and TTS.Packs then
            how = L("link.packOnly", TTS.Packs:Name(card.packDrop))
        else
            -- dropsFrom: copies come from killing another NPC (Sneed's Shredder from Sneed)
            local victim = TTS:CardName(card.dropsFrom and TTS.Cards[card.dropsFrom.card] or card)
            if card.zone then
                how = L("link.defeatIn", victim, TTS.Locale:Term("zone", card.zone))
            else
                how = L("link.defeat", victim)
            end
        end
        return "|cFFFF4444" .. L("link.notCollected") .. "|r\n|cFFBBBBBB" .. how .. "|r"
    end
    if TTS.IsSpellUnlocked and not TTS:IsSpellUnlocked(card.id) then
        return "|cFFFF4444" .. L("link.unlocksAt", TTS:GetSpellUnlockLevel(card.id)) .. "|r"
    end
    return "|cFF00FF00" .. L("link.unlocked") .. "|r"
end

-- foil: shown as the card's foil
function TTS:ShowCardPreview(cardId, foil)
    local card = TTS.Cards and TTS.Cards[cardId]
    if not (card and TTS.CreateCardFrame and TTS.PaintPreviewCard) then return end
    if not previewCard then
        previewCard = TTS.CreateCardFrame(P, TTS.PREVIEW_W, TTS.PREVIEW_H)
        previewCard:SetPoint("TOP", P, "TOP", 0, CARD_TOP)
        previewCard:EnableMouse(true)
        previewCard:SetScript("OnClick", function(self) TTS:TryLinkCard(self.cardId, self.isFoil) end)
        previewCard:SetScript("OnEnter", function(self)
            if TTS.Tooltip then TTS.Tooltip:ShowCard(self, "ANCHOR_RIGHT", self.cardId, { foil = self.isFoil }) end
        end)
        previewCard:SetScript("OnLeave", function(self)
            if TTS.Tooltip then TTS.Tooltip:Hide(self) end
        end)
    end
    previewCard.cardId = cardId
    P:Show()
    TTS.PaintPreviewCard(previewCard, card, foil)
    local status = CollectionStatus(card)
    -- Your own foil of it, whichever version was linked, in the card's colour
    if TTS:HasFoil(cardId) then
        local rgb = TTS.FoilColors and TTS.FoilColors(card)[1] or { 1, 0.82, 0 }
        status = status .. "\n" .. string.format("|cFF%02X%02X%02X", rgb[1] * 255, rgb[2] * 255, rgb[3] * 255)
            .. L("link.ownFoil") .. "|r"
    end
    statusText:SetText(status)
end

-- =========================================================================
-- CLICK & HOVER
-- A secure post-hook on SetItemRef: Blizzard's handler runs untouched (no taint for
-- any other link), then we act on our own links.
-- =========================================================================
local function OnLinkClicked(link)
    local id, foil = LinkCardId(link)
    if not id then return end
    -- Shift-click a link while typing: pass the card on, like an item link
    if TTS:TryLinkCard(id, foil) then return end
    if P:IsShown() and previewCard and previewCard.cardId == id and (previewCard.isFoil and true or false) == foil then
        P:Hide()
    else
        TTS:ShowCardPreview(id, foil)
    end
end

if hooksecurefunc and SetItemRef then
    hooksecurefunc("SetItemRef", OnLinkClicked)
end

local function OnHyperlinkEnter(frame, link)
    local id, foil = LinkCardId(link)
    if id and TTS.Tooltip then TTS.Tooltip:ShowCard(frame, "ANCHOR_CURSOR", id, { foil = foil }) end
end

local function OnHyperlinkLeave(frame)
    if TTS.Tooltip then TTS.Tooltip:Hide(frame) end
end

local hooker = CreateFrame("Frame")
hooker:RegisterEvent("PLAYER_LOGIN")
hooker:SetScript("OnEvent", function()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        if cf and cf.HookScript then
            cf:HookScript("OnHyperlinkEnter", OnHyperlinkEnter)
            cf:HookScript("OnHyperlinkLeave", OnHyperlinkLeave)
        end
    end
end)
