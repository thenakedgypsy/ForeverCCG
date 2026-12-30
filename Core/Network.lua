--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
local ADDON_NAME = ...
TTS = TTS or {}
TTS.Net = TTS.Net or {}
local L = TTS.L

TTS.DOWNLOAD_URL = "https://www.curseforge.com/wow/addons/forever-ccg"

-- =========================================================================
-- ADDON VERSION (read from the .toc "## Version:" line)
-- Both players must run the same version to play each other.
-- =========================================================================
local function ReadAddonVersion()
    local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local v = getMeta and getMeta(ADDON_NAME, "Version")
    if v and v ~= "" then return v end
    return "unknown"
end
TTS.VERSION = ReadAddonVersion()

local PREFIX = "TTS_NET"
local MAX_ADDON_MESSAGE_LENGTH = 255
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
elseif RegisterAddonMessagePrefix then
    RegisterAddonMessagePrefix(PREFIX)
end

-- Chat channel where players find each other. Forever's server refuses addon messages in
-- custom channels ("That operation is not permitted in this channel"), and an addon may only
-- type into one during a click, so the channel carries just a few typed lines, each sent from
-- a click (CHANNEL LINES below). Everything else - replies, heartbeats, challenges, matches -
-- goes by addon whisper, with party, raid and guild copies.
local LFM_CHANNEL = "FCCGTTSE"
local function CurrentChannel()
    return LFM_CHANNEL
end
-- The matchmaking queue's own channel (Systems\Queue.lua), joined and placed alongside
-- FCCGTTSE: its hello lines reach only the queue, so players in the waiting room are left alone
local QUEUE_CHANNEL = "FCCGQ"
local OUR_CHANNELS = { LFM_CHANNEL, QUEUE_CHANNEL }

-- Seconds the receiver has to click Accept/Decline on the challenge popup
local CHALLENGE_POPUP_TIMEOUT = 60

-- Seconds an outgoing challenge stays valid. Longer than the popup so an accept
-- clicked at the last second still has time to travel back over the channel.
local INVITE_EXPIRY = 90

-- Seconds to pick a deck once a game is agreed (UI\DeckPicker.lua); the selected deck is
-- played when it runs out. After accepting, the pick must also finish in time for our
-- ACCEPT to reach the challenger inside their INVITE_EXPIRY (with this much to spare).
local DECK_PICK_TIMEOUT = 30
local DECK_PICK_MARGIN = 10

-- Seconds to wait for INVITE_ACK before deciding the target doesn't have the addon
local INVITE_ACK_TIMEOUT = 8

-- Seconds after sending a challenge before the Invite buttons work again
local INVITE_COOLDOWN = 45

-- =========================================================================
-- ENVELOPES (addon messages: whisper, party, raid, guild)
--   "LFM_..."                  waiting-room messages, to a group or one player
--   "T:<recipient>:<from>:<payload>"  addressed to one player (challenges, pre-match)
--   "M:<matchId>:<from>:<payload>"    in-match traffic, only the two players know the id
--   "S:<matchId>:<from>:<seq>:<payload>"  the same, numbered, when both are on 1.0.8+
--                                         (SEQUENCED MATCH MESSAGES below)
-- <from> is the sender's waiting-room name, used as the sender everywhere
-- =========================================================================

-- Preserves full "Firstname Surname" while stripping any realm tag
local function NormalizeName(name)
    if not name then return "" end
    name = name:match("^([^%-]+)") or name
    return name:trim()
end

local function SameName(a, b)
    if not a or not b then return false end
    return NormalizeName(a):lower() == NormalizeName(b):lower()
end

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(msg)
end

-- Whispers and party invites go to the full "Firstname Surname" name: the first name
-- alone doesn't reach players on other server shards
local function CharName(name)
    return NormalizeName(name)
end
TTS.Net.CharName = CharName

-- Our identity on the network: the same name the waiting room advertises
local function MyName()
    if TTS.GetPlayerFullName then
        return TTS.GetPlayerFullName()
    end
    return NormalizeName(UnitName("player"))
end

-- Our collection score, sent in INVITE/ACCEPT and the waiting-room messages
local function MyScore()
    return TTS.GetCollectionScore and (TTS:GetCollectionScore()) or 0
end
TTS.Net.MyScore = MyScore

-- Our PvP rating and record, sent after the score: <rating>:<wins>:<losses> (PvPRecord.lua)
local function MyPvP()
    return TTS.PvP and TTS.PvP:Fields() or "1000:0:0"
end
TTS.Net.MyPvP = MyPvP

-- The challenge/accepted popups' lines about the other player: collection score, then rating
local function OpponentLines(score, pvp)
    local scoreLine = score and (L("board.score", TTS:ColoredScore(score)) .. "\n") or ""
    return scoreLine .. L("pvp.popupLine", TTS.PvP.Format(pvp))
end

local function NewMatchId()
    return string.format("%08x%04x%04x", time(), math.random(0, 0xFFFF), math.random(0, 0xFFFF))
end

local function IsMatchOpponent(sender)
    local E = TTS.Engine
    return E and E.inMatch and not E.isSolo and SameName(E.opponent, sender)
end

-- Runs callback after a delay (every file uses this one; Network.lua loads before the engine)
function TTS:SafeAfter(seconds, callback)
    C_Timer.After(seconds, callback)
end

-- Returns the channel number of one of our channels (default FCCGTTSE), or nil if we haven't joined it
local function GetLFMChannelId(name)
    local id = GetChannelName(name or CurrentChannel())
    if id and id > 0 then return id end
    return nil
end

-- Joined the way /join does (JoinPermanentChannel): on Forever a channel joined with
-- JoinTemporaryChannel can't be typed in. No chat window is given, so its lines stay hidden.
-- Joins both of ours (FCCGTTSE and the queue's).
local function JoinLFMChannel()
    for _, name in ipairs(OUR_CHANNELS) do
        if not GetLFMChannelId(name) then
            if JoinPermanentChannel then
                JoinPermanentChannel(name)
            elseif JoinChannelByName then
                JoinChannelByName(name)
            else
                JoinTemporaryChannel(name)
            end
        end
    end
end

-- Our channel's left/joined lines are hidden until then (rejoins)
local hideNoticesUntil = 0
local REJOIN_GAP = 2           -- seconds between leaving and joining again

local function HideChannelNotices()
    hideNoticesUntil = GetTime() + REJOIN_GAP + 5
end

-- A player moved to another shard without a loading screen (a party invite can do it) stays
-- in the copy of the channel they joined before and stops hearing everyone around them, so
-- the channel is left and joined again once the party has changed. Not during a PvP match.
local REJOIN_COOLDOWN = 30
local lastRejoin = -REJOIN_COOLDOWN

local function RejoinLFMChannel()
    local E = TTS.Engine
    if E and E.inMatch and not E.isSolo then return end
    if GetTime() - lastRejoin < REJOIN_COOLDOWN then return end
    lastRejoin = GetTime()
    if not (GetLFMChannelId() and LeaveChannelByName) then
        JoinLFMChannel()
        return
    end
    HideChannelNotices()
    for _, name in ipairs(OUR_CHANNELS) do
        if GetLFMChannelId(name) then LeaveChannelByName(name) end
    end
    TTS:SafeAfter(REJOIN_GAP, JoinLFMChannel)
end
TTS.Net.RejoinLFMChannel = RejoinLFMChannel

-- A channel joined takes the lowest free number and there's no asking for another, so ours
-- could take /1 from General. It's moved to the highest free slot after any channel change
-- (every send looks its number up by name). If a client won't swap with an empty slot, it
-- goes behind the channels above it instead, which keep their order.
do
    local LAST_SLOT = 10
    local PLACE_DELAY = 1       -- after a channel notice: several arrive together at login
    local SWAP_CHECK = 2        -- seconds before checking a swap happened
    local placing = false       -- a pass is waiting, or a swap is being checked
    local freeSwapFails = false

    local function Swap(a, b)
        pcall(C_ChatInfo.SwapChatChannelsByChannelIndex, a, b)
    end

    -- Whether slot i holds one of our channels: going behind the other channels, ours never
    -- swap with each other (or each pass would swap them back)
    local function IsOurSlot(i)
        for _, name in ipairs(OUR_CHANNELS) do
            if GetLFMChannelId(name) == i then return true end
        end
        return false
    end

    -- name: which of our channels (FCCGTTSE first, then the queue's, which goes below it)
    local function MoveChannelLast(name)
        if not (C_ChatInfo and C_ChatInfo.SwapChatChannelsByChannelIndex) then return end
        local ours = GetLFMChannelId(name)
        if not ours then return end
        local free
        local occupied = {}     -- slots above ours with someone else's channel in them, lowest first
        for i = ours + 1, LAST_SLOT do
            if (GetChannelName(i) or 0) > 0 then
                if not IsOurSlot(i) then occupied[#occupied + 1] = i end
            elseif not free or i > free then
                free = i
            end
        end
        if not freeSwapFails then
            if free then
                Swap(ours, free)
                placing = true
                TTS:SafeAfter(SWAP_CHECK, function()
                    placing = false
                    if GetLFMChannelId(name) == ours then
                        freeSwapFails = true
                        MoveChannelLast(name)
                    end
                end)
            end
            return
        end
        for _, slot in ipairs(occupied) do
            Swap(ours, slot)
            ours = slot
        end
    end

    function TTS.Net.PlaceChannel()
        if placing then return end
        placing = true
        TTS:SafeAfter(PLACE_DELAY, function()
            placing = false
            MoveChannelLast(LFM_CHANNEL)
            -- The queue's once the first swap has been checked
            TTS:SafeAfter(SWAP_CHECK + 1, function()
                if not placing then MoveChannelLast(QUEUE_CHANNEL) end
            end)
        end)
    end

    local noticeFrame = CreateFrame("Frame")
    noticeFrame:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE")
    noticeFrame:SetScript("OnEvent", TTS.Net.PlaceChannel)
end

-- Chat text can arrive as a secret value: type() still says "string", but reading it is an error
local function IsSecret(v) return issecretvalue and issecretvalue(v) or false end

-- Hides the channel's left/joined lines while rejoining, so it doesn't look like chat spam
local function RejoinNoticeFilter(_, _, notice, ...)
    if GetTime() > hideNoticesUntil then return false, notice, ... end
    local baseName = select(8, ...)
    local channelName = select(3, ...)
    local function ours(s)
        if IsSecret(s) or type(s) ~= "string" then return false end
        s = s:upper()
        return s:find(LFM_CHANNEL, 1, true) ~= nil or s:find(QUEUE_CHANNEL, 1, true) ~= nil
    end
    if ours(baseName) or ours(channelName) then
        return true
    end
    return false, notice, ...
end
if ChatFrame_AddMessageEventFilter then
    ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL_NOTICE", RejoinNoticeFilter)
end

-- =========================================================================
-- PACED SENDING
-- The server allows each addon prefix a burst of about 10 messages, then about 1 a second,
-- and silently drops the rest. Waiting-room heartbeats and contact pings alone can use all
-- of that, so every message goes through this queue: game traffic (challenges, matches)
-- first, then the waiting-room announce ("mid": others drop anyone unheard for 25 seconds),
-- then the rest of the background traffic (pings, contact lists, census replies).
-- =========================================================================
local SEND_BURST = 8        -- kept under the server's burst so a reply never finds it empty
local SEND_RATE = 1         -- messages per second once the burst is used
local LOW_QUEUE_MAX = 15    -- background messages waiting beyond this drop the oldest

local sendQueues = { high = {}, mid = {}, low = {} }
local sendTokens = SEND_BURST
local lastRefill = GetTime and GetTime() or 0
local pumpScheduled = false
local reportedFailures = {}
-- Lower-case names we just sent an addon whisper to -> until when their "No player named"
-- error is hidden (OfflinePingFilter). Set when the whisper actually goes out, not when it is
-- queued, and kept for the whole window: chat filters run once per chat window showing the
-- message, so clearing it on the first match let the error through in the others.
local recentWhispers = {}
-- The server can be slow to answer when there is a lot of addon traffic (heartbeats, hello
-- replies): 10 s let some errors through
local WHISPER_ERROR_WINDOW = 60
-- Lower-case names the player whispered by hand -> until when: their errors always show
local ownWhispers = {}
local addonWhispering = false   -- set around the addon's own SendChatMessage whisper

-- Result codes that mean "too fast, try again": the per-prefix addon limit (3) and the
-- custom channel's own limit (8, hit by bursts like a big attack)
local RESULTS = Enum and Enum.SendAddonMessageResult
local THROTTLE_CODES = {
    [(RESULTS and RESULTS.AddonMessageThrottle) or 3] = true,
    [(RESULTS and RESULTS.ChannelThrottle) or 8] = true,
}
-- The client blocks addon messages for a while (e.g. combat / boss encounters): hold the
-- queue and resend once it lifts instead of dropping game messages
local LOCKDOWN_CODE = (RESULTS and RESULTS.AddOnMessageLockdown) or 11
local LOCKDOWN_RETRY = 2    -- seconds between retries while locked down
-- A general error (9) comes back for whispers sent around a loading screen: background
-- messages are dropped quietly (the next round sends them again), game messages retried
local GENERAL_ERROR_CODE = (RESULTS and RESULTS.GeneralError) or 9
local GENERAL_ERROR_TRIES = 3
-- Between PLAYER_LEAVING_WORLD and PLAYER_ENTERING_WORLD nothing is sent; the queue waits
local inLoadingScreen = false

-- Returns "ok", "throttled", "lockdown", "general" or "failed", plus the client's result code
local function RawSend(m)
    local send = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
    local result = send(PREFIX, m.msg, m.chatType, m.target)
    -- Older clients return nothing or true; newer ones a result code (0 = success)
    if result == nil or result == true or result == 0 then return "ok" end
    if THROTTLE_CODES[result] then return "throttled", result end
    if result == LOCKDOWN_CODE then return "lockdown", result end
    if result == GENERAL_ERROR_CODE then return "general", result end
    return "failed", result
end

local function ReportSendFailure(m, code)
    local key = tostring(m.chatType) .. ":" .. tostring(code)
    if reportedFailures[key] then return end
    reportedFailures[key] = true
    Print(L("net.sendFailed", m.chatType == "CHANNEL" and CurrentChannel() or tostring(m.chatType), tostring(code)))
end

local function PumpSendQueue()
    pumpScheduled = false
    if inLoadingScreen then return end   -- PLAYER_ENTERING_WORLD pumps again
    local now = GetTime()
    sendTokens = math.min(SEND_BURST, sendTokens + (now - lastRefill) * SEND_RATE)
    lastRefill = now
    local delay = 1 / SEND_RATE
    while sendTokens >= 1 do
        local q = (#sendQueues.high > 0) and sendQueues.high
            or (#sendQueues.mid > 0) and sendQueues.mid or sendQueues.low
        local m = q[1]
        if not m then break end
        local status, code = RawSend(m)
        if status == "throttled" then
            -- Still over the server's limit: keep it and try again shortly
            sendTokens = 0
            break
        end
        if status == "lockdown" then
            -- Keep it until the client allows addon messages again. Tokens restart from
            -- empty so the backlog trickles out at SEND_RATE rather than as one burst.
            -- Said nothing about: it happens on every boss pull and fixes itself.
            sendTokens = 0
            delay = LOCKDOWN_RETRY
            break
        end
        if status == "general" and not m.low then
            m.tries = (m.tries or 0) + 1
            if m.tries < GENERAL_ERROR_TRIES then
                sendTokens = 0
                delay = LOCKDOWN_RETRY
                break
            end
            status = "failed"
        end
        if m.chatType == "WHISPER" and m.target then
            recentWhispers[NormalizeName(m.target):lower()] = time() + WHISPER_ERROR_WINDOW
        end
        table.remove(q, 1)
        sendTokens = sendTokens - 1
        if status == "failed" then ReportSendFailure(m, code) end
        if status == "ok" and m.onSent then m.onSent() end
    end
    if #sendQueues.high + #sendQueues.mid + #sendQueues.low > 0 then
        pumpScheduled = true
        TTS:SafeAfter(delay, PumpSendQueue)
    end
end

-- low = background traffic, sent only when no game message is waiting; "mid" = background
-- sent ahead of the rest. onSent (optional): called once the message has actually gone out
-- (not if it is dropped). key (optional): a waiting message with the same key and route is
-- replaced rather than queued again (a newer announce makes the old one pointless)
local function QueueSend(msg, chatType, target, low, onSent, key)
    local q = (low == "mid") and sendQueues.mid or low and sendQueues.low or sendQueues.high
    if key then
        for _, m in ipairs(q) do
            if m.key == key and m.chatType == chatType and m.target == target then
                m.msg, m.onSent = msg, onSent
                return
            end
        end
    end
    if low and #q >= LOW_QUEUE_MAX then table.remove(q, 1) end
    table.insert(q, { msg = msg, chatType = chatType, target = target, low = low and true or nil,
        onSent = onSent, key = key })
    if not pumpScheduled then PumpSendQueue() end
end

-- Hold the queue across loading screens, then send what waited
local loadingWatcher = CreateFrame("Frame")
loadingWatcher:RegisterEvent("PLAYER_LEAVING_WORLD")
loadingWatcher:RegisterEvent("PLAYER_ENTERING_WORLD")
loadingWatcher:SetScript("OnEvent", function(_, event)
    inLoadingScreen = (event == "PLAYER_LEAVING_WORLD")
    if not inLoadingScreen and not pumpScheduled and #sendQueues.high + #sendQueues.mid + #sendQueues.low > 0 then
        pumpScheduled = true
        TTS:SafeAfter(1, PumpSendQueue)
    end
end)

-- chatType is one of the fallback routes; target (a waiting-room name) is only used for "WHISPER"
local function SendDirect(msg, chatType, target, low, onSent)
    QueueSend(msg, chatType, target and CharName(target), low, onSent)
end

-- Everything to do with spectating (Spectate.lua) goes out on the low queue, behind every game
-- message. Not through Net:Send: a viewer is flagged as a solo game, which Send refuses.
function TTS.Net:SendSpectator(target, inner, onSent)
    target = CharName(target)
    SendDirect("T:" .. target .. ":" .. TTS.GetPlayerFullName() .. ":" .. inner, "WHISPER", target, true, onSent)
end

-- Drops the board parts still waiting to go to a spectator (Spectate.lua SPEC_F): their
-- session has ended, and a new one numbers its parts from 1 again, so an old part arriving
-- late would be taken for one of the new session's
function TTS.Net:DropQueuedSpectatorParts(target)
    local prefix = "T:" .. CharName(target) .. ":" .. TTS.GetPlayerFullName() .. ":SPEC_F:"
    for _, q in pairs(sendQueues) do
        for i = #q, 1, -1 do
            if q[i].msg and q[i].msg:sub(1, #prefix) == prefix then table.remove(q, i) end
        end
    end
end

-- =========================================================================
-- SEQUENCED MATCH MESSAGES (1.0.8+)
-- Two messages sent one after the other can reach the opponent the other way round (seen:
-- RESOLVE_COMBAT overtaken by END_TURN), and the boards then differ. When both players are
-- on SEQ_MIN_VERSION or later (each learns the other's version from INVITE / ACCEPT), game
-- messages to the opponent are numbered:
--   "S:<matchId>:<from>:<seq>:<payload>"
-- and handled strictly in that order: one that arrives early waits for the ones before it,
-- for up to SEQ_GAP_WAIT seconds. The server can drop a message outright (seen: a lone
-- BLOCKS lost, leaving both players waiting on each other for good), so each side keeps its
-- last SENT_LOG_SIZE numbered messages, and a gap that outlasts SEQ_GAP_WAIT is asked for
-- again (ACTION:SEQ_RESEND:<first>:<last>, unnumbered so it can't wait behind a gap itself)
-- up to SEQ_RESEND_TRIES times, SEQ_RESEND_WAIT seconds apart; only then does the game
-- carry on without it. Builds before this ignore the request, so against them that's the
-- old skip, just later. A lost message with nothing after it shows up as a gap once the
-- next one arrives, or when an "are you still there?" (PvPRecord.lua) or its answer brings
-- the number of the last one sent (TTS.Net:SendPing). With an older opponent nothing changes: plain "M:" envelopes, which they
-- understand. Background traffic (CONTACT_*) leaves after game messages (the "low" queue),
-- so it stays unnumbered rather than hold the game up.
-- =========================================================================
local SEQ_MIN_VERSION = { 1, 0, 8 }
local SEQ_GAP_WAIT = 4
local SEQ_RESEND_TRIES = 10   -- (each try needs the request and the copy both to get through)
local SEQ_RESEND_WAIT = 6
local SEQ_RESEND_BATCH = 10   -- most messages one request asks for: the rest follow once these land
local SENT_LOG_SIZE = 200
local SEQ_RESEND_PREFIX = "ACTION:SEQ_RESEND:"
local SEQ_PLACEHOLDER = "99999"   -- measured in place of the number (see WrapMessage)

-- Whether version text ("1.0.8") is at least min ({ 1, 0, 8 })
local function VersionAtLeast(v, min)
    if type(v) ~= "string" then return false end
    local i = 0
    for n in v:gmatch("%d+") do
        i = i + 1
        local want = min[i]
        if not want then return true end
        n = tonumber(n)
        if n ~= want then return n > want end
    end
    return i >= #min
end

-- seq: the message's number; nil = sized for one (callers measuring a message's length);
-- false = an unnumbered message (background traffic)
local function WrapMessage(target, msg, seq)
    if TTS.Net.matchId and IsMatchOpponent(target) then
        if TTS.Net.seqOn and seq ~= false then
            return "S:" .. TTS.Net.matchId .. ":" .. MyName() .. ":" .. (seq or SEQ_PLACEHOLDER) .. ":" .. msg
        end
        return "M:" .. TTS.Net.matchId .. ":" .. MyName() .. ":" .. msg
    end
    return "T:" .. target .. ":" .. MyName() .. ":" .. msg
end

local function NameMatchesUnit(name, unit)
    if not UnitExists(unit) then return false end
    local want = NormalizeName(name):lower()
    local unitName = UnitName(unit)
    if IsSecret(unitName) then return false end   -- hidden from addons by the client
    local n = NormalizeName(unitName):lower()
    -- The waiting-room name may be "Firstname Surname" while UnitName is just "Firstname"
    return n ~= "" and (want == n or want:sub(1, #n + 1) == n .. " ")
end

-- True if the named player is in our party (or our subgroup, when in a raid)
local function InMyParty(name)
    if not IsInGroup or not IsInGroup(LE_PARTY_CATEGORY_HOME) then return false end
    for i = 1, 4 do
        if NameMatchesUnit(name, "party" .. i) then return true end
    end
    return false
end

-- True if we are in a raid and the named player is in it
local function InMyRaid(name)
    if not IsInRaid or not IsInRaid(LE_PARTY_CATEGORY_HOME) then return false end
    for i = 1, 40 do
        if NameMatchesUnit(name, "raid" .. i) then return true end
    end
    return false
end

-- Fallback order after an addon whisper (which is always tried first)
local FALLBACK_ROUTES = { "PARTY", "RAID", "GUILD", "YELL" }

-- Route names shown to the player (route.<ROUTE>)
local ROUTE_LABELS = setmetatable({}, { __index = function(_, route) return L("route." .. route) end })

-- Whether a route can currently reach the named player
local function RouteAvailable(route, target)
    if route == "WHISPER" or route == "YELL" then return true end
    if route == "PARTY" then return InMyParty(target) end
    if route == "RAID" then return InMyRaid(target) end
    if route == "GUILD" then return IsInGuild and IsInGuild() or false end
    return false
end

-- The next usable route after `current` (nil or "WHISPER" = the whisper), or nil when none are left
local function NextRoute(current, target)
    local start = 1
    if current then
        for i, r in ipairs(FALLBACK_ROUTES) do
            if r == current then start = i + 1 end
        end
    end
    for i = start, #FALLBACK_ROUTES do
        if RouteAvailable(FALLBACK_ROUTES[i], target) then
            return FALLBACK_ROUTES[i]
        end
    end
    return nil
end

TTS.Net.pendingInvites = {}   -- [lowerName] = name : waiting for INVITE_ACK (addon-installed check)
TTS.Net.outgoingInvites = {}  -- [lowerName] = { sentAt = time(), matchId = id } : challenges we sent that may still be accepted
TTS.Net.incomingChallenge = nil -- name of the player whose challenge popup is currently open
TTS.Net.matchId = nil         -- id of the current (or most recent) match
-- [lowerName] = the route a player last reached us by, or one of FALLBACK_ROUTES. nil means whisper
TTS.Net.routes = {}

-- Sends a waiting-room message to party (or raid) and guild. The channel can't carry addon
-- messages; online contacts get theirs by whisper (WhisperOnlineContacts).
-- announce = true: the waiting-room announce, sent ahead of other background traffic, and
-- replacing one of the same kind still waiting to go out
function TTS.Net:BroadcastLFM(msg, announce)
    local low = announce and "mid" or true
    local key = announce and (msg:match("^(LFM_[%u_]+)") or msg:match("^(Q_[%u_]+)") or msg) or nil
    if IsInRaid and IsInRaid(LE_PARTY_CATEGORY_HOME) then
        QueueSend(msg, "RAID", nil, low, nil, key)
    elseif IsInGroup and IsInGroup(LE_PARTY_CATEGORY_HOME) then
        QueueSend(msg, "PARTY", nil, low, nil, key)
    end
    if IsInGuild and IsInGuild() then
        QueueSend(msg, "GUILD", nil, low, nil, key)
    end
end

-- Sends a background message to the guild only (UI\CardToast.lua's shout-outs)
function TTS.Net:BroadcastGuild(msg)
    if IsInGuild and IsInGuild() then QueueSend(msg, "GUILD", nil, true) end
end

-- Seconds until another challenge can be sent (0 = now)
function TTS.Net:InviteCooldownLeft()
    return math.max(0, math.ceil((self.lastInviteAt or -INVITE_COOLDOWN) + INVITE_COOLDOWN - GetTime()))
end

-- True while a challenge to this player is still looking for them (retrying routes)
function TTS.Net:IsInvitePending(target)
    return self.pendingInvites[NormalizeName(target or ""):lower()] ~= nil
end

-- Challenges can only be issued from the Waiting Room, which calls this.
function TTS.Net:InvitePlayer(target)
    if not target or target == "" then return end
    target = NormalizeName(target)

    if self:IsInvitePending(target) then
        Print(L("net.stillTrying", target))
        return
    end
    local wait = self:InviteCooldownLeft()
    if wait > 0 then
        Print(L("net.challengeCooldown", wait))
        return
    end

    local E = TTS.Engine
    if (E and E.inMatch) or (TTS.DeckPicker and TTS.DeckPicker:IsPending()) then
        Print(L("net.alreadyInMatch"))
        return
    end
    -- The deck is picked once they accept (and the picker closes the Deckbuilder)
    if E and not E:HasPlayableDeck() then
        Print(L("net.deckSize"))
        return
    end

    local inviteKey = target:lower()
    local matchId = NewMatchId()
    -- Whisper first
    self.routes[inviteKey] = nil
    -- route: the one this challenge is on now (nil = whisper). Kept here rather than read back
    -- from self.routes, which any message from them (e.g. a contact ping) changes.
    self.outgoingInvites[inviteKey] = { sentAt = time(), matchId = matchId, route = nil,
        tried = { ROUTE_LABELS.WHISPER } }
    self.pendingInvites[inviteKey] = target
    self.lastInviteAt = GetTime()
    if TTS.WaitingRoom and TTS.WaitingRoom.UpdateUI then TTS.WaitingRoom:UpdateUI() end

    self:Send(target, "INVITE:" .. TTS.VERSION .. ":" .. matchId .. ":" .. MyScore() .. ":" .. MyPvP())
    Print(L("net.inviteSent", target))
    self:AwaitInviteAck(inviteKey, matchId)
end

-- If the invite gets no INVITE_ACK, retry on the next route:
-- whisper -> party -> raid -> guild -> yell -> give up
-- Routes that can't reach the player (not grouped, no guild) are skipped.
function TTS.Net:AwaitInviteAck(inviteKey, matchId)
    TTS:SafeAfter(INVITE_ACK_TIMEOUT, function()
        local Net = TTS.Net
        local target = Net.pendingInvites[inviteKey]
        local invite = Net.outgoingInvites[inviteKey]
        -- Acknowledged, cancelled, or replaced by a newer challenge
        if not target or not invite or invite.matchId ~= matchId then return end

        local current = invite.route
        local nextRoute = NextRoute(current, target)

        if nextRoute then
            invite.route = nextRoute
            Net.routes[inviteKey] = nextRoute
            invite.sentAt = time()
            table.insert(invite.tried, ROUTE_LABELS[nextRoute])
            Print(L("net.retrying", target, ROUTE_LABELS[current or "WHISPER"], ROUTE_LABELS[nextRoute]))
            Net:Send(target, "INVITE:" .. TTS.VERSION .. ":" .. matchId .. ":" .. MyScore() .. ":" .. MyPvP())
            Net:AwaitInviteAck(inviteKey, matchId)
            return
        end

        Net.pendingInvites[inviteKey] = nil
        Net.outgoingInvites[inviteKey] = nil
        Net.routes[inviteKey] = nil

        local triedGroup = false
        for _, label in ipairs(invite.tried) do
            if label == ROUTE_LABELS.PARTY or label == ROUTE_LABELS.RAID then triedGroup = true end
        end

        local whisperMsg = L("net.whisper", TTS.DOWNLOAD_URL)
        addonWhispering = true
        pcall(SendChatMessage, whisperMsg, "WHISPER", nil, CharName(target))
        addonWhispering = false
        recentWhispers[CharName(target):lower()] = time() + WHISPER_ERROR_WINDOW
        local tried = table.concat(invite.tried, ", ")
        if triedGroup then
            Print(L("net.noResponse", target, tried))
        else
            Print(L("net.noResponseGroup", target, tried))
        end
    end)
end

-- =========================================================================
-- CONTACTS
-- WoW: Forever splits each realm into several hidden backend realms, and a custom
-- channel only reaches players on your own one; whispers reach all of them. So
-- everyone you play or see in the waiting room is saved as a contact, and while
-- the waiting room is open each one gets an addon-whisper CONTACT_PING (invisible
-- to both players). A contact who is queued shows up in your waiting room.
--   CONTACT_PING:<queued 0/1>:<score>:<rating>:<wins>:<losses>[:<account tag>]   answered with a CONTACT_PONG of the same
-- When someone becomes a direct contact (seen, played, or answered a ping) the two of
-- you swap contact lists, so one link across the realm split brings in everyone they
-- know. Shared entries carry how long ago their owner last saw that player:
--   CONTACT_LIST:<1 = send me yours>:<name>=<seconds ago>,<name>=<seconds ago>,...
-- (split over several messages). A shared contact keeps that age instead of being
-- refreshed, so the same expiry and size limit apply and offline players aren't kept
-- alive by passing them around. Shared contacts don't start swaps of their own until
-- they answer a ping. Older builds ignore all of these.
-- =========================================================================
local CONTACT_MAX = 50                  -- most recently seen contacts kept, for direct and shared each
local CONTACT_TTL = 30 * 24 * 60 * 60   -- forgotten after 30 days unseen
local CONTACT_PING_EVERY = 9            -- seconds between pings to one contact (the waiting room ticks every 10)
local CONTACT_PINGS_PER_TICK = 4         -- with the heartbeat, stays under the ~1 message/s addon limit
-- While the waiting room is closed, contacts are still pinged now and then, so contact lists
-- keep spreading (and players find each other) without anyone opening it
local BACKGROUND_PING_TICK = 15         -- seconds between background rounds
local BACKGROUND_PING_EVERY = 300       -- seconds between background pings to one contact
local BACKGROUND_PINGS_PER_TICK = 2
local CONTACT_REPLY_WAIT = 6            -- no pong by then: treat them as offline
local CONTACT_OFFLINE_BACKOFF = 120     -- seconds an offline contact is left alone...
local CONTACT_OFFLINE_MAX = 3600        -- ...doubling with each unanswered ping, up to this
local CONTACT_REACHED_FRESH = 60        -- a pong this recent sends challenges by whisper straight away
local CONTACT_SWAP_COOLDOWN = 600       -- seconds before swapping lists with the same player again
local CONTACT_LIST_CHUNK = 170          -- characters of entries per message (addon messages cap at 255)
-- Heard from this recently (a channel hello, LFM_HERE, LFM_QUEUED): one unanswered ping
-- doesn't hide them
local PRESENCE_GRACE = 240

-- Runtime state per lower-case name: { lastPing (queued), pingSent (went out), lastReached,
-- lastPresence (heard on the channel: census, LFM_HERE, community), offlineUntil, lastSwap }
local contactState = {}
-- Lower-case names pinged a moment ago, so their "No player named" error can be hidden
local pendingPings = {}

local function ContactDB()
    if type(TTS_Contacts) ~= "table" then TTS_Contacts = {} end
    return TTS_Contacts
end

local function ContactState(key)
    contactState[key] = contactState[key] or {}
    return contactState[key]
end

-- Keeps the lists small: drops anything long unseen, then the oldest past CONTACT_MAX.
-- Direct, channel (c.channel: only heard on FCCGTTSE) and shared contacts are capped
-- separately, so a busy channel or a big shared list never pushes out players you reached
-- yourself.
local function PruneContacts()
    local db = ContactDB()
    local direct, channel, shared, cutoff = {}, {}, {}, time() - CONTACT_TTL
    for key, c in pairs(db) do
        if type(c) ~= "table" or not c.name or (c.seen or 0) < cutoff then
            db[key] = nil
        else
            local group = c.shared and shared or c.channel and channel or direct
            group[#group + 1] = key
        end
    end
    for _, keys in ipairs({ direct, channel, shared }) do
        if #keys > CONTACT_MAX then
            table.sort(keys, function(a, b) return db[a].seen > db[b].seen end)
            for i = CONTACT_MAX + 1, #keys do db[keys[i]] = nil end
        end
    end
end

-- Sends our contact list to name, a few entries per message. wantTheirs asks for theirs back.
local function SendContactList(name, wantTheirs)
    ContactState(name:lower()).lastSwap = time()
    local db, now = ContactDB(), time()
    local list = {}
    for _, c in pairs(db) do
        if type(c) == "table" and c.name and not SameName(c.name, name) then list[#list + 1] = c end
    end
    table.sort(list, function(a, b) return (a.seen or 0) > (b.seen or 0) end)
    -- They keep at most CONTACT_MAX shared contacts (the most recently seen), so more is wasted
    for i = #list, CONTACT_MAX + 1, -1 do list[i] = nil end

    local chunks, current = {}, {}
    local length = 0
    for _, c in ipairs(list) do
        local entry = c.name .. "=" .. math.max(0, now - (c.seen or now))
        if length + #entry + 1 > CONTACT_LIST_CHUNK and #current > 0 then
            chunks[#chunks + 1] = table.concat(current, ",")
            current, length = {}, 0
        end
        current[#current + 1] = entry
        length = length + #entry + 1
    end
    -- An empty list still goes out, so a request for theirs is never lost
    if #current > 0 or #chunks == 0 then chunks[#chunks + 1] = table.concat(current, ",") end

    local flag = wantTheirs and "1" or "0"
    for i, entries in ipairs(chunks) do
        -- Only the first message asks for theirs; spaced out so the server doesn't throttle the burst
        local ask = (i == 1) and flag or "0"
        TTS:SafeAfter(0.5 + (i - 1) * 0.2, function()
            TTS.Net:Send(name, "CONTACT_LIST:" .. ask .. ":" .. entries)
        end)
    end
end

-- Adds the players from another contact's list. A newer sighting than ours updates the
-- age; nothing here counts as seeing them ourselves.
local function MergeSharedContacts(entries)
    local db, now = ContactDB(), time()
    for entry in (entries or ""):gmatch("[^,]+") do
        local name, age = entry:match("^(.-)=(%d+)$")
        name = name and NormalizeName(name)
        if name and name ~= "" and not TTS:IsDummyName(name) and not SameName(name, MyName()) then
            local seen = now - tonumber(age)
            local key = name:lower()
            local existing = db[key]
            if type(existing) ~= "table" then
                db[key] = { name = name, seen = seen, shared = true }
            elseif seen > (existing.seen or 0) then
                existing.seen = seen
            end
        end
    end
    PruneContacts()
end

-- Saves (or refreshes) a contact we reached ourselves, by their waiting-room name
-- ("Firstname Surname"). The first time they become a direct contact, we swap lists.
-- fromChannel: only heard on FCCGTTSE (census, LFM_HERE, LFM_QUEUED). Swaps exist to reach
-- players on other backend realms, and everyone on our channel hears each other already, so
-- these start no swap (with a busy channel, one census would start one with every player);
-- they become direct once reached another way (a ping, a list swap they start, a match).
function TTS.Net:AddContact(name, fromChannel)
    name = NormalizeName(name)
    if name == "" or TTS:IsDummyName(name) or SameName(name, MyName()) then return end
    local db = ContactDB()
    local key = name:lower()
    local before = db[key]
    local wasDirect = type(before) == "table" and not before.shared and not before.channel
    if fromChannel and wasDirect then
        before.seen = time()
        return
    end
    local becameDirect = not fromChannel and not wasDirect
    db[key] = { name = name, seen = time(), channel = fromChannel and true or nil }
    PruneContacts()

    local s = ContactState(key)
    if becameDirect and (time() - (s.lastSwap or 0)) >= CONTACT_SWAP_COOLDOWN then
        SendContactList(name, true)
    end
end

function TTS.Net:ContactRecentlyReached(name)
    local s = contactState[NormalizeName(name):lower()]
    return s and s.lastReached and (time() - s.lastReached) <= CONTACT_REACHED_FRESH or false
end

-- Our waiting-room state, as sent in pings and pongs
local function MyLFMFields()
    local queued = TTS.WaitingRoom and TTS.WaitingRoom.isQueued
    return (queued and "1" or "0") .. ":" .. MyScore() .. ":" .. MyPvP()
end

-- What pings and pongs carry: the above, then our account tag, which groups alts on the
-- leaderboard (Leaderboard.lua). Builds up to 1.6.1 neither send nor read the tag.
local function MyPingFields()
    local LB = TTS.Leaderboard
    return MyLFMFields() .. (LB and (":" .. LB:AccountId()) or "")
end

-- Our name with our version after it ("Firstname Surname-1.4.4"), ending lobby hellos and
-- LFM_HERE, for the update notice (UpdateNotice.lua). Every build's NormalizeName drops a
-- name's "-..." as a realm tag, so builds from before this read just the name.
local function NameField()
    return MyName() .. "-" .. TTS.VERSION
end

-- who: the name the game gives for the sender (nil or secret: the one in the message)
local function NoteVersion(nameField, who)
    local version = nameField:match("%-([%d%.]+)$")
    if not version or not TTS.UpdateNotice then return end
    if IsSecret(who) or type(who) ~= "string" or who == "" then who = nameField end
    TTS.UpdateNotice:Heard(NormalizeName(who), version)
end

-- Asks who is waiting (queued players answer with LFM_QUEUED), and says we're online:
--   LFM_QUERY:<queued 0/1>:<score>:<pvp>:<name>   (1.0.4 and earlier send a bare LFM_QUERY)
function TTS.Net:SendQuery()
    self:BroadcastLFM("LFM_QUERY:" .. MyLFMFields() .. ":" .. MyName())
end

-- A contact reported they are queued: show them like a channel announce would.
-- pvp: their { rating, wins, losses } (PvPRecord.lua), if sent
local function NoteContactWaiting(name, score, pvp)
    local WR = TTS.WaitingRoom
    if not WR then return end
    WR.players[name] = time()
    if score then WR.scores[name:lower()] = score end
    if pvp then WR.pvp[name:lower()] = pvp end
    if WR.frame and WR.frame:IsShown() then WR:UpdateUI() end
end

-- Pings the contacts that are due: direct before shared, then most recently seen first
-- (the waiting room calls this; background = the slower rounds while it is closed)
function TTS.Net:PingContacts(background)
    local E = TTS.Engine
    if E and E.inMatch then return end
    local every = background and BACKGROUND_PING_EVERY or CONTACT_PING_EVERY
    local perTick = background and BACKGROUND_PINGS_PER_TICK or CONTACT_PINGS_PER_TICK
    local db, now = ContactDB(), time()
    local due = {}
    for key, c in pairs(db) do
        local s = ContactState(key)
        if type(c) == "table" and c.name and not SameName(c.name, MyName())
            and (s.offlineUntil or 0) <= now and (now - (s.lastPing or 0)) >= every then
            due[#due + 1] = c
        end
    end
    table.sort(due, function(a, b)
        if (a.shared or false) ~= (b.shared or false) then return not a.shared end
        return (a.seen or 0) > (b.seen or 0)
    end)

    local fields = MyPingFields()
    for i = 1, math.min(#due, perTick) do
        local name = due[i].name
        local key = name:lower()
        ContactState(key).lastPing = now
        -- Spaced out so the server doesn't throttle the burst
        -- The reply wait starts when the ping actually goes out: on a busy channel it can sit
        -- in the send queue for longer than CONTACT_REPLY_WAIT (or be dropped from it)
        TTS:SafeAfter((i - 1) * 0.15, function()
            SendDirect("T:" .. name .. ":" .. MyName() .. ":CONTACT_PING:" .. fields, "WHISPER", name, true, function()
                local sentAt = time()
                ContactState(key).pingSent = sentAt
                pendingPings[key] = sentAt + CONTACT_REPLY_WAIT
                TTS:SafeAfter(CONTACT_REPLY_WAIT, function()
                    local s = ContactState(key)
                    if (s.lastReached or 0) < sentAt then
                        -- Unanswered pings in a row (since they last answered) double the wait,
                        -- so a player who is gone for the day isn't pinged every few minutes
                        if (s.lastReached or 0) > (s.lastMissAt or 0) then s.missed = 0 end
                        s.missed = (s.missed or 0) + 1
                        s.lastMissAt = time()
                        local wait = math.min(CONTACT_OFFLINE_BACKOFF * 2 ^ (s.missed - 1), CONTACT_OFFLINE_MAX)
                        s.offlineUntil = math.max(s.offlineUntil or 0, time() + wait)
                    end
                    if pendingPings[key] and pendingPings[key] <= time() then pendingPings[key] = nil end
                end)
            end)
        end)
    end
end

-- Contacts known to be online but not in the waiting room: { name, score, pvp }, sorted by
-- collection score (highest first), then name.
-- Online = answered (or sent) a ping within ONLINE_WINDOW, and not silent on a later ping
-- (unless the channel heard from them within PRESENCE_GRACE: one lost whisper on a busy
-- channel doesn't hide someone the census just found).
local ONLINE_WINDOW = BACKGROUND_PING_EVERY + 120
local function SilentOnPing(s, now)
    local sent = s.pingSent or 0
    if sent <= s.lastReached or (now - sent) <= CONTACT_REPLY_WAIT then return false end
    return not (s.lastPresence and (now - s.lastPresence) <= PRESENCE_GRACE)
end
function TTS.Net:GetOnlineIdleContacts()
    local now, list = time(), {}
    local WR = TTS.WaitingRoom
    for key, c in pairs(ContactDB()) do
        local s = contactState[key]
        if type(c) == "table" and c.name and s and s.lastReached and not s.queued
            and (now - s.lastReached) <= ONLINE_WINDOW
            and not SilentOnPing(s, now)
            and not (WR and WR.players and WR.players[c.name])
            and not SameName(c.name, MyName()) then
            list[#list + 1] = { name = c.name, score = s.score, pvp = s.pvp }
        end
    end
    -- Highest collection score first (unknown scores last), then by name
    table.sort(list, function(a, b)
        local sa, sb = tonumber(a.score) or -1, tonumber(b.score) or -1
        if sa ~= sb then return sa > sb end
        return a.name:lower() < b.name:lower()
    end)
    return list
end

-- Whispers msg to up to max contacts known to be online (queued or not, as above), the ones
-- sent this kind (tag) least recently first. The channel can't carry addon messages, so this
-- is how a queued player's heartbeat and leave reach the players around them.
function TTS.Net:WhisperOnlineContacts(msg, max, tag)
    local now, list = time(), {}
    for key, c in pairs(ContactDB()) do
        local s = contactState[key]
        if type(c) == "table" and c.name and s and s.lastReached
            and (now - s.lastReached) <= ONLINE_WINDOW and not SilentOnPing(s, now)
            and not SameName(c.name, MyName()) then
            list[#list + 1] = { name = c.name, s = s }
        end
    end
    local field = "sent_" .. (tag or "msg")
    table.sort(list, function(a, b) return (a.s[field] or 0) < (b.s[field] or 0) end)
    for i = 1, math.min(#list, max) do
        list[i].s[field] = now
        SendDirect(msg, "WHISPER", list[i].name, "mid")
    end
end

-- =========================================================================
-- LEADERBOARD SWAPS
-- The collection leaderboard (Systems\Leaderboard.lua) spreads like the contact lists: now
-- and then we send ours to one online contact and ask for theirs.
--   CONTACT_BOARD:<1 = send me yours>:<name>=<score>=<seconds ago>[=<account tag>],...
-- (split over messages; the account tag groups alts, Leaderboard.lua)
-- Each contact gets the whole board (our top BOARD_SHARE) the first time this session, then
-- only what moved since. One we've never swapped with this session first gets a probe (just
-- our own score, one message): older builds ignore it, so they aren't sent the rest, and a
-- build that answers gets the board in return. CONTACT_ messages are background traffic
-- (TTS.Net:Send), behind challenges and games.
-- =========================================================================
do
    local BOARD_SWAP_EVERY = 120      -- seconds between swaps we start (any contact)
    local BOARD_SWAP_COOLDOWN = 1800  -- seconds before we start one with the same contact again
    local BOARD_REPLY_COOLDOWN = 300  -- seconds before we answer the same contact's ask again
    local BOARD_SHARE = 40            -- entries at most in a whole board
    -- While the leaderboard window is open it polls (BoardPoll on opening, then faster ticks)
    local OPEN_SWAP_EVERY = 30        -- seconds between swaps we start while it is open
    local OPEN_SWAP_COOLDOWN = 300    -- ...with the same contact again (= their reply cooldown)
    local POLL_SWAPS = 3              -- swaps started at once as it opens
    local lastBoardSwap = 0

    -- Sends name our board (probe: only our own entry). wantTheirs asks for theirs back.
    local function SendBoard(name, wantTheirs, probe)
        local LB = TTS.Leaderboard
        if not LB then return end
        local s = ContactState(name:lower())
        local entries
        if probe then
            entries = { MyName() .. "=" .. MyScore() .. "=0=" .. LB:AccountId() }
        else
            entries = LB:ShareList(BOARD_SHARE, s.boardSentAt, name)
            s.boardSentAt = time()
        end
        local chunks, current, length = {}, {}, 0
        for _, entry in ipairs(entries) do
            if length + #entry + 1 > CONTACT_LIST_CHUNK and #current > 0 then
                chunks[#chunks + 1] = table.concat(current, ",")
                current, length = {}, 0
            end
            current[#current + 1] = entry
            length = length + #entry + 1
        end
        if #current > 0 or #chunks == 0 then chunks[#chunks + 1] = table.concat(current, ",") end
        for i, part in ipairs(chunks) do
            local ask = (i == 1 and wantTheirs) and "1" or "0"
            TTS:SafeAfter(0.5 + (i - 1) * 0.25, function()
                TTS.Net:Send(name, "CONTACT_BOARD:" .. ask .. ":" .. part)
            end)
        end
    end

    -- Up to n online contacts we haven't started a swap with for `cooldown` seconds, the ones
    -- swapped with least lately first
    local function PickPeers(n, cooldown)
        local now, list = time(), {}
        for key, c in pairs(ContactDB()) do
            local s = contactState[key]
            if type(c) == "table" and c.name and s and s.lastReached
                and (now - s.lastReached) <= ONLINE_WINDOW and not SilentOnPing(s, now)
                and not SameName(c.name, MyName())
                and now - (s.lastBoardSwap or 0) >= cooldown then
                list[#list + 1] = { name = c.name, at = s.lastBoardSwap or 0 }
            end
        end
        table.sort(list, function(a, b) return a.at < b.at end)
        for i = #list, n + 1, -1 do list[i] = nil end
        return list
    end

    -- Starts a swap with name (a probe if they haven't answered one this session)
    local function StartSwap(name)
        local E = TTS.Engine
        if E and E.inMatch then return end
        local s = ContactState(name:lower())
        s.lastBoardSwap = time()
        if s.boardCapable then
            SendBoard(name, true)
        else
            s.boardProbing = true
            SendBoard(name, true, true)
        end
    end

    local function BoardOpen()
        local LB = TTS.Leaderboard
        return LB and LB.frame and LB.frame:IsShown() or false
    end

    -- From the background rounds (StartBackgroundPings): every BOARD_SWAP_EVERY, a swap with
    -- the online contact we've swapped with least lately. While the leaderboard is open,
    -- every OPEN_SWAP_EVERY, with anyone not swapped with for OPEN_SWAP_COOLDOWN.
    function TTS.Net:BoardTick()
        local E = TTS.Engine
        if not TTS.Leaderboard or (E and E.inMatch) then return end
        local open = BoardOpen()
        if time() - lastBoardSwap < (open and OPEN_SWAP_EVERY or BOARD_SWAP_EVERY) then return end
        local peer = PickPeers(1, open and OPEN_SWAP_COOLDOWN or BOARD_SWAP_COOLDOWN)[1]
        if not peer then return end
        lastBoardSwap = time()
        StartSwap(peer.name)
    end

    -- The leaderboard was just opened (Leaderboard.lua): pings the contacts that are due, for
    -- their current scores, and swaps with up to POLL_SWAPS of them straight away (a few
    -- seconds apart). Opening it again soon after finds them on cooldown and sends little.
    function TTS.Net:BoardPoll()
        local E = TTS.Engine
        if not TTS.Leaderboard or (E and E.inMatch) then return end
        self:PingContacts()
        local peers = PickPeers(POLL_SWAPS, OPEN_SWAP_COOLDOWN)
        if #peers > 0 then lastBoardSwap = time() end
        for i, peer in ipairs(peers) do
            TTS:SafeAfter((i - 1) * 3, function() StartSwap(peer.name) end)
        end
    end

    -- While it stays open, the background rounds ping like the waiting room does
    function TTS.Net:BoardOpen() return BoardOpen() end

    -- CONTACT_BOARD from sender (OnReceive)
    function TTS.Net:OnBoard(msg, sender)
        local LB = TTS.Leaderboard
        if not LB then return end
        local ask, entries = msg:match("^CONTACT_BOARD:(%d):(.*)$")
        if not ask then return end
        local s = ContactState(sender:lower())
        s.boardCapable = true
        LB:Merge(entries, sender)
        if s.boardProbing then
            -- They answered our probe: now they get the board itself
            s.boardProbing = nil
            SendBoard(sender, false)
        elseif ask == "1" and time() - (s.boardReplied or 0) >= BOARD_REPLY_COOLDOWN then
            s.boardReplied = time()
            -- We know they take part, so a swap of our own with them can wait
            s.lastBoardSwap = time()
            SendBoard(sender, false)
        end
    end
end

-- =========================================================================
-- CENSUS
-- Finds everyone with the addon in our party, raid or guild, queued or not, so they show in
-- the waiting room (and become contacts, which spreads them to other backend realms). The
-- channel's players are found by its hellos instead (CHANNEL LINES).
--   LFM_CENSUS:<score>:<pvp>:<name>             asked while our waiting room is open and we're not queued
--   LFM_HERE:<queued 0/1>:<score>:<pvp>:<name>-<version>  every client's answer, broadcast so all askers benefit
-- (<pvp> = <rating>:<wins>:<losses>, PvPRecord.lua)
-- One census per CENSUS_EVERY across the whole guild (anyone's counts), and each client
-- answers at most once per CENSUS_REPLY_COOLDOWN after a random delay, so a big guild
-- doesn't answer in one burst. Older builds ignore both.
-- =========================================================================
local CENSUS_EVERY = 60
local BACKGROUND_CENSUS_EVERY = 180   -- with the waiting room closed (StartBackgroundPings)
local CENSUS_REPLY_COOLDOWN = 30
local CENSUS_REPLY_JITTER = 5
local lastCensusSeen = 0
local lastCensusReply = 0

-- Someone is online: remember them like an answered ping. onChannel: heard in a channel
-- hello or an LFM_ message (party, guild, whisper), so on our backend realm: no list swap
-- (AddContact's fromChannel). Community.lua's players, maybe on another backend realm, are
-- added like any other contact.
local function NotePresence(name, queued, score, pvp, onChannel)
    name = NormalizeName(name or "")
    if name == "" or SameName(name, MyName()) then return end
    TTS.Net:AddContact(name, onChannel)
    local s = ContactState(name:lower())
    s.lastReached = time()
    if onChannel then s.lastPresence = s.lastReached end
    s.offlineUntil = nil
    s.queued = queued
    s.score = score or s.score
    s.pvp = pvp or s.pvp
    if score and TTS.Leaderboard then TTS.Leaderboard:Heard(name, score) end
    if queued then
        NoteContactWaiting(name, score, pvp)
    elseif TTS.WaitingRoom and TTS.WaitingRoom.frame and TTS.WaitingRoom.frame:IsShown() then
        TTS.WaitingRoom:UpdateUI()
    end
end
-- Community.lua reports the players it finds the same way
TTS.Net.NotePresence = NotePresence

-- Called by the waiting room (on open and every tick), and with background = true by the
-- background rounds whether or not it is open. Only asks when it is our turn to.
-- Never while queued: askers are listed as not waiting.
function TTS.Net:RunCensus(background)
    local E, WR = TTS.Engine, TTS.WaitingRoom
    if (E and E.inMatch) or (WR and WR.isQueued) then return end
    if not background and not (WR and WR.frame and WR.frame:IsShown()) then return end
    -- Anyone's census counts: its answers are broadcast, so we heard them too
    if time() - lastCensusSeen < (background and BACKGROUND_CENSUS_EVERY or CENSUS_EVERY) then return end
    lastCensusSeen = time()
    self:BroadcastLFM("LFM_CENSUS:" .. MyScore() .. ":" .. MyPvP() .. ":" .. MyName())
end

local function OnCensus(msg, sender)
    lastCensusSeen = time()
    local score, r, w, l, name = msg:match("^LFM_CENSUS:(%d+):(%d+):(%d+):(%d+):(.+)$")
    -- The asker has their waiting room open and isn't queued
    if name then NotePresence(name, false, tonumber(score), TTS.PvP.Parse(r, w, l), true) end
    local E = TTS.Engine
    if (E and E.inMatch) or time() - lastCensusReply < CENSUS_REPLY_COOLDOWN then return end
    lastCensusReply = time()
    TTS:SafeAfter(math.random() * CENSUS_REPLY_JITTER, function()
        TTS.Net:BroadcastLFM("LFM_HERE:" .. MyLFMFields() .. ":" .. NameField())
    end)
end

local function OnHere(msg, sender)
    local queued, score, r, w, l, name = msg:match("^LFM_HERE:(%d):(%d+):(%d+):(%d+):(%d+):(.+)$")
    if not name then return end
    NotePresence(name, queued == "1", tonumber(score), TTS.PvP.Parse(r, w, l), true)
    NoteVersion(name, sender)
end

-- =========================================================================
-- CHANNEL LINES
-- Forever refuses addon messages in custom channels, and an addon may only type into one
-- during a click or key press (a timer can't). So the channel carries just these typed
-- lines, each sent from a click, and hidden from chat by a filter:
--   FCCG1:H:<queued 0/1>:<score>:<pvp>:<name>-<version>   hello: opening the waiting room, Refresh, Join
--   FCCG1:L:<name>                               Leave
-- Everyone who hears a hello whispers back an LFM_HERE (queued or not), so whoever says hello
-- sees who is online and who is waiting. After that, whispers keep them listed: a queued
-- player's heartbeat (WhisperOnlineContacts) and the contact pings.
-- =========================================================================
local LINE_TAG = "FCCG1:"
local HELLO_REPLY_COOLDOWN = 20   -- seconds before answering the same player's hello again
local HELLO_REPLY_JITTER = 3      -- replies are spread out, so a busy channel doesn't answer at once
local LINE_REPEAT_GAP = 5         -- the same line twice within this many seconds is sent once
local helloReplies = {}           -- [lowerName] = time() we last answered their hello
local lastLineText, lastLineAt = nil, -math.huge

-- Only from a click handler, or code it runs straight away: typed chat sent from anywhere
-- else (a timer, an event) is blocked by the game
-- channelName, tag: the queue's channel and QUEUE_LINE_TAG (TTS.Net:SayInQueue), else FCCGTTSE's
local QUEUE_LINE_TAG = "FCCGQ1:"
local function SayInChannel(body, channelName, tag)
    local id = GetLFMChannelId(channelName)
    if not id or not SendChatMessage then return false end
    local text = (tag or LINE_TAG) .. body
    if text == lastLineText and GetTime() - lastLineAt < LINE_REPEAT_GAP then return true end
    lastLineText, lastLineAt = text, GetTime()
    SendChatMessage(text, "CHANNEL", nil, id)
    return true
end

-- Click handlers only (see SayInChannel)
function TTS.Net:SayHello()
    local E = TTS.Engine
    if E and E.inMatch then return end
    SayInChannel("H:" .. MyLFMFields() .. ":" .. NameField())
end

function TTS.Net:SayLeave()
    SayInChannel("L:" .. MyName())
end

-- The queue's lines (Systems\Queue.lua), into its own channel: click handlers only, as above
function TTS.Net:SayInQueue(body)
    return SayInChannel(body, QUEUE_CHANNEL, QUEUE_LINE_TAG)
end

local function OnChannelLine(text, author)
    local body = text:sub(#LINE_TAG + 1)
    local kind = body:sub(1, 2)
    if kind == "H:" then
        local queued, score, r, w, l, name = body:match("^H:(%d):(%d+):(%d+):(%d+):(%d+):(.+)$")
        if not name then return end
        local nameField = name
        name = NormalizeName(name)
        if name == "" or SameName(name, MyName()) then return end
        NoteVersion(nameField, author)
        NotePresence(name, queued == "1", tonumber(score), TTS.PvP.Parse(r, w, l), true)
        -- Someone opened the waiting room: if we're in a game, it goes on their list
        if TTS.Spectate then TTS.Spectate:OnHello(name) end
        local E = TTS.Engine
        if E and E.inMatch then return end
        local key = name:lower()
        if time() - (helloReplies[key] or 0) < HELLO_REPLY_COOLDOWN then return end
        helloReplies[key] = time()
        TTS:SafeAfter(math.random() * HELLO_REPLY_JITTER, function()
            SendDirect("LFM_HERE:" .. MyLFMFields() .. ":" .. NameField(), "WHISPER", name, "mid")
        end)
    elseif kind == "L:" then
        local name = NormalizeName(body:match("^L:(.+)$") or "")
        if name ~= "" and not SameName(name, MyName()) then
            TTS.Net:OnReceive("LFM_LEAVE:" .. name, name)
        end
    end
end

-- "5. FCCGTTSE" or "FCCGTTSE" -> is it ours (wanted: which one, default FCCGTTSE)
local function IsNamedChannel(wanted, ...)
    for i = 1, select("#", ...) do
        local s = select(i, ...)
        if not IsSecret(s) and type(s) == "string" and s:gsub("^%d+%.%s*", ""):upper() == wanted then return true end
    end
    return false
end
local function IsOurChannel(...) return IsNamedChannel(LFM_CHANNEL, ...) end

-- Our lines never show in chat (the channels aren't in a chat window, unless someone adds them)
if ChatFrame_AddMessageEventFilter then
    ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL", function(_, _, text, ...)
        if IsSecret(text) then return false end
        if type(text) == "string" and (text:sub(1, #LINE_TAG) == LINE_TAG
            or text:sub(1, #QUEUE_LINE_TAG) == QUEUE_LINE_TAG) then return true end
        return false, text, ...
    end)
end

local lineFrame = CreateFrame("Frame")
lineFrame:RegisterEvent("CHAT_MSG_CHANNEL")
-- text, playerName, languageName, channelName, playerName2, specialFlags, zoneChannelID,
-- channelIndex, channelBaseName
lineFrame:SetScript("OnEvent", function(_, _, text, author, _, channelName, _, _, _, _, baseName)
    if IsSecret(text) or type(text) ~= "string" then return end
    if text:sub(1, #QUEUE_LINE_TAG) == QUEUE_LINE_TAG then
        if IsNamedChannel(QUEUE_CHANNEL, baseName, channelName) and TTS.Queue then
            TTS.Queue:OnChannelLine(text:sub(#QUEUE_LINE_TAG + 1))
        end
        return
    end
    if text:sub(1, #LINE_TAG) ~= LINE_TAG then return end
    if not IsOurChannel(baseName, channelName) then return end
    OnChannelLine(text, author)
end)

-- Slow background rounds from login on. The waiting room pings faster while it is open,
-- so these skip then (and during a match, which PingContacts already skips).
function TTS.Net:StartBackgroundPings()
    if self.backgroundPings then return end   -- PLAYER_ENTERING_WORLD fires on every loading screen
    self.backgroundPings = true
    local function Round()
        local WR = TTS.WaitingRoom
        if not (WR and WR.frame and WR.frame:IsShown()) then
            -- The leaderboard open: the waiting room's faster pings, for fresh scores
            TTS.Net:PingContacts(not TTS.Net:BoardOpen())
        end
        TTS.Net:RunCensus(true)
        TTS.Net:BoardTick()
        TTS:SafeAfter(BACKGROUND_PING_TICK, Round)
    end
    -- First round once the login burst (channel join, addon loading) has settled
    TTS:SafeAfter(20, Round)
end

-- Hides the "No player named ... is currently playing" error for players the addon just
-- whispered (contact pings, waiting-room messages: they are offline, nothing the player did).
-- Other such errors, e.g. from the player's own whispers, still show.
-- Matched in lower case: Forever's server sends its own wording ("No Player named '...'")
local notFoundPattern
if ERR_CHAT_PLAYER_NOT_FOUND_S then
    notFoundPattern = "^" .. ERR_CHAT_PLAYER_NOT_FOUND_S:lower():gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
end

-- Whispers the player types themselves: their errors are real and must show
local function NoteOwnWhisper(_, chatType, _, target)
    if IsSecret(chatType) or IsSecret(target) then return end
    if addonWhispering or chatType ~= "WHISPER" or type(target) ~= "string" then return end
    ownWhispers[NormalizeName(target):lower()] = time() + WHISPER_ERROR_WINDOW
end
if hooksecurefunc then
    if type(SendChatMessage) == "function" then pcall(hooksecurefunc, "SendChatMessage", NoteOwnWhisper) end
    if C_ChatInfo and type(C_ChatInfo.SendChatMessage) == "function" then
        pcall(hooksecurefunc, C_ChatInfo, "SendChatMessage", NoteOwnWhisper)
    end
end

-- Names compared without case, spaces or punctuation ("Thordak  Stormrend" = "thordak stormrend")
local function Squash(s) return (s:lower():gsub("[%s%p]", "")) end

local function OfflinePingFilter(_, _, msg, ...)
    if IsSecret(msg) then return false end
    if type(msg) ~= "string" then return false, msg, ... end
    local lower = msg:lower()
    local named = notFoundPattern and lower:match(notFoundPattern)
    if not named and not lower:find("no player named", 1, true) then return false, msg, ... end
    local now = time()
    local squashedMsg = Squash(msg)
    local namedKey = named and Squash(NormalizeName((named:gsub("^['\"]", ""):gsub("['\"]$", ""))))
    local function Matches(key)
        local k = Squash(key)
        if k == "" then return false end
        if namedKey then return namedKey == k end
        return squashedMsg:find(k, 1, true) ~= nil
    end
    local function OwnWhisper(key) return (ownWhispers[key] or 0) >= now end

    -- Some failures come back with no name at all ("No Player named ''"), so there's nothing
    -- to match: it's ours if the addon has whispered lately and the player hasn't
    local blank = lower:match("no player named%s*(.-)%s*is currently playing")
    if blank and blank:gsub("['\"%s]", "") == "" then
        local oursRecently = false
        for key, expires in pairs(recentWhispers) do
            if expires >= now then oursRecently = true end
        end
        for _, expires in pairs(ownWhispers) do
            if expires >= now then return false, msg, ... end
        end
        if oursRecently then return true end
        return false, msg, ...
    end

    for key, expires in pairs(recentWhispers) do
        if expires < now then
            recentWhispers[key] = nil
        elseif not OwnWhisper(key) and Matches(key) then
            -- A contact we pinged is offline: leave them alone for a while
            if pendingPings[key] then
                pendingPings[key] = nil
                local s = ContactState(key)
                s.offlineUntil = math.max(s.offlineUntil or 0, now + CONTACT_OFFLINE_BACKOFF)
            end
            return true
        end
    end
    -- Late or oddly worded: still ours if it names a saved contact the player didn't whisper
    for key, c in pairs(ContactDB()) do
        if type(c) == "table" and not OwnWhisper(key) and Matches(key) then return true end
    end
    return false, msg, ...
end
if ChatFrame_AddMessageEventFilter then
    ChatFrame_AddMessageEventFilter("CHAT_MSG_SYSTEM", OfflinePingFilter)
end

-- A match is set up with theirVersion (from their INVITE or ACCEPT): numbering starts over,
-- on only if they understand it (SEQUENCED MATCH MESSAGES)
function TTS.Net:BeginMatchSequence(theirVersion)
    self.theirVersion = theirVersion
    self.seqOn = VersionAtLeast(theirVersion, SEQ_MIN_VERSION) and VersionAtLeast(TTS.VERSION, SEQ_MIN_VERSION)
    self.sendSeq = 0
    self.sentLog = {}
    self.resentAt = {}
    self.recvSeq = 0
    self.recvBuffer = {}
    self.seqGapFor = nil
    self.theirLastSeq = 0
end

-- The first message after a gap: the lowest one waiting, or with none waiting, the one after
-- the last they say they've sent (NoteTheirLastSeq) if we're short of it. nil: no gap.
local function FirstAfterGap(self)
    local first
    for s in pairs(self.recvBuffer or {}) do
        if not first or s < first then first = s end
    end
    if not first and (self.theirLastSeq or 0) > (self.recvSeq or 0) then first = self.theirLastSeq + 1 end
    return first
end

-- "Are you still there?" and its answer go unnumbered and carry the last numbered message
-- the sender has sent (ACTION:ALIVE?:<seq> / ACTION:ALIVE:<seq>). Numbered, a lost one would
-- itself be a lost last message; this way any one that arrives shows us the gap at the end.
function TTS.Net:SendPing(target, kind)
    return self:Send(target, "ACTION:" .. kind .. ":" .. tostring(self.sendSeq or 0))
end

function TTS.Net:NoteTheirLastSeq(n)
    n = tonumber(n)
    if not (n and self.seqOn and self.recvBuffer) then return end
    if n > (self.theirLastSeq or 0) then self.theirLastSeq = n end
    self:ArmSeqGapWait()
end

-- Whether the current opponent answers "are you still there?" (PvPRecord.lua): 1.1.0 on
local ALIVE_MIN_VERSION = { 1, 1, 0 }
function TTS.Net:OpponentAnswersAlive()
    return VersionAtLeast(self.theirVersion, ALIVE_MIN_VERSION)
end

-- Hands the waiting messages to OnReceive in order, as far as there is no gap
function TTS.Net:DrainSequenced()
    local buf = self.recvBuffer
    while buf do
        local nextSeq = (self.recvSeq or 0) + 1
        local m = buf[nextSeq]
        if not m then return end
        buf[nextSeq] = nil
        self.recvSeq = nextSeq   -- before handling it, so an error there can't repeat it
        self:OnReceive(m[1], m[2])
        if self.recvBuffer ~= buf then return end   -- a new match started meanwhile
    end
end

-- A message is missing with later ones waiting (or after the last one they say they sent):
-- give it SEQ_GAP_WAIT seconds (it may only be late), then ask for it again a few times;
-- failing that, carry on from the next one that did arrive
function TTS.Net:ArmSeqGapWait()
    local buf, waitingFor = self.recvBuffer, (self.recvSeq or 0) + 1
    if not buf or not FirstAfterGap(self) or self.seqGapFor == waitingFor then return end
    self.seqGapFor = waitingFor
    local asked = 0
    local function Check()
        if self.recvBuffer ~= buf or (self.recvSeq or 0) + 1 ~= waitingFor then return end
        local first = FirstAfterGap(self)
        if not first then self.seqGapFor = nil; return end
        local E = TTS.Engine
        local from = (buf[first] and buf[first][2]) or (E and E.opponent)
        if asked < SEQ_RESEND_TRIES and E and E.inMatch and from then
            asked = asked + 1
            local last = math.min(first - 1, waitingFor + SEQ_RESEND_BATCH - 1)
            self:Send(from, SEQ_RESEND_PREFIX .. waitingFor .. ":" .. last)
            TTS:SafeAfter(SEQ_RESEND_WAIT, Check)
            return
        end
        self.seqGapFor = nil
        if E and E.inMatch then
            local which = (first - 1 > waitingFor) and ("messages " .. waitingFor .. "-" .. (first - 1))
                or ("message " .. waitingFor)
            E:Log("Network: " .. which .. " from " .. tostring(E.opponent)
                .. " never arrived; carrying on without it.", "ERROR")
        end
        self.recvSeq = first - 1
        self:DrainSequenced()
        self:ArmSeqGapWait()
    end
    TTS:SafeAfter(SEQ_GAP_WAIT, Check)
end

-- Whether an envelope is still waiting in our own send queue (throttled or locked down):
-- then it isn't lost, only late, and a second copy would just add to the backlog
local function StillQueued(envelope)
    for _, q in pairs(sendQueues) do
        for _, m in ipairs(q) do
            if m.msg == envelope then return true end
        end
    end
    return false
end

-- They're missing our numbered messages first..last: the very same envelopes go again (the
-- ones still kept). Sending is slow (SEND_RATE), so nothing goes twice that may still be on
-- its way: one still queued, or resent less than SEQ_RESEND_COOLDOWN ago. Any copy that does
-- arrive twice is dropped there as a repeat. The cool-down is shorter than the asker's
-- SEQ_RESEND_WAIT: as long as that, and each next request (SEQ_RESEND_WAIT after the last)
-- could land just inside it and be ignored, so a lost copy went again on every other try.
local SEQ_RESEND_COOLDOWN = SEQ_RESEND_WAIT / 2
function TTS.Net:ResendSequenced(target, first, last)
    local log = self.sentLog
    if not (log and first and last) or first < 1 or last < first then return end
    last = math.min(last, self.sendSeq or 0, first + SEQ_RESEND_BATCH - 1)
    first = math.max(first, (self.sendSeq or 0) - SENT_LOG_SIZE + 1)
    self.resentAt = self.resentAt or {}
    local now = GetTime()
    for seq = first, last do
        local envelope = log[seq]
        local at = self.resentAt[envelope]
        if envelope and not StillQueued(envelope) and not (at and now - at < SEQ_RESEND_COOLDOWN) then
            self.resentAt[envelope] = now
            local resentAt = self.resentAt
            -- The cool-down runs from when it actually leaves, not from when it was queued
            self:SendEnvelope(target, envelope, false, function() resentAt[envelope] = GetTime() end)
        end
    end
end

-- A numbered match message: handled now if it's the next one, else kept until it is
function TTS.Net:ReceiveSequenced(seq, inner, from)
    if seq <= (self.recvSeq or 0) then return end   -- had it already (or gave up on it)
    self.recvBuffer = self.recvBuffer or {}
    self.recvBuffer[seq] = { inner, from }
    self:DrainSequenced()
    self:ArmSeqGapWait()
end

-- Unwraps an addon message and hands it to OnReceive if it is meant for us.
-- chatType is how it arrived (WHISPER, PARTY, RAID, GUILD...); replies go back the same way.
function TTS.Net:OnChannelMessage(message, sender, chatType)
    local kind = message:sub(1, 2)
    local from, inner, seq
    if kind == "S:" then
        local matchId
        matchId, from, seq, inner = message:match("^S:([^:]+):([^:]+):(%d+):(.*)$")
        seq = tonumber(seq)
        if not (matchId and seq and not SameName(from, MyName()) and self.matchId and matchId == self.matchId) then
            return
        end
    elseif kind == "T:" then
        local recipient
        recipient, from, inner = message:match("^T:([^:]+):([^:]+):(.*)$")
        if not (recipient and not SameName(from, MyName()) and SameName(recipient, MyName())) then
            return
        end
    elseif kind == "M:" then
        local matchId
        matchId, from, inner = message:match("^M:([^:]+):([^:]+):(.*)$")
        if not (matchId and not SameName(from, MyName()) and self.matchId and matchId == self.matchId) then
            return
        end
    end

    if from then
        local key = NormalizeName(from):lower()
        if ROUTE_LABELS[chatType] then
            self.routes[key] = chatType
        elseif inner:match("^INVITE:") then
            -- A fresh challenge: answer by whisper
            self.routes[key] = nil
        end
        if seq then
            self:ReceiveSequenced(seq, inner, from)
        else
            self:OnReceive(inner, from)
        end
    elseif message:match("^LFM_") or message:match("^Q_") then
        -- (Q_: the matchmaking queue's presence, Systems\Queue.lua)
        self:OnReceive(message, sender)
    elseif message:match("^CARD_SHOUT:") and chatType == "GUILD" then
        -- A guildmate found a foil or boss card, or pulled one from a booster pack (UI\CardToast.lua)
        if TTS.CardToast then TTS.CardToast:OnShout(message, sender) end
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("CHAT_MSG_ADDON")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("GROUP_ROSTER_UPDATE")

-- The roster changes several times while a party forms: rejoin once it has settled
local ROSTER_SETTLE = 5
local rosterChange = 0

f:SetScript("OnEvent", function(self, event, ...)
    if event == "GROUP_ROSTER_UPDATE" then
        rosterChange = rosterChange + 1
        local this = rosterChange
        TTS:SafeAfter(ROSTER_SETTLE, function()
            if this == rosterChange then RejoinLFMChannel() end
        end)
        return
    end
    if event == "ADDON_LOADED" then
        local loadedName = ...
        if loadedName == ADDON_NAME then
            if TTS.EnsureDeckSlots then
                TTS:EnsureDeckSlots()
            else
                TTS_SavedDecks = TTS_SavedDecks or {
                    [1] = { name = "Default Deck", cards = {} }
                }
                TTS_ActiveDeckIndex = TTS_ActiveDeckIndex or 1
            end
            if TTS.MainFrame and TTS.MainFrame.UpdatePlayState then
                TTS.MainFrame:UpdatePlayState()
            end
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- Delay so the default channels (General, Trade...) take their usual numbers first
        local _, isReloadingUi = ...
        TTS:SafeAfter(5, function()
            -- A /reload keeps the channel as it was joined, which may be an older build's
            -- JoinTemporaryChannel (can't speak in it): leave and join it again our way
            if isReloadingUi and GetLFMChannelId() and LeaveChannelByName and not TTS.Net.channelRejoinedOnReload then
                TTS.Net.channelRejoinedOnReload = true
                HideChannelNotices()
                LeaveChannelByName(CurrentChannel())
                TTS:SafeAfter(REJOIN_GAP, JoinLFMChannel)
            else
                JoinLFMChannel()
                TTS.Net.PlaceChannel()
            end
        end)
        TTS.Net:StartBackgroundPings()
    elseif event == "CHAT_MSG_ADDON" then
        local prefix, message, channel, sender = ...
        if IsSecret(prefix) or IsSecret(message) or IsSecret(channel) or IsSecret(sender) then return end
        if prefix == PREFIX then
            local cleanSender = NormalizeName(Ambiguate(sender, "none"))
            -- Guild and party copies come back to us too. On Forever the sender can be
            -- "Firstname Surname" while UnitName is the first name alone
            if SameName(cleanSender, UnitName("player")) or SameName(cleanSender, MyName()) then return end
            TTS.Net:OnChannelMessage(message, cleanSender, channel)
        end
    end
end)

function TTS.Net:Send(target, msg)
    -- isSolo stays set after a solo game ends, so only a solo game in progress blocks sending
    local E = TTS.Engine
    if not target or target == "" or TTS:IsDummyName(target) or (E and E.inMatch and E.isSolo) then
        return
    end
    target = NormalizeName(target)
    -- Contact upkeep is background traffic; challenges and matches go first. It's never
    -- numbered (see SEQUENCED MATCH MESSAGES): it leaves after game messages sent later.
    local low = msg:match("^CONTACT_") and true or false
    -- A resend request goes unnumbered too, but with the game messages, and so do "are you
    -- still there?" and its answer (TTS.Net:SendPing)
    local unnumbered = low or msg:sub(1, #SEQ_RESEND_PREFIX) == SEQ_RESEND_PREFIX
        or msg:match("^ACTION:ALIVE%??:") ~= nil
    local seqArg   -- nil: sized for a number; false: unnumbered ("x and false or nil" is always nil)
    if unnumbered then seqArg = false end
    local envelope = WrapMessage(target, msg, seqArg)
    if #envelope > MAX_ADDON_MESSAGE_LENGTH then
        Print("Network message exceeds the 255-character limit and was not sent.")
        return false
    end
    if not unnumbered and envelope:sub(1, 2) == "S:" then
        self.sendSeq = (self.sendSeq or 0) + 1
        envelope = WrapMessage(target, msg, self.sendSeq)
        -- Kept in case it's lost on the way (SEQUENCED MATCH MESSAGES)
        self.sentLog = self.sentLog or {}
        self.sentLog[self.sendSeq] = envelope
        self.sentLog[self.sendSeq - SENT_LOG_SIZE] = nil
    end
    self:SendEnvelope(target, envelope, low)
    return true
end

-- One route per message: a whisper unless another route is set for this player and it can
-- still reach them
function TTS.Net:SendEnvelope(target, envelope, low, onSent)
    target = NormalizeName(target)
    local route = self.routes[target:lower()]
    if route and RouteAvailable(route, target) then
        SendDirect(envelope, route, route == "WHISPER" and target or nil, low, onSent)
    else
        SendDirect(envelope, "WHISPER", target, low, onSent)
    end
end

-- =========================================================================
-- FOR THE MATCHMAKING QUEUE (Systems\Queue.lua)
-- =========================================================================
-- An addressed message ("T:" envelope) with the game traffic. Unlike Send it also goes during
-- a solo game: the queue keeps searching then, and its replies (QBUSY, DECLINE, ...) must go.
function TTS.Net:SendQueue(target, msg)
    if not target or target == "" then return end
    target = NormalizeName(target)
    self:SendEnvelope(target, "T:" .. target .. ":" .. MyName() .. ":" .. msg, false)
end

-- A bare message (Q_HERE, Q_LEAVE) whispered to one player, with the background traffic
function TTS.Net:WhisperQueue(target, msg)
    SendDirect(msg, "WHISPER", target, "mid")
end

TTS.Net.NewMatchId = NewMatchId
TTS.Net.OpponentLines = OpponentLines
TTS.Net.SameName = SameName
TTS.Net.NormalizeName = NormalizeName
TTS.Net.DECK_PICK_TIMEOUT = DECK_PICK_TIMEOUT

-- Whether a challenge we sent is still waiting on an answer (the queue sends none meanwhile)
function TTS.Net:HasLiveInvite()
    local now = time()
    for _, invite in pairs(self.outgoingInvites) do
        if now - (invite.sentAt or 0) <= INVITE_EXPIRY then return true end
    end
    return false
end

-- Attack declarations are normally one atomic message, so the receiver never sees a
-- completion marker before a late attacker. Large lists are chunked and count-checked.
function TTS.Net:SendAttackers(target, attackers)
    if not target or target == "" then return false end
    local unique, seen = {}, {}
    for _, idx in ipairs(attackers or {}) do
        idx = tonumber(idx)
        if idx and idx > 0 and idx == math.floor(idx) and not seen[idx] then
            seen[idx] = true
            unique[#unique + 1] = idx
        end
    end
    local compact = "ACTION:ATTACKS:" .. table.concat(unique, ",")
    if #WrapMessage(NormalizeName(target), compact) <= MAX_ADDON_MESSAGE_LENGTH then
        return self:Send(target, compact)
    end

    self.attackDeclarationId = (self.attackDeclarationId or 0) + 1
    local declarationId = tostring(self.attackDeclarationId)
    local parts, current = {}, nil
    for _, idx in ipairs(unique) do
        local candidate = current and (current .. "," .. idx) or tostring(idx)
        local sequence = #parts + 1
        local probe = "ACTION:ATTACK_PART:" .. declarationId .. ":" .. sequence .. ":"
            .. #unique .. ":" .. candidate
        if #WrapMessage(NormalizeName(target), probe) > MAX_ADDON_MESSAGE_LENGTH and current then
            parts[#parts + 1] = current
            current = tostring(idx)
            sequence = #parts + 1
            probe = "ACTION:ATTACK_PART:" .. declarationId .. ":" .. sequence .. ":"
                .. #unique .. ":" .. current
        else
            current = candidate
        end
        if #WrapMessage(NormalizeName(target), probe) > MAX_ADDON_MESSAGE_LENGTH then
            Print("An attacker ID cannot fit in a network message; the attack list was not sent.")
            return false
        end
    end
    if current then parts[#parts + 1] = current end

    local messages = {}
    for sequence, ids in ipairs(parts) do
        messages[#messages + 1] = "ACTION:ATTACK_PART:" .. declarationId .. ":" .. sequence
            .. ":" .. #parts .. ":" .. ids
    end
    messages[#messages + 1] = "ACTION:ATTACKS_DONE:" .. declarationId .. ":" .. #parts
    self.lastAttackDeclaration = {
        id = declarationId,
        target = NormalizeName(target):lower(),
        messages = messages,
    }
    for _, message in ipairs(messages) do
        if not self:Send(target, message) then return false end
    end
    return true
end

function TTS.Net:ResendAttackDeclaration(target, declarationId)
    local declaration = self.lastAttackDeclaration
    if not declaration or declaration.id ~= declarationId
        or declaration.target ~= NormalizeName(target):lower() then
        return
    end
    for _, message in ipairs(declaration.messages) do
        self:Send(target, message)
    end
end

-- ACTION:FOILS:<card id,card id,...> - the cards in our deck that play foil (cosmetic),
-- in as many messages as it takes; each adds to the last. Nothing is sent without foils.
function TTS.Net:SendFoils(target, foils)
    local ids = {}
    for cardId in pairs(foils or {}) do ids[#ids + 1] = cardId end
    table.sort(ids)
    local current
    for _, cardId in ipairs(ids) do
        local candidate = current and (current .. "," .. cardId) or cardId
        if current and #WrapMessage(target, "ACTION:FOILS:" .. candidate) > MAX_ADDON_MESSAGE_LENGTH then
            self:Send(target, "ACTION:FOILS:" .. current)
            current = cardId
        else
            current = candidate
        end
    end
    if current then self:Send(target, "ACTION:FOILS:" .. current) end
end

local function NextProtocolId(net, key)
    net[key] = (net[key] or 0) + 1
    return tostring(net[key])
end

local function BuildChunkMessages(target, action, id, entries, separator)
    local chunks, current = {}, nil
    for _, entry in ipairs(entries) do
        local candidate = current and (current .. separator .. entry) or entry
        local sequence = #chunks + 1
        local probe = "ACTION:" .. action .. ":" .. id .. ":" .. sequence .. ":" .. #entries .. ":" .. candidate
        if #WrapMessage(target, probe) > MAX_ADDON_MESSAGE_LENGTH and current then
            chunks[#chunks + 1] = current
            current = entry
            sequence = #chunks + 1
            probe = "ACTION:" .. action .. ":" .. id .. ":" .. sequence .. ":" .. #entries .. ":" .. current
        else
            current = candidate
        end
        if #WrapMessage(target, probe) > MAX_ADDON_MESSAGE_LENGTH then
            Print("A combat message entry cannot fit in the network message limit.")
            return nil
        end
    end
    if current then chunks[#chunks + 1] = current end

    local messages = {}
    for sequence, payload in ipairs(chunks) do
        local message = "ACTION:" .. action .. ":" .. id .. ":" .. sequence .. ":" .. #chunks .. ":" .. payload
        if #WrapMessage(target, message) > MAX_ADDON_MESSAGE_LENGTH then
            Print("A combat message exceeds the network message limit.")
            return nil
        end
        messages[#messages + 1] = message
    end
    return messages, #chunks
end

local function CacheProtocolMessages(net, key, target, id, messages)
    net[key] = {
        id = id,
        target = NormalizeName(target):lower(),
        messages = messages,
    }
end

local function ResendProtocolMessages(net, key, target, id)
    local declaration = net[key]
    if not declaration or declaration.id ~= id or declaration.target ~= NormalizeName(target):lower() then
        return
    end
    for _, message in ipairs(declaration.messages) do
        net:Send(target, message)
    end
end

function TTS.Net:SendBlocks(target, blockPairs)
    if not target or target == "" then return false end
    local entries, seen = {}, {}
    for _, pair in ipairs(blockPairs or {}) do
        local blocker, attacker = tonumber(pair[1]), tonumber(pair[2])
        if blocker and attacker and blocker > 0 and attacker > 0
            and blocker == math.floor(blocker) and attacker == math.floor(attacker) then
            local entry = blocker .. "," .. attacker
            if not seen[entry] then
                seen[entry] = true
                entries[#entries + 1] = entry
            end
        end
    end
    local normalizedTarget = NormalizeName(target)
    local compact = "ACTION:BLOCKS:" .. table.concat(entries, ";")
    if #WrapMessage(normalizedTarget, compact) <= MAX_ADDON_MESSAGE_LENGTH then
        return self:Send(target, compact)
    end

    local id = NextProtocolId(self, "blockDeclarationId")
    local messages, total = BuildChunkMessages(normalizedTarget, "BLOCK_PART", id, entries, ";")
    if not messages then return false end
    messages[#messages + 1] = "ACTION:BLOCKS_DECLARED:" .. id .. ":" .. total
    CacheProtocolMessages(self, "lastBlockDeclaration", normalizedTarget, id, messages)
    for _, message in ipairs(messages) do
        if not self:Send(target, message) then return false end
    end
    return true
end

function TTS.Net:ResendBlockDeclaration(target, id)
    ResendProtocolMessages(self, "lastBlockDeclaration", target, id)
end

function TTS.Net:SendCombatResolution(target, damageOrder)
    if not target or target == "" then return false end
    local entries = {}
    for attacker, order in pairs(damageOrder or {}) do
        local atk = tonumber(attacker)
        if atk and atk > 0 and atk == math.floor(atk) and order and #order > 1 then
            local blockers = {}
            for _, blocker in ipairs(order) do
                local idx = tonumber(blocker)
                if idx and idx > 0 and idx == math.floor(idx) then
                    blockers[#blockers + 1] = tostring(idx)
                end
            end
            if #blockers > 1 then
                entries[#entries + 1] = atk .. "=" .. table.concat(blockers, ",")
            end
        end
    end
    if #entries == 0 then
        return self:Send(target, "ACTION:RESOLVE_COMBAT")
    end

    local normalizedTarget = NormalizeName(target)
    local compact = "ACTION:RESOLVE_COMBAT_DATA:" .. table.concat(entries, ";")
    if #WrapMessage(normalizedTarget, compact) <= MAX_ADDON_MESSAGE_LENGTH then
        return self:Send(target, compact)
    end

    local id = NextProtocolId(self, "damageDeclarationId")
    local messages, total = BuildChunkMessages(normalizedTarget, "DAMAGE_PART", id, entries, ";")
    if not messages then return false end
    messages[#messages + 1] = "ACTION:RESOLVE_COMBAT:" .. id .. ":" .. total
    CacheProtocolMessages(self, "lastDamageDeclaration", normalizedTarget, id, messages)
    for _, message in ipairs(messages) do
        if not self:Send(target, message) then return false end
    end
    return true
end

function TTS.Net:ResendDamageDeclaration(target, id)
    ResendProtocolMessages(self, "lastDamageDeclaration", target, id)
end

-- Older builds sent "INVITE" / "ACCEPT" with no version at all
local function VersionText(v)
    return (v and v ~= "") and v or "an older version"
end

-- Only the first two numbers (major.minor) must match; the patch number is ignored.
-- Falls back to an exact match if either version isn't in "x.y..." form.
local function VersionsCompatible(a, b)
    if not a or not b then return false end
    local aMaj, aMin = a:match("^(%d+)%.(%d+)")
    local bMaj, bMin = b:match("^(%d+)%.(%d+)")
    if not aMaj or not bMaj then return a == b end
    return tonumber(aMaj) == tonumber(bMaj) and tonumber(aMin) == tonumber(bMin)
end

TTS.Net.VersionsCompatible = VersionsCompatible   -- (the queue's too, Systems\Queue.lua)

local function ReportVersionMismatch(otherName, otherVersion)
    Print(L("net.versionMismatch", otherName, VersionText(otherVersion), TTS.VERSION))
end

-- Their hero card is our HEROOPP and ours is their HEROOPP (Hero.lua): every card id in an
-- incoming game action is swapped, so the rest of the engine sees ordinary cards
local HERO_SWAP = { HERO = "HEROOPP", HEROOPP = "HERO" }
local function SwapHeroIds(msg)
    return (msg:gsub("[^:,;]+", HERO_SWAP))
end

local ATTACK_PART_TIMEOUT = 5
local ATTACK_PART_MAX_RESENDS = 2

local function EnsureRemoteAttackState(E)
    local bs = E.blockingState
    if bs and not bs.isRemoteAttacking then return nil end
    if not bs then
        bs = {
            attackers = {},
            blocks = {},
            isRemoteAttacking = true,
            selectedBlocker = nil,
        }
        E.blockingState = bs
    end
    bs.attackers = bs.attackers or {}
    bs.attackerSet = bs.attackerSet or {}
    return bs
end

local function ApplyRemoteAttacker(E, sender, bs, idx)
    local perm = E.remoteState.field[idx]
    if not perm or bs.attackerSet[idx] then return end
    bs.attackerSet[idx] = true
    table.insert(bs.attackers, idx)
    local card = TTS.Cards[perm.id]
    if not E:HasKeyword(perm, true, "vigilance") then
        perm.tapped = true
    end
    perm.isAttacking = true
    E:Log(L("log.oppDeclaredAttacker", sender, card and TTS:CardName(card) or L("type.Creature")), "COMBAT")
    E:CallSound("QueueCreature", "aggro", perm.id, perm)
    E:RunMirrored(function() E:OnCreatureAttack(perm, true) end)
end

local function FinishRemoteAttacks(E, sender, bs, indices)
    if bs.attacksDone then return end
    for _, idx in ipairs(indices) do
        ApplyRemoteAttacker(E, sender, bs, idx)
    end
    bs.attacksDone = true
    E:SetPhase("COMBAT_BLOCK")
    E:Log(L("log.oppAttacksDone", sender), "COMBAT")
    E:RefreshUI()
    -- Our Trap, if one answers the attack: before we (or Auto-pass) decide on any block
    if not E:TriggerAttackTraps(false) then return end
    E:AutoPassBlocksSoon()
end

local function ParseAttackerIds(encoded, allowEmpty)
    if (not encoded or encoded == "") and allowEmpty then return {} end
    local indices, seen = {}, {}
    for value in (encoded or ""):gmatch("[^,]+") do
        local idx = tonumber(value)
        if not idx or idx <= 0 or idx ~= math.floor(idx) then return nil end
        if not seen[idx] then
            seen[idx] = true
            indices[#indices + 1] = idx
        end
    end
    return #indices > 0 and indices or nil
end

local function ArmAttackPartRecovery(E, sender, bs, transfer)
    if transfer.recoveryFailed then return end
    transfer.timerToken = (transfer.timerToken or 0) + 1
    local token = transfer.timerToken
    TTS:SafeAfter(ATTACK_PART_TIMEOUT, function()
        if not E.inMatch or E.blockingState ~= bs or bs.attackTransfer ~= transfer
            or bs.attacksDone or transfer.timerToken ~= token then
            return
        end
        if transfer.retries < ATTACK_PART_MAX_RESENDS then
            transfer.retries = transfer.retries + 1
            TTS.Net:Send(sender, "ACTION:ATTACKS_RESEND:" .. transfer.id)
            ArmAttackPartRecovery(E, sender, bs, transfer)
        else
            transfer.recoveryFailed = true
            E:Log("Attack declaration from " .. sender .. " is incomplete after resend attempts; blockers remain disabled.", "ERROR")
        end
    end)
end

local function GetAttackTransfer(E, id, total)
    local bs = EnsureRemoteAttackState(E)
    if not bs or bs.attacksDone or not id or id == "" or not total or total < 1
        or total ~= math.floor(total) or total > 10000 then
        return
    end
    local transfer = bs.attackTransfer
    if transfer and (transfer.id ~= id or transfer.total ~= total) then return end
    if not transfer then
        transfer = { id = id, total = total, parts = {}, received = 0, retries = 0 }
        bs.attackTransfer = transfer
    end
    return bs, transfer
end

local function ReceiveAttackPart(E, sender, id, sequence, total, encoded)
    local bs, transfer = GetAttackTransfer(E, id, total)
    if not bs or not sequence or sequence < 1 or sequence > total
        or sequence ~= math.floor(sequence) then
        return
    end
    local indices = ParseAttackerIds(encoded)
    if not indices then return end
    if not transfer.parts[sequence] then
        transfer.parts[sequence] = indices
        transfer.received = transfer.received + 1
    end
    if transfer.received == transfer.total then
        local all = {}
        for i = 1, transfer.total do
            local part = transfer.parts[i]
            if not part then return end
            for _, idx in ipairs(part) do all[#all + 1] = idx end
        end
        bs.attackTransfer = nil
        FinishRemoteAttacks(E, sender, bs, all)
        return
    end
    ArmAttackPartRecovery(E, sender, bs, transfer)
end

local function ReceiveSequencedAttackDone(E, sender, id, total)
    local bs, transfer = GetAttackTransfer(E, id, total)
    if not bs then return end
    if transfer.received == transfer.total then
        local all = {}
        for i = 1, transfer.total do
            local part = transfer.parts[i]
            if not part then return end
            for _, idx in ipairs(part) do all[#all + 1] = idx end
        end
        bs.attackTransfer = nil
        FinishRemoteAttacks(E, sender, bs, all)
    else
        ArmAttackPartRecovery(E, sender, bs, transfer)
    end
end

local function EnsureBlockState(E)
    local bs = E.blockingState
    if not bs or bs.isRemoteAttacking then return nil end
    bs.blocks = bs.blocks or {}
    return bs
end

local function ParseBlockPairs(encoded, allowEmpty)
    if (not encoded or encoded == "") and allowEmpty then return {} end
    local pairs, seen = {}, {}
    for value in (encoded or ""):gmatch("[^;]+") do
        local blockerText, attackerText = value:match("^(%d+),(%d+)$")
        local blocker, attacker = tonumber(blockerText), tonumber(attackerText)
        if not blocker or not attacker or blocker < 1 or attacker < 1 then return nil end
        local key = blocker .. ":" .. attacker
        if not seen[key] then
            seen[key] = true
            pairs[#pairs + 1] = { blocker, attacker }
        end
    end
    return #pairs > 0 and pairs or nil
end

local function ApplyRemoteBlock(E, sender, bs, pair)
    local blockerIdx, attackerIdx = pair[1], pair[2]
    local blocker = E.remoteState.field[blockerIdx]
    if not blocker or not E.localState.field[attackerIdx] then return false end
    bs.remoteBlockSet = bs.remoteBlockSet or {}
    local key = blockerIdx .. ":" .. attackerIdx
    if bs.remoteBlockSet[key] then return false end
    if E:BlockInTheWay(bs, attackerIdx, blockerIdx, true)
        or not E:AssignBlock(bs, blockerIdx, attackerIdx, blocker, true) then
        return false
    end
    bs.remoteBlockSet[key] = true
    local blockerCard = TTS.Cards[blocker.id]
    local attackerCard = E.localState.field[attackerIdx] and TTS.Cards[E.localState.field[attackerIdx].id]
    E:Log(L("log.oppAssignedBlock", sender,
        blockerCard and TTS:CardName(blockerCard) or L("type.Creature"),
        attackerCard and TTS:CardName(attackerCard) or L("type.Creature")), "COMBAT")
    return true
end

local function FinishRemoteBlocks(E, sender, bs, pairs)
    if bs.blocksDeclared then return end
    for _, pair in ipairs(pairs) do
        ApplyRemoteBlock(E, sender, bs, pair)
    end
    bs.blocksDeclared = true
    E:Log(L("log.oppBlockers", sender), "COMBAT")
    if E.endAfterCombat then
        E:ResolveAfterCombatSoon()
    else
        E:RefreshUI()
    end
end

local function ArmProtocolRecovery(E, sender, bs, transfer, requestAction, message)
    if transfer.recoveryFailed then return end
    transfer.timerToken = (transfer.timerToken or 0) + 1
    local token = transfer.timerToken
    TTS:SafeAfter(ATTACK_PART_TIMEOUT, function()
        if not E.inMatch or E.blockingState ~= bs or bs[transfer.key] ~= transfer
            or transfer.timerToken ~= token then
            return
        end
        if transfer.retries < ATTACK_PART_MAX_RESENDS then
            transfer.retries = transfer.retries + 1
            TTS.Net:Send(sender, "ACTION:" .. requestAction .. ":" .. transfer.id)
            ArmProtocolRecovery(E, sender, bs, transfer, requestAction, message)
        else
            transfer.recoveryFailed = true
            E:Log(message .. " from " .. sender .. " is incomplete after resend attempts.", "ERROR")
        end
    end)
end

local function ReceiveBlockPart(E, sender, id, sequence, total, encoded)
    local bs = EnsureBlockState(E)
    if not bs or bs.blocksDeclared or not id or id == "" or not sequence or not total
        or total < 1 or total > 10000 or total ~= math.floor(total)
        or sequence < 1 or sequence > total or sequence ~= math.floor(sequence) then
        return
    end
    local pairs = ParseBlockPairs(encoded)
    if not pairs then return end
    local transfer = bs.blockTransfer
    if transfer and (transfer.id ~= id or transfer.total ~= total) then return end
    if not transfer then
        transfer = { key = "blockTransfer", id = id, total = total, parts = {}, received = 0, retries = 0 }
        bs.blockTransfer = transfer
    end
    if not transfer.parts[sequence] then
        transfer.parts[sequence] = pairs
        transfer.received = transfer.received + 1
    end
    if transfer.received == transfer.total then
        local all = {}
        for i = 1, transfer.total do
            local part = transfer.parts[i]
            if not part then return end
            for _, pair in ipairs(part) do all[#all + 1] = pair end
        end
        bs.blockTransfer = nil
        FinishRemoteBlocks(E, sender, bs, all)
    else
        ArmProtocolRecovery(E, sender, bs, transfer, "BLOCKS_RESEND", "Block assignments")
    end
end

local function ReceiveBlockDeclaration(E, sender, id, total)
    local bs = EnsureBlockState(E)
    if not bs or bs.blocksDeclared or not id or id == "" or not total
        or total < 1 or total > 10000 or total ~= math.floor(total) then
        return
    end
    local transfer = bs.blockTransfer
    if transfer and (transfer.id ~= id or transfer.total ~= total) then return end
    if not transfer then
        transfer = { key = "blockTransfer", id = id, total = total, parts = {}, received = 0, retries = 0 }
        bs.blockTransfer = transfer
    end
    ArmProtocolRecovery(E, sender, bs, transfer, "BLOCKS_RESEND", "Block assignments")
end

local function ParseDamageOrders(encoded, allowEmpty)
    if (not encoded or encoded == "") and allowEmpty then return {} end
    local orders, seen = {}, {}
    for value in (encoded or ""):gmatch("[^;]+") do
        local attackerText, blockersText = value:match("^(%d+)=([%d,]+)$")
        local attacker = tonumber(attackerText)
        if not attacker or attacker < 1 or seen[attacker] then return nil end
        local blockers, blockerSeen = {}, {}
        for blockerText in blockersText:gmatch("[^,]+") do
            local blocker = tonumber(blockerText)
            if not blocker or blocker < 1 or blocker ~= math.floor(blocker) or blockerSeen[blocker] then return nil end
            blockerSeen[blocker] = true
            blockers[#blockers + 1] = blocker
        end
        if #blockers < 2 then return nil end
        seen[attacker] = true
        orders[attacker] = blockers
    end
    if not allowEmpty and not next(orders) then return nil end
    return orders
end

local function ApplyDamageOrders(bs, orders)
    bs.damageOrder = bs.damageOrder or {}
    for attacker, order in pairs(orders) do
        bs.damageOrder[attacker] = order
    end
end

-- The opponent ended their turn: ours begins
local function RunRemoteEndTurn(E, sender)
    E:Log(L("log.oppEndedTurn", sender), "SYSTEM")
    E:OnRemoteEndTurn()
end

local function ResolveRemoteCombat(E, bs)
    if E.blockingState ~= bs or bs.remoteResolutionDone then return end
    bs.remoteResolutionDone = true
    E:ResolveCombatDamage()
    -- An END_TURN that overtook this resolution was held until now (see END_TURN below)
    if bs.heldEndTurn and E.inMatch then RunRemoteEndTurn(E, bs.heldEndTurn) end
end

-- Seconds an END_TURN waits for the combat resolution it overtook before combat is resolved
-- with what we have (the resolution itself asked for resends meanwhile, if chunked)
local HELD_END_TURN_TIMEOUT = 8

-- The attacker can't end their turn with combat unresolved (E:EndTurn), so an END_TURN
-- while their attack is still open here means it arrived ahead of the RESOLVE_COMBAT sent
-- just before it. Starting our turn now would drop that combat (OnRemoteEndTurn clears it)
-- and the boards would differ, so the END_TURN waits for it. Returns true if held.
local function HoldEndTurnForCombat(E, sender)
    local bs = E.blockingState
    if not (bs and bs.isRemoteAttacking and not bs.remoteResolutionDone) then return false end
    bs.heldEndTurn = sender
    TTS:SafeAfter(HELD_END_TURN_TIMEOUT, function()
        if E.inMatch and E.blockingState == bs and not bs.remoteResolutionDone then
            E:Log("Combat resolution from " .. sender .. " never arrived; resolving combat as declared.", "ERROR")
            ResolveRemoteCombat(E, bs)
        end
    end)
    return true
end

local function ReceiveDamagePart(E, sender, id, sequence, total, encoded)
    local bs = E.blockingState
    if not bs or not bs.isRemoteAttacking or bs.remoteResolutionDone or not id or id == ""
        or not sequence or not total or total < 1 or total > 10000 or total ~= math.floor(total)
        or sequence < 1 or sequence > total or sequence ~= math.floor(sequence) then
        return
    end
    local orders = ParseDamageOrders(encoded)
    if not orders then return end
    local transfer = bs.damageTransfer
    if transfer and (transfer.id ~= id or transfer.total ~= total) then return end
    if not transfer then
        transfer = { key = "damageTransfer", id = id, total = total, parts = {}, received = 0, retries = 0 }
        bs.damageTransfer = transfer
    end
    if not transfer.parts[sequence] then
        transfer.parts[sequence] = orders
        transfer.received = transfer.received + 1
    end
    if transfer.received == transfer.total then
        local all = {}
        for i = 1, transfer.total do
            local part = transfer.parts[i]
            if not part then return end
            for attacker, order in pairs(part) do
                all[attacker] = order
            end
        end
        bs.damageTransfer = nil
        ApplyDamageOrders(bs, all)
        ResolveRemoteCombat(E, bs)
    else
        ArmProtocolRecovery(E, sender, bs, transfer, "DAMAGE_RESEND", "Damage orders")
    end
end

local function ReceiveDamageDeclaration(E, sender, id, total)
    local bs = E.blockingState
    if not bs or not bs.isRemoteAttacking or bs.remoteResolutionDone or not id or id == ""
        or not total or total < 1 or total > 10000 or total ~= math.floor(total) then
        return
    end
    local transfer = bs.damageTransfer
    if transfer and (transfer.id ~= id or transfer.total ~= total) then return end
    if not transfer then
        transfer = { key = "damageTransfer", id = id, total = total, parts = {}, received = 0, retries = 0 }
        bs.damageTransfer = transfer
    end
    ArmProtocolRecovery(E, sender, bs, transfer, "DAMAGE_RESEND", "Damage orders")
end

-- Closes the "accepted your challenge" popup if it is for this player (without sending a
-- cancel: they are the one who left). True if it was open.
function TTS.Net:CloseAcceptedPopup(name)
    if not (self.acceptedBy and name and self.acceptedBy:lower() == name:lower()) then return false end
    self.acceptedBy = nil
    TTS.Dialog:HidePopup("TTS_CHALLENGE_ACCEPTED")
    TTS.Dialog:HidePopup("TTS_QUEUE_ACCEPTED")   -- (the queue's, Systems\Queue.lua)
    return true
end

-- A challenge we accepted (the challenge popup, or the queue's Match found popup): pick a
-- deck, then ACCEPT. The ACCEPT goes once the deck is picked, so the challenger (who goes
-- first) can't start before we're ready. timeout: seconds the deck picker gives.
function TTS.Net:BeginAcceptedChallenge(sender, theirVersion, theirMatchId, theirScore, theirPvP, timeout)
    TTS.DeckPicker:Open({
        opponent = sender,
        timeout = timeout,
        onPick = function()
            if TTS.Engine and TTS.Engine.inMatch then
                TTS.Net:Send(sender, "DECLINE:IN_MATCH")
                return
            end
            TTS.Net:Send(sender, "ACCEPT:" .. TTS.VERSION .. ":" .. theirMatchId .. ":" .. MyScore() .. ":" .. MyPvP())
            TTS.Net.matchId = theirMatchId
            TTS.Net:BeginMatchSequence(theirVersion)
            TTS.Net:AddContact(sender)
            TTS.Engine:StartMatch(sender, false, false)
            TTS.Engine.opponentScore = theirScore
            TTS.Engine.opponentPvP = theirPvP
            TTS.Engine.remoteState.handCount = 7
            -- They choose their deck only now: shown until their first message (ACTION below)
            TTS.Engine.awaitingDeckPick = true
            TTS.Engine:Log(L("log.waitDeckPick", sender), "SYSTEM")
            TTS.Engine:RefreshUI()
        end,
        onCancel = function()
            TTS.Net:Send(sender, "DECLINE:REFUSED")
        end,
    })
end

function TTS.Net:OnReceive(msg, sender)
    sender = NormalizeName(sender)
    if msg:sub(1, 7) == "ACTION:" then msg = SwapHeroIds(msg) end
    local parts = { strsplit(":", msg) }
    local cmd = parts[1]

    if cmd:sub(1, 5) == "SPEC_" then
        if TTS.Spectate then TTS.Spectate:OnMessage(cmd, msg, parts, sender) end
        return
    end

    -- The matchmaking queue (Systems\Queue.lua)
    if cmd == "Q_HERE" or cmd == "Q_LEAVE" or cmd == "QINVITE" or cmd == "QACK"
        or cmd == "QBUSY" or cmd == "QREADY" then
        if TTS.Queue then TTS.Queue:OnMessage(cmd, msg, parts, sender) end
        return
    end

    -- =====================================================================
    -- WAITING ROOM / LFM HANDLERS
    -- =====================================================================
    if cmd == "LFM_QUEUED" or cmd == "LFM_ANNOUNCE" then
        -- LFM_QUEUED:<score>:<rating>:<wins>:<losses>:<name>. 0.14 and earlier send
        -- LFM_ANNOUNCE:<name> instead; they can't play this build, but are still listed so a
        -- challenge reports the version mismatch rather than the two players never seeing each other.
        local score, pName, pvp
        if cmd == "LFM_QUEUED" then
            local r, w, l
            score, r, w, l, pName = msg:match("^LFM_QUEUED:(%d+):(%d+):(%d+):(%d+):(.+)$")
            pvp = TTS.PvP.Parse(r, w, l)
        else
            pName = msg:match("^LFM_ANNOUNCE:(.+)$")
        end
        if not pName then return end
        pName = NormalizeName(pName)
        TTS.Net:AddContact(pName, true)
        local s = ContactState(pName:lower())
        s.lastReached = time()
        s.lastPresence = s.lastReached
        s.queued = true
        s.pvp = pvp or s.pvp
        if score and TTS.Leaderboard then TTS.Leaderboard:Heard(pName, tonumber(score)) end
        if TTS.WaitingRoom then
            TTS.WaitingRoom.players[pName] = time()
            if score then TTS.WaitingRoom.scores[pName:lower()] = tonumber(score) end
            if pvp then TTS.WaitingRoom.pvp[pName:lower()] = pvp end
            if TTS.WaitingRoom.frame and TTS.WaitingRoom.frame:IsShown() then
                TTS.WaitingRoom:UpdateUI()
            end
        end
        return

    elseif cmd == "LFM_LEAVE" then
        local pName = msg:match("^LFM_LEAVE:(.+)$") or parts[2] or sender
        pName = NormalizeName(pName)
        -- Still online, just not waiting: they move to the online list
        if type(ContactDB()[pName:lower()]) == "table" then
            local s = ContactState(pName:lower())
            s.lastReached = time()
            s.queued = false
        end
        if TTS.WaitingRoom then
            TTS.WaitingRoom.players[pName] = nil
            if TTS.WaitingRoom.frame and TTS.WaitingRoom.frame:IsShown() then
                TTS.WaitingRoom:UpdateUI()
            end
        end
        return

    elseif cmd == "LFM_CENSUS" then
        OnCensus(msg, sender)
        return

    elseif cmd == "LFM_HERE" then
        OnHere(msg, sender)
        return

    elseif cmd == "LFM_QUERY" then
        -- The asker has their waiting room open (or just rejoined the channel)
        local queued, score, r, w, l, name = msg:match("^LFM_QUERY:(%d):(%d+):(%d+):(%d+):(%d+):(.+)$")
        if name then NotePresence(name, queued == "1", tonumber(score), TTS.PvP.Parse(r, w, l), true) end
        -- One query can arrive by channel, party and guild at once: answer it once
        if GetTime() - (self.lastQueryAnswer or -10) < 3 then return end
        self.lastQueryAnswer = GetTime()
        if TTS.WaitingRoom and TTS.WaitingRoom.isQueued then
            if TTS.WaitingRoom.BroadcastPresence then
                TTS.WaitingRoom:BroadcastPresence()
            end
        end
        return

    elseif cmd == "CONTACT_PING" or cmd == "CONTACT_PONG" then
        -- Arrives by whisper, so OnChannelMessage has already routed replies to them that way
        local key = sender:lower()
        TTS.Net:AddContact(sender)
        -- Either way they are online right now: remember it for the waiting room's online list
        local s = ContactState(key)
        s.lastReached = time()
        s.offlineUntil = nil
        s.queued = (parts[2] == "1")
        s.score = tonumber(parts[3]) or s.score
        if tonumber(parts[3]) and TTS.Leaderboard then TTS.Leaderboard:Heard(sender, tonumber(parts[3]), parts[7]) end
        local pvp = TTS.PvP.Parse(parts[4], parts[5], parts[6])
        s.pvp = pvp or s.pvp
        if cmd == "CONTACT_PONG" then
            pendingPings[key] = nil
        else
            TTS.Net:Send(sender, "CONTACT_PONG:" .. MyPingFields())
            -- A contact's waiting room checks on us: if we're in a game, it goes on their list
            if TTS.Spectate then TTS.Spectate:OnHello(sender) end
        end
        if parts[2] == "1" then
            NoteContactWaiting(sender, tonumber(parts[3]), pvp)
        elseif TTS.WaitingRoom then
            -- Not queued any more (e.g. a game started, which sends no leave line)
            for pName in pairs(TTS.WaitingRoom.players) do
                if SameName(pName, sender) then TTS.WaitingRoom.players[pName] = nil end
            end
            if TTS.WaitingRoom.frame and TTS.WaitingRoom.frame:IsShown() then TTS.WaitingRoom:UpdateUI() end
        end
        return

    elseif cmd == "CONTACT_LIST" then
        local key = sender:lower()
        local s = ContactState(key)
        -- Asked for ours: answer once (AddContact below must not start a second swap)
        local reply = parts[2] == "1" and (time() - (s.lastSwap or 0)) >= CONTACT_SWAP_COOLDOWN
        if parts[2] == "1" then s.lastSwap = time() end
        TTS.Net:AddContact(sender)
        MergeSharedContacts(msg:match("^CONTACT_LIST:%d:(.*)$"))
        if reply then SendContactList(sender, false) end
        return

    elseif cmd == "CONTACT_BOARD" then
        -- The collection leaderboard (LEADERBOARD SWAPS)
        TTS.Net:OnBoard(msg, sender)
        return
    end

    -- =====================================================================
    -- DIRECT GAME MATCH HANDLERS
    -- =====================================================================
    if cmd == "INVITE" then
        -- Always acknowledge so the challenger knows the addon is installed
        TTS.Net:Send(sender, "INVITE_ACK")

        local theirVersion = parts[2]
        local theirMatchId = parts[3]
        local theirScore = tonumber(parts[4])
        local theirPvP = TTS.PvP.Parse(parts[5], parts[6], parts[7])
        if not VersionsCompatible(theirVersion, TTS.VERSION) then
            TTS.Net:Send(sender, "DECLINE:VERSION:" .. TTS.VERSION)
            ReportVersionMismatch(sender, theirVersion)
            return
        end

        if TTS.Engine and TTS.Engine.inMatch then
            TTS.Net:Send(sender, "DECLINE:IN_MATCH")
            Print(L("net.autoDeclineMatch", sender))
            return
        end

        -- Queued players can have the Deckbuilder open (accepting closes it); anyone else is busy in it
        local queued = TTS.WaitingRoom and TTS.WaitingRoom.isQueued
        if not queued and TTS.DeckBuilderFrame and TTS.DeckBuilderFrame:IsShown() then
            TTS.Net:Send(sender, "DECLINE:DECKBUILDER_OPEN")
            Print(L("net.autoDeclineDeckbuilder", sender))
            return
        end

        -- Only one challenge at a time, from the popup until the deck is picked;
        -- a second challenger is told we're busy
        local picker = TTS.DeckPicker
        -- Already accepted and picking a deck for a game with them
        if picker and picker:IsPendingWith(sender) then return end
        if (TTS.Net.incomingChallenge and not SameName(TTS.Net.incomingChallenge, sender))
            or TTS.Net.acceptedBy
            or (TTS.Queue and TTS.Queue.outgoing)   -- a queue challenge of ours is out
            or (picker and picker:IsPending() and not picker:IsPendingWith(sender)) then
            TTS.Net:Send(sender, "DECLINE:BUSY")
            Print(L("net.autoDeclineBusy", sender))
            return
        end
        TTS.Net.incomingChallenge = sender
        local receivedAt = time()

        -- (The addon's own dialog: UI\Dialog.lua,
        -- where Accept is a secure macro button that sends the emote itself)
        TTS.Dialog:Register("TTS_CHALLENGE", {
            text = L("net.challenged", sender) .. "\n\n" .. OpponentLines(theirScore, theirPvP),
            button1 = ACCEPT or "Accept",
            button2 = DECLINE or "Decline",
            emote = function()
                if (TTS.Engine and TTS.Engine.inMatch) or (TTS.Engine and not TTS.Engine:HasPlayableDeck()) then return nil end
                return L("emote.started", sender)
            end,
            emoteKind = "matchStart",
            OnAccept = function(self)
                if TTS.Engine and TTS.Engine.inMatch then
                    TTS.Net:Send(sender, "DECLINE:IN_MATCH")
                    Print(L("net.acceptInMatch"))
                    return
                end
                if TTS.Engine and not TTS.Engine:HasPlayableDeck() then
                    TTS.Net:Send(sender, "DECLINE:NO_DECK")
                    Print(L("net.acceptDeckSize"))
                    return
                end
                -- Pick a deck, then accept (BeginAcceptedChallenge).
                -- Announce the game from this native popup's button (blocked from the deck picker's)
                TTS.Dialog:SendEmote(L("emote.started", sender), self, "matchStart")
                local timeLeft = receivedAt + INVITE_EXPIRY - DECK_PICK_MARGIN - time()
                TTS.Net:BeginAcceptedChallenge(sender, theirVersion, theirMatchId, theirScore, theirPvP,
                    math.max(5, math.min(DECK_PICK_TIMEOUT, timeLeft)))
            end,
            OnCancel = function()
                TTS.Net:Send(sender, "DECLINE:REFUSED")
            end,
            OnHide = function()
                if SameName(TTS.Net.incomingChallenge, sender) then
                    TTS.Net.incomingChallenge = nil
                end
            end,
            timeout = CHALLENGE_POPUP_TIMEOUT,
            whileDead = true,
            hideOnEscape = true,
        })
        TTS.Dialog:Popup("TTS_CHALLENGE")

    elseif cmd == "INVITE_ACK" then
        TTS.Net.pendingInvites[sender:lower()] = nil
        Print(L("net.hasAddon", sender))

    elseif cmd == "ACCEPT" then
        local key = sender:lower()
        local invite = TTS.Net.outgoingInvites[key]
        TTS.Net.pendingInvites[key] = nil
        TTS.Net.outgoingInvites[key] = nil

        -- (These cancels go as the queue's do, so they still go during a solo game, which the
        -- queue keeps searching through: Send holds everything back then)
        -- Ignore accepts for challenges we never sent (or that have expired)
        if not invite or (time() - invite.sentAt) > INVITE_EXPIRY then
            TTS.Net:SendQueue(sender, "CANCEL:NOT_INVITED")
            return
        end

        local theirVersion = parts[2]
        if not VersionsCompatible(theirVersion, TTS.VERSION) then
            TTS.Net:SendQueue(sender, "CANCEL:VERSION:" .. TTS.VERSION)
            if not invite.queue then ReportVersionMismatch(sender, theirVersion) end
            return
        end

        -- The accept must echo the match id we generated for this challenge
        if parts[3] ~= invite.matchId then
            TTS.Net:SendQueue(sender, "CANCEL:NOT_INVITED")
            return
        end

        -- A queue game can be accepted from a solo game, which its popup offers to abandon
        local E = TTS.Engine
        local soloOk = invite.queue and E and E.inMatch and E.isSolo and not E.viewing
        if (E and E.inMatch and not soloOk) or TTS.Net.acceptedBy
            or (TTS.DeckPicker and TTS.DeckPicker:IsPending()) then
            TTS.Net:SendQueue(sender, "CANCEL:IN_MATCH")
            Print(L("net.acceptedInMatch", sender))
            if invite.queue and TTS.Queue then TTS.Queue:OnOutgoingEnded(sender) end
            return
        end
        if E and not E:HasPlayableDeck() then
            TTS.Net:SendQueue(sender, "CANCEL:NO_DECK")
            Print(L("net.acceptedDeckSize"))
            if invite.queue and TTS.Queue then TTS.Queue:OnOutgoingEnded(sender) end
            return
        end

        if not invite.queue then Print(L("net.accepted", sender)) end
        TTS.Net:AddContact(sender)
        local theirScore = tonumber(parts[4])
        local theirPvP = TTS.PvP.Parse(parts[5], parts[6], parts[7])
        -- They have started already and wait for our first turn while we pick a deck.
        -- The match id lets their messages in meanwhile (a concede, see ACTION below).
        TTS.Net.matchId = invite.matchId
        TTS.Net:BeginMatchSequence(theirVersion)
        -- A popup first: the game's emote is only allowed from a native popup's button
        -- (the client blocks it from the deck picker's), as the match result's is
        TTS.Net.acceptedBy = sender
        TTS.Net.earlyHero = nil
        TTS.Net.earlyFoils = nil
        local acceptedAt = GetTime()
        -- No way back from here: unclicked, the popup times out into the deck picker
        -- (without the emote), which plays the selected deck when its own time runs out
        local function OpenPicker()
            TTS.Net.acceptedBy = nil
            TTS.DeckPicker:Open({
                opponent = sender,
                timeout = math.max(5, DECK_PICK_TIMEOUT - (GetTime() - acceptedAt)),
                onPick = function()
                    if not TTS.Engine then return end
                    TTS.Engine:StartMatch(sender, true, false)
                    TTS.Engine.opponentScore = theirScore
                    TTS.Engine.opponentPvP = theirPvP
                    TTS.Engine.remoteState.handCount = 7
                    -- Their hero arrived while we were choosing (StartMatch put a stand-in up)
                    local early = TTS.Net.earlyHero
                    TTS.Net.earlyHero = nil
                    if early and SameName(early.name, sender) and TTS.Hero then
                        local p = early.parts
                        TTS.Hero:SetOpponent(sender, p[3], p[4], p[5], p[6], p[7])
                    end
                    local foils = TTS.Net.earlyFoils
                    TTS.Net.earlyFoils = nil
                    if foils and SameName(foils.name, sender) then
                        for _, list in ipairs(foils.lists) do TTS.Engine:AddRemoteFoils(list) end
                    end
                    TTS.Engine:RefreshUI()
                end,
                -- No playable deck when the time ran out. Their game has started:
                -- a CANCEL from their opponent ends it ("setup cancelled")
                onCancel = function()
                    TTS.Net:Send(sender, "CANCEL:REFUSED")
                end,
            })
        end
        -- A queue game: its own popup, with a way out (the player may be away from the keyboard)
        if invite.queue and TTS.Queue then
            TTS.Queue:ShowAccepted(sender, OpenPicker, theirScore, theirPvP, DECK_PICK_TIMEOUT / 2)
            return
        end
        -- (The addon's own dialog: UI\Dialog.lua,
        -- where its button is a secure macro button that sends the emote itself)
        TTS.Dialog:Register("TTS_CHALLENGE_ACCEPTED", {
            text = L("net.acceptedPopup", sender) .. "\n\n" .. OpponentLines(theirScore, theirPvP),
            button1 = L("net.chooseDeck"),
            emote = function() return L("emote.started", sender) end,
            emoteKind = "matchStart",
            OnAccept = function(self)
                TTS.Dialog:SendEmote(L("emote.started", sender), self, "matchStart")
                OpenPicker()
            end,
            -- The timeout (there is no Cancel button, and Escape doesn't close it)
            OnCancel = function()
                if TTS.Net.acceptedBy then OpenPicker() end
            end,
            timeout = DECK_PICK_TIMEOUT / 2,
            whileDead = true,
            hideOnEscape = false,
        })
        TTS.Dialog:Popup("TTS_CHALLENGE_ACCEPTED")

    elseif cmd == "DECLINE" or cmd == "CANCEL" then
        local key = sender:lower()
        local invite = TTS.Net.outgoingInvites[key]
        local wasInvited = invite ~= nil
        TTS.Net.pendingInvites[key] = nil
        TTS.Net.outgoingInvites[key] = nil

        local reason = parts[2] or "Declined"
        -- Our queue challenge turned down: the queue moves on, without a word in chat
        if invite and invite.queue and cmd == "DECLINE" and TTS.Queue then
            TTS.Queue:OnDeclined(sender, reason)
            return
        end
        -- Gone while we were still picking a deck for the game with them
        if TTS.Net:CloseAcceptedPopup(sender) then
            wasInvited = true
        elseif TTS.DeckPicker and TTS.DeckPicker:IsPendingWith(sender) then
            TTS.DeckPicker:Abort()
            wasInvited = true
        end
        if cmd == "CANCEL" and IsMatchOpponent(sender) then
            TTS.Engine:EndMatch("cancelled", L("end.setupCancelled"))
            -- A queue game called off before it began: back into the queue
            if TTS.Queue then TTS.Queue:OnGameCancelled(sender) end
        elseif not wasInvited and cmd == "DECLINE" then
            -- Not a reply to anything we sent
            return
        end

        if reason == "VERSION" then
            ReportVersionMismatch(sender, parts[3])
        else
            Print(L("net.declined", sender, TTS.Locale:Data("decline." .. reason, reason)))
        end

    elseif cmd == "ACTION" then
        local actionType = parts[2]
        local E = TTS.Engine
        if not E then return end

        -- They left while we were picking a deck (they started as soon as they accepted)
        if actionType == "CONCEDE" and (TTS.Net:CloseAcceptedPopup(sender)
            or (TTS.DeckPicker and TTS.DeckPicker:IsPendingWith(sender))) then
            TTS.DeckPicker:Abort()
            Print(L("picker.opponentLeft", sender))
            return
        end

        -- They send their hero as their game starts, while we're still choosing a deck:
        -- kept until ours starts (the ACCEPT handler applies it)
        if actionType == "HEROINFO" and (SameName(TTS.Net.acceptedBy, sender)
            or (TTS.DeckPicker and TTS.DeckPicker:IsPendingWith(sender))) then
            TTS.Net.earlyHero = { name = sender, parts = parts }
            return
        end
        -- Their foils follow the hero: kept the same way
        if actionType == "FOILS" and (SameName(TTS.Net.acceptedBy, sender)
            or (TTS.DeckPicker and TTS.DeckPicker:IsPendingWith(sender))) then
            if not (TTS.Net.earlyFoils and SameName(TTS.Net.earlyFoils.name, sender)) then
                TTS.Net.earlyFoils = { name = sender, lists = {} }
            end
            table.insert(TTS.Net.earlyFoils.lists, parts[3])
            return
        end
        -- SEQ_RESEND:<first>:<last>: our numbered messages they never got (SEQUENCED MATCH
        -- MESSAGES). Answered after our game has ended too: the winning blow can be the one
        -- lost, and they'd wait for it for good. Its envelope carried this game's id, so it
        -- is from this game's opponent (OnChannelMessage).
        if actionType == "SEQ_RESEND" then
            if not E.isSolo and SameName(E.opponent, sender) then
                TTS.Net:ResendSequenced(sender, tonumber(parts[3]), tonumber(parts[4]))
            end
            return
        end
        -- "Are you still there?" after our game has ended: they're still in it, so the end of
        -- it never reached them, and with nothing sent after it they can't see the gap. Our
        -- last messages go again (any they did get are dropped there as repeats).
        if actionType == "ALIVE?" and not E.inMatch and not E.isSolo and SameName(E.opponent, sender) then
            local last = TTS.Net.sendSeq or 0
            TTS.Net:ResendSequenced(sender, math.max(1, last - SEQ_RESEND_BATCH + 1), last)
            return
        end

        -- Only the current opponent can change the board
        if not IsMatchOpponent(sender) then return end
        -- Heard from them: a concede now isn't a disconnect (PvPRecord.lua, QUIET_SECONDS)
        E.opponentHeardAt = GetTime()

        -- Their first message (HEROINFO) means they have chosen their deck
        if E.awaitingDeckPick then
            E.awaitingDeckPick = nil
            E:RefreshUI()
        end

        if actionType == "HEROINFO" then
            -- HEROINFO:<level>:<class>:<race id>:<sex>:<item ids>, sent as the match starts
            if TTS.Hero then TTS.Hero:SetOpponent(sender, parts[3], parts[4], parts[5], parts[6], parts[7]) end

        elseif actionType == "FOILS" then
            -- FOILS:<card ids>, sent as the match starts (E:StartMatch)
            E:AddRemoteFoils(parts[3])

        elseif actionType == "CONCEDE" then
            E:WinMatch(L("end.oppConceded", sender))

        elseif actionType == "ALIVE?" then
            -- ALIVE?[:<their last numbered message>]: they haven't heard from us for a while
            -- (PvPRecord.lua): we're still here. The number shows us any of theirs we missed.
            TTS.Net:NoteTheirLastSeq(parts[3])
            TTS.Net:SendPing(sender, "ALIVE")

        elseif actionType == "RESUMED" then
            -- They reloaded and picked the game up again (Core\Resume.lua): just said in the log;
            -- their ALIVE? that follows catches either side up on anything missed
            E:Log(L("resume.oppBack", sender), "SYSTEM")

        elseif actionType == "ALIVE" then
            -- ALIVE[:<their last numbered message>]: our "are you still there?" answered.
            -- Hearing it (above) is most of what it's for; the number shows any we missed.
            TTS.Net:NoteTheirLastSeq(parts[3])

        elseif actionType == "LEFT" then
            -- They reloaded or logged out mid-game and took the loss at login (PvPRecord.lua).
            -- Sent unnumbered, so it carries the game's id: an older game's doesn't count.
            if E.inMatch and not E.isSolo and parts[3] and parts[3] == tostring(TTS.Net.matchId) then
                E:WinMatch(L("end.oppLeft", sender))
            end

        elseif actionType == "CLAIMED" then
            -- They thought we'd gone and claimed the game (PvPRecord.lua)
            if E.inMatch and not E.isSolo and parts[3] == tostring(TTS.Net.matchId) then
                E:EndMatch("lost", L("end.oppClaimed", sender))
            end

        elseif actionType == "DEFEATED" then
            E:WinMatch(L("end.oppWasDefeated", sender))

        elseif actionType == "DRAW" then
            E.remoteState.handCount = (E.remoteState.handCount or 0) + 1
            E:Log(L("log.oppDrew", sender), "ACTION")
            E:RefreshUI()

        elseif actionType == "MULLIGAN" then
            -- Their hand went back into their deck for a new one: both counts are unchanged
            E:Log(L("log.oppMulligan", sender), "ACTION")
            E:RefreshUI()

        elseif actionType == "DISCARD" then
            E.remoteState.handCount = math.max(0, (E.remoteState.handCount or 0) - 1)
            local cardId = parts[3]
            if cardId then table.insert(E.remoteState.graveyard, cardId) end
            E:Log(L("log.oppDiscardedCard", sender), "ACTION")
            E:RefreshUI()

        elseif actionType == "RAISE" then
            -- They picked a creature card to return (SPELL_GLOBAL_OPS.raise): MINE = from
            -- their graveyard, THEIRS = from ours. Our copy of the effect waited for this.
            local side, cardId, sourceId = parts[3], parts[4], parts[5]
            local gy = (side == "THEIRS") and E.localState.graveyard or E.remoteState.graveyard
            local idx
            for i = #gy, 1, -1 do
                if gy[i] == cardId then idx = i; break end
            end
            if idx and TTS.Cards[cardId] then
                table.remove(gy, idx)
                local cap = E:ReopenLastEffect(sourceId)
                E:Log(L("log.reanimatedOpp", sourceId and TTS.Cards[sourceId] and TTS:CardName(sourceId) or sender,
                    TTS:CardName(cardId), sender), "ACTION")
                E:RunMirrored(function() E:PutCreatureOntoBattlefield(cardId, true) end)
                E:CheckStateBasedActions()
                E:EndEffectCapture(cap)
                E:RefreshUI()
            end

        elseif actionType == "CHAINPULL" then
            -- Their Chain Pull searched their deck (E:ChainPull): CHAINPULL:<cardId or NONE>:<source>
            local cardId = parts[3] ~= "NONE" and parts[3] or nil
            E:OnRemoteChainPull(cardId, parts[4])

        elseif actionType == "PLAY_LAND" then
            local cardId = parts[3]
            local card = TTS.Cards[cardId]
            E:OnRemotePlay()   -- saves the board first, in case they ask to undo this card
            E:NoteCardPlayed(cardId, true)
            E.remoteState.handCount = math.max(0, (E.remoteState.handCount or 0) - 1)
            -- Optional: the field index of the prayer it returned to their hand (card.bouncesPrayer)
            local bounceIdx = tonumber(parts[4])
            local bounced = bounceIdx and E.remoteState.field[bounceIdx]
            if bounced then
                table.remove(E.remoteState.field, bounceIdx)
                E.remoteState.handCount = E.remoteState.handCount + 1
            end
            table.insert(E.remoteState.field, {
                id = cardId,
                tapped = card and card.entersTapped and true or false,
                damage = 0,
                tempPower = 0,
                tempToughness = 0,
                uid = time() + #E.remoteState.field
            })
            E:Log(L("log.oppPlayedPrayer", sender, card and TTS:CardName(card) or cardId), "ACTION")
            if bounced then E:Log(L("log.oppBouncedPrayer", sender, TTS:CardName(bounced.id)), "ACTION") end
            E:CallDisplay("PlayNonCreatureCardSound")
            E:OnPrayerArrive(card, true)   -- (mirrored: E:ResolveEffect runs it as their play)
            E:RefreshUI()

        elseif actionType == "PLAY_PERM" then
            local cardId = parts[3]
            local card = TTS.Cards[cardId]
            E:OnRemotePlay()
            E:NoteCardPlayed(cardId, true)
            E.remoteState.handCount = math.max(0, (E.remoteState.handCount or 0) - 1)
            E:Log(L("log.oppCast", sender, card and TTS:CardTypeName(card) or L("type.Permanent"), card and TTS:CardName(card) or cardId), "ACTION")
            -- Optional Arrival target, as for CAST_SPELL: PLAYER|CREATURE, MINE|THEIRS from
            -- the caster's side, field index
            local tgt
            local kind, side, idx = parts[4], parts[5], tonumber(parts[6])
            if kind == "PLAYER" or kind == "CREATURE" then
                local onOurSide = (side == "THEIRS")
                tgt = { kind = kind, isRemote = not onOurSide }
                if kind == "CREATURE" then
                    tgt.perm = idx and (onOurSide and E.localState.field or E.remoteState.field)[idx]
                    if not tgt.perm then tgt = nil end
                end
            end
            -- Their client runs its enter trigger too; we mirror it so both boards match
            E:RunMirrored(function() E:PutCreatureOntoBattlefield(cardId, true, { tgt = tgt }) end)
            E:RefreshUI()

        elseif actionType == "PLAY_SETTLEMENT" then
            -- PLAY_SETTLEMENT:<cardId>: their new Settlement replaces their old one (CardLogic.lua)
            local cardId = parts[3]
            local card = TTS.Cards[cardId]
            if card and card.type == "Settlement" then
                E:OnRemotePlay()
                E:NoteCardPlayed(cardId, true)
                E.remoteState.handCount = math.max(0, (E.remoteState.handCount or 0) - 1)
                E:Log(L("log.oppCast", sender, TTS:CardTypeName(card), TTS:CardName(card)), "ACTION")
                E:CallDisplay("PlayNonCreatureCardSound")
                E:RunMirrored(function() E:PutSettlementOntoBattlefield(cardId, true) end)
                E:RefreshUI()
            end

        elseif actionType == "SET_TRAP" then
            -- They set a Trap: which one isn't said (Engine\Traps.lua)
            E:OnRemotePlay()
            E.remoteState.handCount = math.max(0, (E.remoteState.handCount or 0) - 1)
            E:RemoteTrapSet(nil)
            E:RefreshUI()

        elseif actionType == "TRAP_DENIZEN" then
            -- TRAP_DENIZEN:<its index on their field>:<cardId>: always answered
            local perm = E.remoteState.field[tonumber(parts[3]) or 0]
            if perm and perm.id ~= parts[4] then perm = nil end
            E:TrapRemoteDenizen(perm)
            E:RefreshUI()

        elseif actionType == "TRAP_PASS" then
            E:OnTrapAnswer(parts[3])

        elseif actionType == "TRAP_FIRE" then
            -- TRAP_FIRE:<SPELL|DENIZEN|ATTACK>:<cardId>:<which of their Traps>
            if TTS.Cards[parts[4]] then E:OnTrapAnswer(parts[3], parts[4], tonumber(parts[5]) or 1) end

        elseif actionType == "TRAPS_LOST" then
            E:OnRemoteTrapsLost(parts[3])

        elseif actionType == "CAST_SPELL" or actionType == "TRAP_SPELL" then
            -- (TRAP_SPELL: cast into our Traps, and waiting for our answer)
            local cardId = parts[3]
            local card = TTS.Cards[cardId]
            E:OnRemotePlay()
            E:NoteCardPlayed(cardId, true)
            E.remoteState.handCount = math.max(0, (E.remoteState.handCount or 0) - 1)
            table.insert(E.remoteState.graveyard, cardId)
            E:Log(L("log.oppCast", sender, card and TTS:CardTypeName(card) or L("type.Spell"), card and TTS:CardName(card) or cardId), "ACTION")
            E:CallDisplay("PlaySpellCastSound", card)
            -- Optional target: PLAYER|CREATURE, MINE|THEIRS from the caster's side, field index
            local tgt
            local kind, side, idx = parts[4], parts[5], tonumber(parts[6])
            if kind == "PLAYER" or kind == "CREATURE" then
                local onOurSide = (side == "THEIRS")   -- the caster's "theirs" is us
                tgt = { kind = kind, isRemote = not onOurSide }
                if kind == "CREATURE" then
                    local field = onOurSide and E.localState.field or E.remoteState.field
                    tgt.perm = idx and field[idx]
                    if not tgt.perm then tgt = nil end
                end
            end
            if E.ShowRemoteSpell then E:ShowRemoteSpell(cardId, tgt) end
            -- Resolve it here as well: their client only tells us about damage to us, so
            -- everything else it does to the board (freeze, tuck, destroy...) is mirrored
            local countered = actionType == "TRAP_SPELL" and E:TrapRemoteSpell(card, tgt)
            if card and card.effect and not countered then
                E:RunMirrored(function() E:ResolveSpell(card, tgt, true) end)
            end
            E:RefreshUI()

        elseif actionType == "ABILITY" then
            -- ABILITY:<their field index>[:PLAYER|CREATURE:MINE|THEIRS from their side:<field index>]
            local perm = E.remoteState.field[tonumber(parts[3]) or 0]
            if perm then
                local tgt
                local kind, side, idx = parts[4], parts[5], tonumber(parts[6])
                if kind == "PLAYER" or kind == "CREATURE" then
                    local onOurSide = (side == "THEIRS")
                    tgt = { kind = kind, isRemote = not onOurSide }
                    if kind == "CREATURE" then
                        tgt.perm = idx and (onOurSide and E.localState.field or E.remoteState.field)[idx]
                    end
                end
                E.remoteUndo = nil   -- an ability locks in their plays so far
                E:RunMirrored(function() E:ActivateAbility(perm, true, tgt) end)
                E:RefreshUI()
            end

        elseif actionType == "HEAL" then
            -- HEAL:<amount>:<MINE|THEIRS from their side>:<source> - a healing-over-time tick
            local amtStr, side, src = msg:match("^ACTION:HEAL:(%d+):(%u+):?(.*)$")
            local amt = tonumber(amtStr)
            if amt then
                local st = (side == "THEIRS") and E.localState or E.remoteState
                -- (UI\TargetFX.lua flies the number from the HoT's icon)
                if TTS.NoteOverTimeTick then pcall(TTS.NoteOverTimeTick, st == E.remoteState, "hot", src) end
                st.life = st.life + amt
                E:Log(L("log.restoredLife", (src and src ~= "") and TTS:ReasonText(src) or L("reason.healing"), amt,
                    E:SideName(st == E.remoteState)), "ACTION")
                E:RefreshUI()
            end

        elseif actionType == "ATTACH" then
            local cardId = parts[3]
            local targetSide = parts[4]
            local fieldIdx = tonumber(parts[5])
            local targetField = (targetSide == "LOCAL") and E.remoteState.field or E.localState.field

            if fieldIdx and targetField and targetField[fieldIdx] then
                local perm = targetField[fieldIdx]
                local card = TTS.Cards[cardId]
                local isEquip = card and (card.type == "Equipment" or card.isEquipment or card.subType == "Equipment")
                perm.attachments = perm.attachments or {}
                table.insert(perm.attachments, {
                    id = cardId,
                    isEquipment = isEquip,
                    controllerIsRemote = true
                })
                E.remoteState.handCount = math.max(0, (E.remoteState.handCount or 0) - 1)
                E:Log(L("log.oppAttached", sender, card and TTS:CardName(card) or cardId, TTS.Cards[perm.id] and TTS:CardName(perm.id) or L("side.card")), "ACTION")
                E:CallDisplay("PlayNonCreatureCardSound")
                E:RefreshUI()
            end

        elseif actionType == "BOUNCE_PERM" then
            local fieldIdx = tonumber(parts[3])
            local cardId = parts[4]
            if fieldIdx and E.localState.field[fieldIdx] then
                local perm = table.remove(E.localState.field, fieldIdx)
                E:DetachAttachments(perm, false)
                E:PutInZone(E.localState.hand, perm.id or cardId)
                E:Log(L("log.bounced"), "ACTION")
                E:RefreshUI()
            end

        elseif actionType == "TAP_PERM" then
            local idx = tonumber(parts[3])
            if idx and E.remoteState.field[idx] then
                local tappedPerm = E.remoteState.field[idx]
                tappedPerm.tapped = true
                local card = TTS.Cards[tappedPerm.id]
                E:Log(L("log.oppTapped", sender, card and TTS:CardName(card) or L("type.Permanent")), "MANA")
                E:CallSound("PlayUI", "tap")
                E:AfterPrayerTap(tappedPerm, true)   -- Deplete / Black Lotus, as on their client
                E:RefreshUI()
            end

        elseif actionType == "DAMAGE" then
            -- Reason can itself contain ":" (e.g. "Shadow Word: Pain"), so take everything after the amount
            local amtStr, reason = msg:match("^ACTION:DAMAGE:(%d+):?(.*)$")
            local amt = tonumber(amtStr) or 0
            local shown = (reason and reason ~= "") and TTS:ReasonText(reason) or L("reason.damage")
            -- A tick of a DoT they put on us flies from its icon (UI\TargetFX.lua)
            if TTS.NoteIncomingDamage then pcall(TTS.NoteIncomingDamage, reason) end
            -- DamagePlayer applies our own damage shield, logs, and handles defeat
            -- (a spell's damage to us arrives after we've resolved our copy of it)
            local cap = E:ReopenLastEffect(reason)
            E:DamagePlayer(false, amt, L("reason.from", shown, sender))
            E:EndEffectCapture(cap)

        elseif actionType == "EFFECTS" then
            -- Snapshot of the over-time effects / shields the opponent is tracking (display only)
            E:ReceiveEffects(parts[3], parts[4])

        elseif actionType == "ATTACKS" then
            local indices = ParseAttackerIds(parts[3], true)
            local bs = EnsureRemoteAttackState(E)
            if indices and bs then
                FinishRemoteAttacks(E, sender, bs, indices)
            end

        elseif actionType == "ATTACK_PART" then
            ReceiveAttackPart(E, sender, parts[3], tonumber(parts[4]), tonumber(parts[5]), parts[6])

        elseif actionType == "ATTACKS_DONE" then
            ReceiveSequencedAttackDone(E, sender, parts[3], tonumber(parts[4]))

        elseif actionType == "ATTACKS_RESEND" then
            TTS.Net:ResendAttackDeclaration(sender, parts[3])

        elseif actionType == "BLOCKS" then
            local pairs = ParseBlockPairs(parts[3], true)
            local bs = EnsureBlockState(E)
            if pairs and bs then FinishRemoteBlocks(E, sender, bs, pairs) end

        elseif actionType == "BLOCK_PART" then
            ReceiveBlockPart(E, sender, parts[3], tonumber(parts[4]), tonumber(parts[5]), parts[6])

        elseif actionType == "BLOCKS_RESEND" then
            TTS.Net:ResendBlockDeclaration(sender, parts[3])

        elseif actionType == "BLOCKS_DECLARED" then
            ReceiveBlockDeclaration(E, sender, parts[3], tonumber(parts[4]))

        elseif actionType == "DAMAGE_PART" then
            ReceiveDamagePart(E, sender, parts[3], tonumber(parts[4]), tonumber(parts[5]), parts[6])

        elseif actionType == "DAMAGE_RESEND" then
            TTS.Net:ResendDamageDeclaration(sender, parts[3])

        elseif actionType == "RESOLVE_COMBAT_DATA" then
            local bs = E.blockingState
            local orders = ParseDamageOrders(parts[3])
            if bs and bs.isRemoteAttacking and orders and not bs.remoteResolutionDone then
                ApplyDamageOrders(bs, orders)
                ResolveRemoteCombat(E, bs)
            end

        elseif actionType == "RESOLVE_COMBAT" then
            -- RESOLVE_COMBAT:<id>:<parts> ends chunked damage orders; plain RESOLVE_COMBAT
            -- (no orders) resolves now, as the sender already has
            if parts[3] and parts[4] then
                ReceiveDamageDeclaration(E, sender, parts[3], tonumber(parts[4]))
            elseif E.blockingState then
                ResolveRemoteCombat(E, E.blockingState)
            end

        elseif actionType == "UNDO_REQUEST" then
            -- UNDO_REQUEST:<plays this turn>:<cardId>
            E:OnUndoRequest(tonumber(parts[3]), parts[4])

        elseif actionType == "UNDO_ACCEPT" or actionType == "UNDO_DENY" then
            E:OnUndoAnswer(tonumber(parts[3]), actionType == "UNDO_ACCEPT")

        elseif actionType == "DECK" then
            -- DECK:<cards left in their deck>:<1 = they want ours too>
            local n = tonumber(parts[3])
            if n then E:OnRemoteDeckCount(n, parts[4] == "1") end

        elseif actionType == "END_TURN" then
            -- (their side untapped at the start of their turn, in E:EndTurn). Held while
            -- their combat is still open here: the resolution is on its way.
            if not HoldEndTurnForCombat(E, sender) then RunRemoteEndTurn(E, sender) end
        end
    end
end