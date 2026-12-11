--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
]]

-- =========================================================================
-- WINDOW LAYER
-- The game's windows sit on several strata: the board, main window and deck builder on
-- MEDIUM, most windows on DIALOG, popups and menus on FULLSCREEN_DIALOG, card previews and
-- models a step over the window they belong to. The Window layer option
-- (TTS_Options.windowLayer, MIN..MAX steps) moves all of them up or down together, so they
-- keep their order among themselves while sitting lower or higher than the rest of the UI.
--
-- Strata set with TTS.SetLayer(frame, base) are remembered and moved when the option
-- changes; base is the strata at the default (0) setting. Frames that follow Blizzard's own
-- windows or the tooltip (the gossip panel, the tooltip card, toasts, the minimap button,
-- the secure emote button) keep setting their strata directly.
-- =========================================================================
TTS = TTS or {}
local Layer = {}
TTS.Layer = Layer

Layer.MIN, Layer.MAX = -2, 1

local ORDER = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
local INDEX = {}
for i, s in ipairs(ORDER) do INDEX[s] = i end

local bases = setmetatable({}, { __mode = "k" })   -- frame -> its strata at the default setting

-- The saved setting, in steps (0 = as built)
function Layer:Offset()
    local v = type(TTS_Options) == "table" and tonumber(TTS_Options.windowLayer) or 0
    v = math.floor((v or 0) + 0.5)
    return math.max(self.MIN, math.min(self.MAX, v))
end

-- base moved by the setting (kept within BACKGROUND..FULLSCREEN_DIALOG). TOOLTIP stays out of
-- reach: the dialogs' secure emote button (UI\Dialog.lua) sits there over their first button,
-- and a dialog raised to TOOLTIP too could cover it (an Accept / Choose Deck that can't be clicked).
local TOP = INDEX.FULLSCREEN_DIALOG
function Layer:Strata(base)
    local i = INDEX[base]
    if not i then return base end
    return ORDER[math.max(1, math.min(TOP, i + self:Offset()))]
end

local function Depth(f)
    local d, p = 0, f:GetParent()
    while p do d, p = d + 1, p:GetParent() end
    return d
end

local function IsAncestor(a, f)
    local p = f:GetParent()
    while p do
        if p == a then return true end
        p = p:GetParent()
    end
    return false
end

-- Sets the remembered frames in list (or all of them), parents before children: setting a
-- frame's strata sets its children's too, so a child's own strata has to come after.
local function ApplyList(list)
    for i, f in ipairs(list) do list[i] = { f = f, d = Depth(f) } end
    table.sort(list, function(a, b) return a.d < b.d end)
    for _, e in ipairs(list) do
        local s = Layer:Strata(bases[e.f])
        if e.f:GetFrameStrata() ~= s then e.f:SetFrameStrata(s) end
    end
end

-- Gives frame its strata (base = the strata at the default setting) and remembers it.
-- Remembered frames inside it are put back over it.
function TTS.SetLayer(frame, base)
    if not frame then return end
    bases[frame] = base
    frame:SetFrameStrata(Layer:Strata(base))
    local inside = {}
    for f in pairs(bases) do
        if f ~= frame and IsAncestor(frame, f) then inside[#inside + 1] = f end
    end
    if #inside > 0 then ApplyList(inside) end
end

-- Moves every remembered frame to the current setting
function Layer:Apply()
    local all = {}
    for f in pairs(bases) do all[#all + 1] = f end
    ApplyList(all)
end

-- Frames made while the add-on loads are set before the saved setting exists
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    Layer:Apply()
end)
