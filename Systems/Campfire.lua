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
-- DAILY PVP BONUS
-- The first PvP game finished each day (won, lost or conceded, not a disconnect) gives an
-- hour of better card-copy drops (BossTracker.lua RecordMobKill), once a day per account.
-- Until 1.6.7 both players had to be at the same campfire, hence the names in the code and
-- the saved variable.
--
-- The bonus is rolled when it is given (+MIN_BONUS% to +MAX_BONUS%, relative: chance *
-- (1 + bonus/100)) and never shown. That it is running is: chat lines when it starts, at
-- REMINDERS minutes left and when it fades, plus a line in the minimap button's tooltip.
-- The hour runs on the real clock (the server's), logged in or not. The day resets at local
-- midnight. Saved account-wide in TTS_Campfire.
-- =========================================================================
TTS.Campfire = {}
local C = TTS.Campfire

local DURATION = 3600        -- seconds
local MIN_BONUS, MAX_BONUS = 10, 69
local REMINDERS = { 50, 40, 30, 20, 10, 5, 4, 3, 2, 1 }   -- minutes left

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(msg)
end

local function DB()
    if type(TTS_Campfire) ~= "table" then TTS_Campfire = {} end
    return TTS_Campfire
end

-- The server clock, as SoloEncounters.lua and NpcGossip.lua use: changing the PC clock
-- neither restarts the day nor stretches the hour
local function Now() return (GetServerTime and GetServerTime()) or time() end
local function Today() return date("%Y-%m-%d", Now()) end

-- =========================================================================
-- THE BONUS
-- =========================================================================
-- Seconds left, or nil when no bonus is running
function C:Remaining()
    local db = DB()
    local left = db.endsAt and (db.endsAt - Now())
    if left and left > 0 then return left end
    return nil
end

-- Seconds until today's bonus can be earned again (local midnight) once it has been earned
-- today and has run out; nil while it can be earned, or while it's running (the minimap
-- button's tooltip)
function C:CooldownLeft()
    if DB().day ~= Today() or self:Remaining() then return nil end
    local now = Now()
    local t = date("*t", now)
    t.day, t.hour, t.min, t.sec = t.day + 1, 0, 0, 0
    return math.max(0, time(t) - now)
end

-- What copy-drop chances are multiplied by (BossTracker.lua)
function C:DropMultiplier()
    if not self:Remaining() then return 1 end
    return 1 + (tonumber(DB().bonus) or 0) / 100
end

-- Can this account still get today's bonus?
local function CanEarn()
    local db = DB()
    return db.day ~= Today() and not C:Remaining()
end

local function MinutesText(m)
    return L(m == 1 and "campfire.minute" or "campfire.minutes", m)
end

-- Reminders: db.mark is the index in REMINDERS of the next one to say
local ticker
local function StopTicker()
    if ticker then ticker:Cancel() end
    ticker = nil
end

local function Tick()
    local db = DB()
    local left = db.endsAt and (db.endsAt - Now())
    if not left then StopTicker() return end
    if left <= 0 then
        db.endsAt, db.bonus, db.mark = nil, nil, nil
        StopTicker()
        Print(L("campfire.faded"))
        return
    end
    local i, said = db.mark or 1, nil
    while REMINDERS[i] and left <= REMINDERS[i] * 60 do
        said = REMINDERS[i]
        i = i + 1
    end
    db.mark = i
    if said then Print(L("campfire.left", MinutesText(said))) end
end

local function StartTicker()
    if ticker or not (C_Timer and C_Timer.NewTicker) then return end
    ticker = C_Timer.NewTicker(1, Tick)
end

local function Grant()
    local db = DB()
    db.day = Today()
    db.endsAt = Now() + DURATION
    db.bonus = math.random(MIN_BONUS, MAX_BONUS)
    db.mark = 1
    Print(L("campfire.granted"))
    StartTicker()
end

-- =========================================================================
-- AFTER A GAME
-- =========================================================================
-- E:EndMatch, after a finished PvP game (not a disconnect)
function C:MatchFinished()
    if CanEarn() then Grant() end
end

-- =========================================================================
-- LOGIN: one line with the time left, then the reminders carry on
-- =========================================================================
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    local db = DB()
    local left = C:Remaining()
    if not left then
        db.endsAt, db.bonus, db.mark = nil, nil, nil
        return
    end
    -- Reminders already due are skipped, not said late
    local i = 1
    while REMINDERS[i] and left <= REMINDERS[i] * 60 do i = i + 1 end
    db.mark = i
    Print(L("campfire.left", MinutesText(math.ceil(left / 60))))
    StartTicker()
end)
