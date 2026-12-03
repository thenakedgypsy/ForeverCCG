--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
-- =========================================================================
-- UPDATE NOTICE
-- Addons can't look anything up online, so a new version is heard of from other players:
-- lobby hellos and the answers to them carry the sender's version (Network.lua, NameField).
-- Once enough different players are on a newer one, a chat message says so (once a session)
-- and the main window's version label turns into a link to it.
-- =========================================================================
TTS = TTS or {}
local L = TTS.L

local U = TTS.UpdateNotice or {}
TTS.UpdateNotice = U

local REPORTERS = 2                 -- players who must be on it: one could be making it up, or testing it
local SETTLE = 5                    -- seconds to let the other answers to a hello arrive

local reports = {}      -- [lowerName] = the newer version they're on
local scheduled = false -- the chat message is on its way, or has been shown this session
U.latest = nil          -- the newer version we believe in, once there is one

-- "1.4.4" -> { 1, 4, 4 }; nil if it isn't a version
local function Parse(v)
    if type(v) ~= "string" then return nil end
    local a, b, c = v:match("^(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)$")
    if not a then
        a, b = v:match("^(%d%d?%d?)%.(%d%d?%d?)$")
        c = 0
    end
    if not a then return nil end
    return { tonumber(a), tonumber(b), tonumber(c) }
end

function U.IsNewer(a, b)
    local x, y = Parse(a), Parse(b)
    if not x or not y then return false end
    for i = 1, 3 do
        if x[i] ~= y[i] then return x[i] > y[i] end
    end
    return false
end

-- The newest version that at least REPORTERS players are on (or past)
local function Confirmed()
    local list = {}
    for _, v in pairs(reports) do list[#list + 1] = v end
    table.sort(list, U.IsNewer)
    return list[REPORTERS]
end

function U:ShowLink()
    TTS.MainFrame:ShowLink(L("update.linkPopup"), TTS.DOWNLOAD_URL)
end

local function Notify()
    DEFAULT_CHAT_FRAME:AddMessage(L("update.chat", U.latest, TTS.VERSION))
end

-- Another player (who) is on this version
function U:Heard(who, version)
    if not who or who == "" or not self.IsNewer(version, TTS.VERSION) then return end
    local key = who:lower()
    if reports[key] and not self.IsNewer(version, reports[key]) then return end
    reports[key] = version

    local latest = Confirmed()
    if not latest or latest == self.latest then return end
    self.latest = latest
    if TTS.MainFrame and TTS.MainFrame.UpdateVersion then TTS.MainFrame:UpdateVersion() end
    if not scheduled then
        scheduled = true
        TTS:SafeAfter(SETTLE, Notify)
    end
end
