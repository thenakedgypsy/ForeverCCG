--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
TTS = TTS or {}
local E, B = TTS.Engine, TTS.BoardFrame
local L, TT = TTS.L, TTS.Tooltip

-- =========================================================================
-- TRAPS ON THE BOARD (Engine\Traps.lua)
-- Yours: their icons beside your life plate, each with its card on hover. The opponent's: a
-- card back each, at the end of their hand row. Theirs never say more than that they are
-- there: in a solo game the engine knows which the AI set, so this file must not ask.
-- (In a file of its own: Board.lua is at Lua's 200 locals.)
-- =========================================================================
local ICON = 30
local BACK_W, BACK_H = 34, 47
local GAP = 6
local CARD_BACK = "Interface\\AddOns\\ForeverCCG\\Textures\\Cards\\card_back.png"

local mine, theirs = {}, {}

local function MakeMine(i)
    local f = CreateFrame("Button", nil, B)
    f:SetSize(ICON, ICON)
    f:SetPoint("LEFT", B.myLifeBtn, "RIGHT", 14 + (i - 1) * (ICON + GAP), 0)
    f.ttsSilent = true
    f.border = f:CreateTexture(nil, "BACKGROUND")
    f.border:SetPoint("TOPLEFT", -2, 2)
    f.border:SetPoint("BOTTOMRIGHT", 2, -2)
    f.border:SetColorTexture(1, 0.82, 0, 1)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints(f)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f:SetScript("OnEnter", function(self)
        if self.cardId then TT:ShowCard(self, "ANCHOR_TOP", self.cardId, { hint = L("hint.trapSet") }) end
    end)
    f:SetScript("OnLeave", function(self) TT:Hide(self) end)
    f:SetScript("OnClick", function(self)
        if self.cardId then TTS:TryLinkCard(self.cardId, false) end   -- shift-click links it
    end)
    return f
end

local function MakeTheirs(i)
    local f = CreateFrame("Frame", nil, B)
    f:SetSize(BACK_W, BACK_H)
    f:SetPoint("RIGHT", B.oppGraveBtn, "LEFT", -10 - (i - 1) * (BACK_W + GAP), 0)
    f.border = f:CreateTexture(nil, "BACKGROUND")
    f.border:SetPoint("TOPLEFT", -2, 2)
    f.border:SetPoint("BOTTOMRIGHT", 2, -2)
    f.border:SetColorTexture(1, 0.3, 0.2, 0.9)
    f.back = f:CreateTexture(nil, "ARTWORK")
    f.back:SetAllPoints(f)
    f.back:SetTexture(CARD_BACK)
    f:EnableMouse(true)
    f:SetScript("OnEnter", function(self)
        TT:ShowText(self, "ANCHOR_BOTTOM", L("board.oppTrap", E.opponent or L("side.opponentCap")), L("board.oppTrapDesc"))
    end)
    f:SetScript("OnLeave", function(self) TT:Hide(self) end)
    return f
end

-- Called by B:UpdateDisplay
function B:UpdateTraps()
    local own, count = E:TrapsOf(false), #E:TrapsOf(true)
    for i = 1, math.max(#own, #mine) do
        local card = own[i] and TTS.Cards[own[i].id]
        if card and not mine[i] then mine[i] = MakeMine(i) end
        local f = mine[i]
        if f then
            f.cardId = card and card.id or nil
            if card then f.icon:SetTexture(card.art) end
            f:SetShown(card ~= nil)
        end
    end
    for i = 1, math.max(count, #theirs) do
        if i <= count and not theirs[i] then theirs[i] = MakeTheirs(i) end
        if theirs[i] then theirs[i]:SetShown(i <= count) end
    end
end

-- A Trap that went off shows as a cast spell does. Yours waits a moment: the card that set it
-- off is on show first.
local AFTER_THEIRS = 1.2
function E:ShowTrapFired(cardId, ownerIsRemote)
    if ownerIsRemote then
        self:ShowSpectatedSpell(cardId, true)
    else
        TTS:SafeAfter(AFTER_THEIRS, function()
            if E.inMatch and B:IsShown() then E:ShowSpectatedSpell(cardId, false) end
        end)
    end
end
