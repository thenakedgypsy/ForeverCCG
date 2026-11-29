--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
-- =========================================================================
-- MATCHMAKING QUEUE ("Find Match")
-- The waiting room's machinery, out of sight: while searching, the addon challenges the
-- other searchers one at a time until someone accepts. Searching goes on from anywhere,
-- solo games included (a match found offers to abandon one). Its pool is separate from the
-- waiting room's: only players using Find Match are challenged.
--
-- Finding each other (Core\Network.lua carries all of it):
--   FCCGQ1:H:<fields>     typed into the queue's own channel (FCCGQ) on the click that starts
--                         searching: every searcher there whispers back a Q_HERE
--   FCCGQ1:L:<name>       typed on the click that stops it
--   Q_HERE:<fields>       every HEARTBEAT, whispered to known searchers and a few online
--                         contacts (other backend realms), with party/raid and guild copies
--   Q_LEAVE:<name>        whispered to known searchers on leaving
--   <fields> = <version>:<seconds waited>:<paused 0/1>:<score>:<rating>:<wins>:<losses>:<name>
-- Channel rosters can't be read on Forever, so hearing each other is the only way.
--
-- Challenging ("T:" envelopes, Net:SendQueue):
--   QINVITE:<version>:<matchId>:<score>:<rating>:<wins>:<losses>   the challenge
--   QACK:<matchId>             shown the Match found popup
--   QBUSY:<matchId>:<reason>   can't now (BUSY, PAUSED, NOT_SEARCHING, VERSION, ORDER)
--   QREADY:<matchId>           accepted, now picking a deck
-- then the usual ACCEPT / DECLINE / CANCEL, as a waiting-room challenge has.
--
-- No double challenges:
--   * only the player whose name sorts first in a pair sends (ORDER otherwise), so two
--     searchers never challenge each other at once
--   * each player is in one queue handshake at a time, one challenge out or one in; anything
--     else meanwhile gets QBUSY. The last name in the order never sends, so chains always end
--   * a late ACCEPT after we moved on gets the usual CANCEL:NOT_INVITED
-- Turning a match down (or missing it) leaves the queue. A game called off before it began
-- (the other player backed out) puts the player back in, keeping their wait.
-- =========================================================================
TTS = TTS or {}
local L = TTS.L

local Q = TTS.Queue or {}
TTS.Queue = Q

local TICK = 5                -- seconds between looks for someone to challenge
local HEARTBEAT = 10          -- seconds between Q_HERE rounds
local EXPIRY = 35             -- a searcher not heard from for this long is dropped
local REPLY_COOLDOWN = 15     -- seconds before answering the same player's hello again
local REPLY_JITTER = 2        -- answers to a hello are spread out
local POOL_WHISPERS = 8       -- searchers whispered each heartbeat (least recently first)
local CONTACT_WHISPERS = 4    -- online contacts whispered each heartbeat, for other backend realms
local ACK_WAIT = 8            -- seconds for a QACK (or QBUSY) before giving up on them
local READY_WAIT = 25         -- then for their QREADY (their popup lasts POPUP_TIMEOUT)
local PICK_WAIT = 45          -- then for their ACCEPT (they pick a deck)
local POPUP_TIMEOUT = 20      -- the Match found popup
local REMATCH_SKIP = 600      -- the last opponent waits this long, unless nobody else is searching
local RESUME_WINDOW = 120     -- a game called off this soon after starting resumes the search

-- Seconds a player is skipped after each way a challenge to them ended
local SKIP = {
    BUSY = 15, PAUSED = 30, NOT_SEARCHING = 60, NOANSWER = 120, REFUSED = 120,
    IN_MATCH = 30, NO_DECK = 120, VERSION = 600, ORDER = 600,
}

Q.searching = false
Q.since = nil          -- time() searching started (kept when it resumes)
Q.pool = {}            -- [lowerName] = { name, ver, since, paused, score, pvp, heard }
Q.skip = {}            -- [lowerName] = time() until which they aren't challenged
Q.replied = {}         -- [lowerName] = time() we last answered their hello
Q.sentHere = {}        -- [lowerName] = time() of our last heartbeat whisper to them
Q.outgoing = nil       -- { name, key, matchId, stage = "sent"/"asked"/"picking", at = GetTime() }
Q.incoming = nil       -- { name, matchId } while the Match found popup is up
Q.lastGame = nil       -- { name, at, since }: the last game the queue found

local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage(msg) end
local function MyName() return TTS.GetPlayerFullName and TTS.GetPlayerFullName() or UnitName("player") end
local function Key(name) return TTS.Net.NormalizeName(name or ""):lower() end
local function SameName(a, b) return TTS.Net.SameName(a, b) end

-- Whether a sorts before b, byte by byte: Lua's own < on strings can follow the client's
-- locale, and both clients of a pair must agree on who challenges (accented names)
local function Before(a, b)
    for i = 1, math.min(#a, #b) do
        local x, y = a:byte(i), b:byte(i)
        if x ~= y then return x < y end
    end
    return #a < #b
end
Q.Before = Before

local function InSoloGame()
    local E = TTS.Engine
    return E and E.inMatch and E.isSolo and not E.viewing
end

-- =========================================================================
-- STATE
-- =========================================================================
-- Why the queue can't take a game now (nil: it can). Paused players stay in the queue and
-- say so in their Q_HERE, so nobody challenges them.
function Q:PauseReason()
    -- The popup's Accept is a secure button, which can't be shown in combat
    -- (Dungeons and battlegrounds are fine, as for the waiting room: only combat stops it)
    if InCombatLockdown and InCombatLockdown() then return "combat" end
    local E = TTS.Engine
    if E then
        if E.viewing then return "spectating" end
        if E.inMatch and not E.isSolo then return "match" end
        if E.inMatch and E.encounter and E.encounter.isTutorial then return "tutorial" end
    end
    return nil
end

-- In a handshake (the queue's or a waiting-room challenge's): no other challenge meanwhile
function Q:IsBusy()
    local N, P = TTS.Net, TTS.DeckPicker
    return self.outgoing ~= nil or self.incoming ~= nil
        or N.incomingChallenge ~= nil or N.acceptedBy ~= nil
        or (P and P:IsPending()) or N:HasLiveInvite()
end

local function Waited()
    return Q.since and math.max(0, time() - Q.since) or 0
end

-- <version>:<waited>:<paused>:<score>:<rating>:<wins>:<losses>:<name>
local function Fields()
    return TTS.VERSION .. ":" .. Waited() .. ":" .. (Q:PauseReason() and "1" or "0") .. ":"
        .. TTS.Net.MyScore() .. ":" .. TTS.Net.MyPvP() .. ":" .. MyName()
end

-- The status box (UI\QueueStatus.lua), the main window's PvP section and the minimap tooltip
function Q:Changed()
    if TTS.QueueStatus then TTS.QueueStatus:Update() end
    if TTS.MainFrame and TTS.MainFrame.UpdatePlayState then TTS.MainFrame:UpdatePlayState() end
end

-- A line for the status box
function Q:StatusLine()
    if self.incoming or TTS.Net.acceptedBy then return L("queue.statusFound") end
    if self.outgoing then return L("queue.statusAsking", self.outgoing.name) end
    local why = self:PauseReason()
    if why then return L("queue.paused." .. why) end
    -- No count: the queue only knows the searchers it has heard, so a number would mislead
    return L("queue.statusSearching")
end

function Q:WaitedText()
    local s = Waited()
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- =========================================================================
-- STARTING AND STOPPING
-- fromClick: called from a click or key press, so a line can be typed into the channel
-- (Network.lua, SayInChannel)
-- =========================================================================
function Q:Start(fromClick, since)
    if self.searching then return end
    local E = TTS.Engine
    if E and E.inMatch and not E.isSolo and not E.viewing then
        Print(L("queue.inMatch"))
        return
    end
    if E and not E:HasPlayableDeck() then
        Print(L("queue.needDeck"))
        return
    end
    self.searching = true
    self.since = since or time()
    -- Everyone on the queue's channel hears this, and the searchers whisper back
    if fromClick then TTS.Net:SayInQueue("H:" .. Fields()) end
    self:Heartbeat()
    Print(L(since and "queue.resumed" or "queue.started"))
    self:Changed()
end

-- why: "matched" (a game started: nothing said), "declined" (a match turned down), or nil
function Q:Stop(fromClick, why)
    if not self.searching then return end
    local N = TTS.Net
    self.searching = false
    self.since = nil
    -- A challenge of ours still out: let it go (a late ACCEPT gets CANCEL:NOT_INVITED)
    local o = self.outgoing
    if o then
        self.outgoing = nil
        local inv = N.outgoingInvites[o.key]
        if inv and inv.matchId == o.matchId then N.outgoingInvites[o.key] = nil end
    end
    -- A Match found popup still up: turned down
    local i = self.incoming
    if i then
        self.incoming = nil
        N:SendQueue(i.name, "DECLINE:REFUSED")
        TTS.Dialog:HidePopup("TTS_QUEUE_FOUND")
    end
    if N.acceptedBy and TTS.Dialog:VisiblePopup("TTS_QUEUE_ACCEPTED") then
        local name = N.acceptedBy
        N.acceptedBy = nil
        N:SendQueue(name, "CANCEL:REFUSED")
        TTS.Dialog:HidePopup("TTS_QUEUE_ACCEPTED")
    end
    if fromClick then N:SayInQueue("L:" .. MyName()) end
    local sent, now = 0, time()
    for _, p in pairs(self.pool) do
        if sent < POOL_WHISPERS and now - p.heard <= EXPIRY then
            sent = sent + 1
            N:WhisperQueue(p.name, "Q_LEAVE:" .. MyName())
        end
    end
    if why ~= "matched" then
        Print(L(why == "declined" and "queue.leftDeclined" or "queue.stopped"))
    end
    self:Changed()
end

function Q:Toggle(fromClick)
    if self.searching then self:Stop(fromClick) else self:Start(fromClick) end
end

-- A PvP game started (Engine:StartMatch): searching is over
function Q:OnMatchStart(opponentName)
    if not self.searching then return end
    self.lastGame = { name = opponentName, at = time(), since = self.since }
    self:Stop(false, "matched")
end

-- The queue's game was called off before it began (Network.lua, CANCEL): search again
function Q:OnGameCancelled(sender)
    local g = self.lastGame
    if self.searching or not g or not SameName(g.name, sender) or time() - g.at > RESUME_WINDOW then return end
    self.lastGame = nil
    self:Start(false, g.since)
end

-- =========================================================================
-- HEARING EACH OTHER
-- =========================================================================
function Q:ReplyHere(name)
    local key = Key(name)
    if time() - (self.replied[key] or 0) < REPLY_COOLDOWN then return end
    self.replied[key] = time()
    TTS:SafeAfter(math.random() * REPLY_JITTER, function()
        if Q.searching then TTS.Net:WhisperQueue(name, "Q_HERE:" .. Fields()) end
    end)
end

-- parts[first] is <version>; see Fields. hello: a channel line (they've just started)
function Q:NoteSeeker(parts, first, hello)
    local name = TTS.Net.NormalizeName(table.concat(parts, ":", first + 7))
    if name == "" or SameName(name, MyName()) then return end
    local key = name:lower()
    local p = self.pool[key]
    local isNew = p == nil
    p = p or {}
    p.name = name
    p.ver = parts[first]
    p.since = time() - (tonumber(parts[first + 1]) or 0)
    p.paused = parts[first + 2] == "1"
    p.score = tonumber(parts[first + 3])
    p.pvp = TTS.PvP.Parse(parts[first + 4], parts[first + 5], parts[first + 6])
    p.heard = time()
    self.pool[key] = p
    -- Saved as a channel sighting: guild and party copies of a heartbeat start no list swaps
    TTS.Net:AddContact(name, true)
    -- Someone new (or just starting) learns about us
    if self.searching and (isNew or hello) then self:ReplyHere(name) end
    if TTS.QueueStatus then TTS.QueueStatus:Update() end
end

function Q:Forget(name)
    local key = Key(name)
    self.pool[key] = nil
    if TTS.QueueStatus then TTS.QueueStatus:Update() end
end

-- A line from the queue's channel (Network.lua), without its tag
function Q:OnChannelLine(body)
    local kind = body:sub(1, 2)
    if kind == "H:" then
        local parts = { strsplit(":", body) }
        if #parts >= 9 then self:NoteSeeker(parts, 2, true) end
    elseif kind == "L:" then
        local name = body:match("^L:(.+)$")
        if name and not SameName(name, MyName()) then self:Forget(name) end
    end
end

function Q:Heartbeat()
    if not self.searching then return end
    local N, now = TTS.Net, time()
    local msg = "Q_HERE:" .. Fields()
    local list = {}
    for key, p in pairs(self.pool) do
        if now - p.heard <= EXPIRY then list[#list + 1] = { key = key, p = p } end
    end
    table.sort(list, function(a, b) return (self.sentHere[a.key] or 0) < (self.sentHere[b.key] or 0) end)
    for i = 1, math.min(#list, POOL_WHISPERS) do
        self.sentHere[list[i].key] = now
        N:WhisperQueue(list[i].p.name, msg)
    end
    N:WhisperOnlineContacts(msg, CONTACT_WHISPERS, "queue")
    N:BroadcastLFM(msg, true)
end

-- =========================================================================
-- CHALLENGING
-- =========================================================================
-- Who to challenge: of the searchers whose name sorts after ours, the one waiting longest;
-- the last opponent only if nobody else will do. Plain data in and out, for the tests.
--   pool: as Q.pool; skip: [key] = until; last: the last opponent's key or nil
function Q.Pick(pool, myKey, skip, last, now, compatible)
    local best, bestKey, fallback
    for key, p in pairs(pool) do
        if Before(myKey, key) and not p.paused and (now - p.heard) <= EXPIRY
            and not (skip[key] and skip[key] > now) and compatible(p.ver) then
            if key == last then
                fallback = p
            elseif not best or p.since < best.since or (p.since == best.since and Before(key, bestKey)) then
                best, bestKey = p, key
            end
        end
    end
    return best or fallback
end

function Q:Challenge(p)
    local N = TTS.Net
    local key = Key(p.name)
    local matchId = N.NewMatchId()
    N.routes[key] = nil   -- by whisper
    -- Kept with the waiting room's challenges, so their ACCEPT is checked the same way
    N.outgoingInvites[key] = { sentAt = time(), matchId = matchId, route = nil, tried = {}, queue = true }
    self.outgoing = { name = p.name, key = key, matchId = matchId, stage = "sent", at = GetTime() }
    N:SendQueue(p.name, "QINVITE:" .. TTS.VERSION .. ":" .. matchId .. ":" .. N.MyScore() .. ":" .. N.MyPvP())
    if TTS.QueueStatus then TTS.QueueStatus:Update() end
end

-- Our challenge ended without a game: skip them for a while (by how it ended)
function Q:GiveUp(reason)
    local o = self.outgoing
    if not o then return end
    self.outgoing = nil
    local N = TTS.Net
    local inv = N.outgoingInvites[o.key]
    if inv and inv.matchId == o.matchId then N.outgoingInvites[o.key] = nil end
    self.skip[o.key] = time() + (SKIP[reason] or 60)
    if reason == "NOT_SEARCHING" then self.pool[o.key] = nil end
    if TTS.QueueStatus then TTS.QueueStatus:Update() end
end

-- Network.lua: they turned our challenge down (DECLINE)
function Q:OnDeclined(sender, reason)
    if self.outgoing and SameName(self.outgoing.name, sender) then
        self:GiveUp(reason == "REFUSED" and "REFUSED" or reason)
    end
end

-- Network.lua: their ACCEPT couldn't be taken (we were in a game, had no deck)
function Q:OnOutgoingEnded(sender)
    if self.outgoing and SameName(self.outgoing.name, sender) then self:GiveUp("BUSY") end
end

function Q:CheckOutgoing()
    local o = self.outgoing
    if not o then return end
    local wait = (o.stage == "sent" and ACK_WAIT) or (o.stage == "asked" and READY_WAIT) or PICK_WAIT
    if GetTime() - o.at > wait then self:GiveUp("NOANSWER") end
end

function Q:Tick()
    local now = time()
    for key, p in pairs(self.pool) do
        if now - p.heard > EXPIRY then self.pool[key] = nil end
    end
    for key, untilAt in pairs(self.skip) do
        if untilAt <= now then self.skip[key] = nil end
    end
    self:CheckOutgoing()
    if not self.searching then return end
    -- Safety net: cards lost from the collection can leave no deck playable
    if TTS.Engine and not TTS.Engine:HasPlayableDeck() then
        Print(L("queue.noDeck"))
        self:Stop()
        return
    end
    if self:PauseReason() or self:IsBusy() then return end
    local g = self.lastGame
    local last = g and (now - g.at) < REMATCH_SKIP and Key(g.name) or nil
    local p = Q.Pick(self.pool, Key(MyName()), self.skip, last, now, function(v)
        return TTS.Net.VersionsCompatible(v, TTS.VERSION)
    end)
    if p then self:Challenge(p) end
end

-- =========================================================================
-- THE POPUPS
-- =========================================================================
local function Alert()
    if TTS.Sound then TTS.Sound:PlayUI("matchFound") end
    if FlashClientIcon then pcall(FlashClientIcon) end
end

-- Leaves a solo game for the match found (its popup said so): conceded, its result skipped
function Q:AbandonSoloGame()
    local E = TTS.Engine
    if not InSoloGame() then return end
    E:ConcedeMatch()
    TTS.Dialog:HidePopup("TTS_MATCH_RESULT")
    E:CloseMatchBoard()
end

local function PopupText(key, sender, score, pvp)
    local text = L(key, sender) .. "\n\n" .. TTS.Net.OpponentLines(score, pvp)
    if InSoloGame() then text = text .. "\n\n" .. L("queue.abandonWarn") end
    return text
end

-- Someone's QINVITE reached us: we take it, or say why not
function Q:OnInvite(sender, parts)
    local N = TTS.Net
    local ver, matchId = parts[2], parts[3]
    if not matchId then return end
    local function Busy(reason) N:SendQueue(sender, "QBUSY:" .. matchId .. ":" .. reason) end
    if not N.VersionsCompatible(ver, TTS.VERSION) then return Busy("VERSION") end
    if not self.searching then return Busy("NOT_SEARCHING") end
    -- Only the first name of a pair challenges (no double challenges)
    if not Before(Key(sender), Key(MyName())) then return Busy("ORDER") end
    if self:PauseReason() then return Busy("PAUSED") end
    if self:IsBusy() then return Busy("BUSY") end
    if TTS.Engine and not TTS.Engine:HasPlayableDeck() then return Busy("PAUSED") end

    N:SendQueue(sender, "QACK:" .. matchId)
    self.incoming = { name = sender, matchId = matchId }
    -- Shared with the waiting room's challenges: one of theirs meanwhile is told we're busy
    N.incomingChallenge = sender
    local score = tonumber(parts[4])
    local pvp = TTS.PvP.Parse(parts[5], parts[6], parts[7])

    TTS.Dialog:Register("TTS_QUEUE_FOUND", {
        text = PopupText("queue.foundText", sender, score, pvp),
        button1 = L(InSoloGame() and "queue.abandonAccept" or "queue.accept"),
        button2 = DECLINE or "Decline",
        emote = function()
            local E = TTS.Engine
            if E and ((E.inMatch and not E.isSolo) or not E:HasPlayableDeck()) then return nil end
            return L("emote.started", sender)
        end,
        emoteKind = "matchStart",
        OnAccept = function(dialog)
            Q.incoming = nil
            local E = TTS.Engine
            if E and E.inMatch and not E.isSolo then
                N:SendQueue(sender, "DECLINE:IN_MATCH")
                return
            end
            if E and not E:HasPlayableDeck() then
                N:SendQueue(sender, "DECLINE:NO_DECK")
                Print(L("net.acceptDeckSize"))
                return
            end
            N:SendQueue(sender, "QREADY:" .. matchId)
            -- Announced from this popup's button (blocked from the deck picker's)
            TTS.Dialog:SendEmote(L("emote.started", sender), dialog, "matchStart")
            Q:AbandonSoloGame()
            N:BeginAcceptedChallenge(sender, ver, matchId, score, pvp, N.DECK_PICK_TIMEOUT)
        end,
        -- Declined, Escape, or let run out: out of the queue
        OnCancel = function()
            if not Q.incoming then return end
            Q.incoming = nil
            N:SendQueue(sender, "DECLINE:REFUSED")
            Q:Stop(false, "declined")
        end,
        OnHide = function()
            if SameName(N.incomingChallenge, sender) then N.incomingChallenge = nil end
            if Q.incoming and SameName(Q.incoming.name, sender) then Q.incoming = nil end
            if TTS.QueueStatus then TTS.QueueStatus:Update() end
        end,
        timeout = POPUP_TIMEOUT,
        whileDead = true,
        hideOnEscape = true,
    })
    TTS.Dialog:Popup("TTS_QUEUE_FOUND")
    Alert()
    if TTS.QueueStatus then TTS.QueueStatus:Update() end
end

-- Network.lua's ACCEPT handler, for a queue challenge of ours: they accepted and have started.
-- openPicker: that handler's own way into the deck picker. timeout: this popup's seconds.
function Q:ShowAccepted(sender, openPicker, score, pvp, timeout)
    local N = TTS.Net
    if self.outgoing and SameName(self.outgoing.name, sender) then self.outgoing = nil end
    TTS.Dialog:Register("TTS_QUEUE_ACCEPTED", {
        text = PopupText("queue.acceptedText", sender, score, pvp),
        button1 = L(InSoloGame() and "queue.abandonChoose" or "net.chooseDeck"),
        button2 = DECLINE or "Decline",
        emote = function() return L("emote.started", sender) end,
        emoteKind = "matchStart",
        OnAccept = function(dialog)
            if not SameName(N.acceptedBy, sender) then return end
            TTS.Dialog:SendEmote(L("emote.started", sender), dialog, "matchStart")
            Q:AbandonSoloGame()
            openPicker()
        end,
        -- Declined or let run out (we may be away from the keyboard): their game is called
        -- off ("setup cancelled") and they go back to searching; we leave the queue
        OnCancel = function()
            if not SameName(N.acceptedBy, sender) then return end
            N.acceptedBy = nil
            N:SendQueue(sender, "CANCEL:REFUSED")
            Q:Stop(false, "declined")
        end,
        OnHide = function()
            if TTS.QueueStatus then TTS.QueueStatus:Update() end
        end,
        timeout = timeout,
        whileDead = true,
        hideOnEscape = false,
    })
    TTS.Dialog:Popup("TTS_QUEUE_ACCEPTED")
    Alert()
    if TTS.QueueStatus then TTS.QueueStatus:Update() end
end

-- =========================================================================
-- MESSAGES (Network.lua's OnReceive)
-- =========================================================================
function Q:OnMessage(cmd, msg, parts, sender)
    if cmd == "Q_HERE" then
        if #parts >= 9 then self:NoteSeeker(parts, 2, false) end
    elseif cmd == "Q_LEAVE" then
        local name = msg:match("^Q_LEAVE:(.+)$")
        if name and not SameName(name, MyName()) then self:Forget(name) end
    elseif cmd == "QINVITE" then
        self:OnInvite(sender, parts)
    else
        -- The answers to our challenge, if it's still the one out
        local o = self.outgoing
        if not (o and SameName(o.name, sender) and parts[2] == o.matchId) then return end
        if cmd == "QACK" then
            o.stage, o.at = "asked", GetTime()
        elseif cmd == "QREADY" then
            o.stage, o.at = "picking", GetTime()
        elseif cmd == "QBUSY" then
            self:GiveUp(parts[3] or "BUSY")
        end
        if TTS.QueueStatus then TTS.QueueStatus:Update() end
    end
end

-- =========================================================================
-- TIMERS
-- =========================================================================
do
    local ticker = CreateFrame("Frame")
    local sinceTick, sinceBeat = 0, 0
    ticker:SetScript("OnUpdate", function(_, elapsed)
        sinceTick = sinceTick + elapsed
        sinceBeat = sinceBeat + elapsed
        if sinceTick >= TICK then
            sinceTick = 0
            Q:Tick()
        end
        if sinceBeat >= HEARTBEAT then
            sinceBeat = 0
            Q:Heartbeat()
        end
    end)
end
