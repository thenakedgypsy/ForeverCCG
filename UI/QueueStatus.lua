--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
-- =========================================================================
-- QUEUE STATUS BOX
-- A small box shown while searching for a match (Systems\Queue.lua): time waited, what the
-- queue is doing, and a Leave button. Dragged anywhere; the spot is saved (queueBoxPos).
-- =========================================================================
TTS = TTS or {}
local L = TTS.L
local S = {}
TTS.QueueStatus = S

local backdropTemplate = BackdropTemplateMixin and "BackdropTemplate" or nil

local F = CreateFrame("Frame", "TTS_QueueStatusFrame", UIParent, backdropTemplate)
S.frame = F
F:SetSize(240, 56)
F:SetPoint("TOP", UIParent, "TOP", 0, -140)
F:SetFrameStrata("MEDIUM")
F:SetClampedToScreen(true)
F:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14,
    insets = { left = 4, right = 4, top = 4, bottom = 4 }
})
F:SetBackdropColor(0, 0, 0, 0.8)
F:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
F:EnableMouse(true)
F:SetMovable(true)
F:RegisterForDrag("LeftButton")
F:SetScript("OnDragStart", F.StartMoving)
F:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if type(TTS_Options) == "table" then
        local point, _, relPoint, x, y = self:GetPoint()
        TTS_Options.queueBoxPos = { point = point, relPoint = relPoint, x = x, y = y }
    end
end)
F:Hide()

local title = F:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOPLEFT", 10, -9)
title:SetPoint("RIGHT", F, "RIGHT", -76, 0)
title:SetJustifyH("LEFT")
title:SetWordWrap(false)

local line = F:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
line:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
line:SetPoint("RIGHT", F, "RIGHT", -76, 0)
line:SetJustifyH("LEFT")
line:SetWordWrap(false)

local leave = CreateFrame("Button", nil, F, "UIPanelButtonTemplate")
leave:SetSize(62, 22)
leave:SetPoint("RIGHT", -8, 0)
leave:SetScript("OnClick", function()
    if TTS.Queue then TTS.Queue:Stop(true) end
end)

local placed = false
local function Place()
    if placed then return end
    placed = true
    local pos = type(TTS_Options) == "table" and TTS_Options.queueBoxPos
    if type(pos) == "table" and pos.point then
        F:ClearAllPoints()
        F:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
    end
end

local function Refresh()
    local Q = TTS.Queue
    if not Q then return end
    title:SetText(L("queue.title", Q:WaitedText()))
    line:SetText(Q:StatusLine())
    leave:SetText(L("queue.leave"))
end

function S:Update()
    local Q = TTS.Queue
    local show = Q and Q.searching
    if show then
        Place()
        Refresh()
        F:Show()
    else
        F:Hide()
    end
end

-- The clock, once a second
local elapsedSum = 0
F:SetScript("OnUpdate", function(_, elapsed)
    elapsedSum = elapsedSum + elapsed
    if elapsedSum < 1 then return end
    elapsedSum = 0
    Refresh()
end)
