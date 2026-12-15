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
-- COLLECTION LEADERBOARD
-- There is no server, so each client builds its own board from what it hears. Every
-- collection score that reaches us (contact pings and pongs, lobby hellos, the census,
-- LFM_QUEUED: Network.lua) is saved here with when it was true, and boards are swapped
-- with online contacts now and then (Network.lua, LEADERBOARD SWAPS), so players you
-- have never met appear too, and the board fills in slowly as it passes around.
-- Saved in TTS_Leaderboard.players, per lower-case name:
--   { name, score, at = when that score was true, got = when it last changed here,
--     from = lower-case name we had it from (nil: heard from them), id = their account tag }
-- The newest sighting of a player wins, whoever it came from. Kept: the KEEP_MAX highest,
-- each forgotten TTL after it was last true.
-- Account tags: each account makes a random ID_LEN-character tag once (TTS_Leaderboard.id,
-- account-wide, so all its characters share it) and sends it with its own entry. It is
-- random, not worked out from the BattleTag or anything else, so it tells nobody who the
-- account is, only that the characters carrying it are one collection. The board shows one
-- row per tag under the character heard from most lately, so alts don't take several
-- places; the alts themselves are never listed or passed on. Tags come in swaps and, from
-- builds after 1.6.1, in pings and pongs. Entries with no tag (an older build, or an alt not
-- played since its owner updated) are forgotten after UNTAGGED_TTL instead, and one with
-- exactly the same big score as another entry is taken for the same account (List).
-- Scores are what each client says they are: a modified client can lie, about itself or
-- (until that player is heard again) about others. Scores too big to be real are dropped.
-- =========================================================================
local LB = {}
TTS.Leaderboard = LB

local KEEP_MAX = 200
LB.TTL = 60 * 24 * 60 * 60
LB.UNTAGGED_TTL = 3 * 24 * 60 * 60
-- Untagged entries sharing a score at least this big are one account: alts share their
-- collection, and two players rarely land on the same big score (small ones they do)
local SAME_SCORE_MIN = 10000
-- Scores above this many times the biggest one our build allows are dropped (a newer
-- build with more cards can go a little past ours)
local SCORE_SLACK = 2
local ID_LEN = 6
local ID_CHARS = "0123456789abcdefghijklmnopqrstuvwxyz"
local ID_PATTERN = "^" .. string.rep("[0-9a-z]", ID_LEN) .. "$"

local function Root()
    if type(TTS_Leaderboard) ~= "table" then TTS_Leaderboard = {} end
    return TTS_Leaderboard
end

local function DB()
    local root = Root()
    if type(root.players) ~= "table" then root.players = {} end
    return root.players
end

local function ValidId(id)
    return type(id) == "string" and id:match(ID_PATTERN) and id or nil
end

-- How long an entry is kept after it was last true
local function TTLFor(id)
    return id and LB.TTL or LB.UNTAGGED_TTL
end

-- This account's tag, made the first time it's needed
function LB:AccountId()
    local root = Root()
    if not ValidId(root.id) then
        local t = {}
        for i = 1, ID_LEN do
            local n = math.random(1, #ID_CHARS)
            t[i] = ID_CHARS:sub(n, n)
        end
        root.id = table.concat(t)
    end
    return root.id
end

local function Normalize(name)
    local N = TTS.Net and TTS.Net.NormalizeName
    return N and N(name) or name
end

local function MyName()
    if TTS.GetPlayerFullName then return TTS.GetPlayerFullName() end
    return Normalize(UnitName("player"))
end

local function MyScore()
    return TTS.GetCollectionScore and (TTS:GetCollectionScore()) or 0
end

local function IsMe(name)
    return name:lower() == (MyName() or ""):lower()
end

-- The biggest collection score this build allows (as TTS:ColoredScore works it out)
local maxScore
local function MaxScore()
    if not maxScore and TTS.GetCollectionScore then
        local _, _, _, total, _, _, hTotal, _, _, gTotal, _, fTotal, _, _, lTotal, _, _, pTotal = TTS:GetCollectionScore()
        local all = hTotal + gTotal + (pTotal or 0) + total + lTotal
        maxScore = all * (all + fTotal + 1)
    end
    return maxScore or 0
end

local function Plausible(score)
    score = tonumber(score)
    if not score or score < 0 or score ~= math.floor(score) then return nil end
    local max = MaxScore()
    if max > 0 and score > max * SCORE_SLACK then return nil end
    return score
end

-- Drops the long unheard, then the lowest past KEEP_MAX
local function Prune()
    local db, now, keys = DB(), time(), {}
    for key, e in pairs(db) do
        if type(e) ~= "table" or not e.name or not tonumber(e.score) or (e.at or 0) < now - TTLFor(e.id) then
            db[key] = nil
        else
            keys[#keys + 1] = key
        end
    end
    if #keys > KEEP_MAX then
        table.sort(keys, function(a, b) return db[a].score > db[b].score end)
        for i = KEEP_MAX + 1, #keys do db[keys[i]] = nil end
    end
end

-- Saves name's score as true at `at`, unless we already know a newer one. from: the
-- lower-case name we had it from (nil: from them); id: their account tag, if sent.
-- Returns true if anything changed.
local function Store(name, score, at, from, id)
    name = Normalize(name or "")
    score = Plausible(score)
    id = ValidId(id)
    if not score or name == "" or IsMe(name) then return false end
    if TTS.IsDummyName and TTS:IsDummyName(name) then return false end
    local now = time()
    at = math.min(at, now)
    local db, key = DB(), name:lower()
    local e = db[key]
    if at < now - TTLFor(id or (type(e) == "table" and e.id)) then return false end
    if type(e) == "table" and (e.at or 0) >= at then
        -- Older news, but it brings the tag we were missing
        if id and not e.id then
            e.id, e.got = id, now
            return true
        end
        return false
    end
    -- "got" moves only when there's news worth passing on: a new score or tag, or a sighting
    -- a day newer (Network.lua sends a contact only the entries that moved since it last
    -- heard ours)
    local keptId = id or (type(e) == "table" and e.id) or nil
    local news = type(e) ~= "table" or e.score ~= score or e.id ~= keptId or at - (e.at or 0) >= 86400
    db[key] = {
        name = name, score = score, at = at, from = from, id = keptId,
        got = news and now or e.got,
    }
    return true
end

-- The window, at most once a second however much arrives
local refreshQueued
local function QueueRefresh()
    if refreshQueued or not (LB.frame and LB.frame:IsShown()) then return end
    refreshQueued = true
    C_Timer.After(1, function()
        refreshQueued = nil
        if LB.frame and LB.frame:IsShown() then LB:Refresh() end
    end)
end

-- A player told us their score themselves (Network.lua). id: their account tag, if sent
function LB:Heard(name, score, id)
    if not score then return end
    local db = DB()
    local isNew = name and db[Normalize(name):lower()] == nil
    if Store(name, score, time(), nil, id) then
        if isNew then Prune() end
        QueueRefresh()
    end
end

-- Another player's board: "<name>=<score>=<seconds ago>[=<account tag>]" entries, comma
-- separated. from: who sent it
function LB:Merge(entries, from)
    local now, any = time(), false
    local fromKey = from and Normalize(from):lower()
    for entry in (entries or ""):gmatch("[^,]+") do
        local name, score, age, id = entry:match("^([^=]+)=(%d+)=(%d+)=?([0-9a-z]*)$")
        if name and Store(name, score, now - tonumber(age), fromKey, id ~= "" and id or nil) then any = true end
    end
    if any then
        Prune()
        QueueRefresh()
    end
end

local function ByScore(a, b)
    if a.score ~= b.score then return a.score > b.score end
    if a.me ~= b.me then return a.me or false end
    return a.name:lower() < b.name:lower()
end

-- Every character known, us included: { name, score, at, got, from, id, me }, highest first
function LB:Entries()
    Prune()
    local list = {}
    for _, e in pairs(DB()) do
        if type(e) == "table" and e.name and tonumber(e.score) then
            list[#list + 1] = { name = e.name, score = e.score, at = e.at, got = e.got, from = e.from, id = e.id }
        end
    end
    list[#list + 1] = { name = MyName(), score = MyScore(), at = time(), got = time(), id = self:AccountId(), me = true }
    table.sort(list, ByScore)
    return list
end

-- The board: one row per account, highest first. A row is the account's character heard
-- from most lately (ours: the one we're on), with its score. The others aren't shown.
-- An untagged entry with the same big score as a tagged one is left out as its alt, and
-- untagged ones sharing a big score make one row (SAME_SCORE_MIN).
function LB:List()
    local groups, list, taggedScore, entries = {}, {}, {}, self:Entries()
    for _, e in ipairs(entries) do
        if e.id then taggedScore[e.score] = true end
    end
    for _, e in ipairs(entries) do
        local big = e.score >= SAME_SCORE_MIN
        if e.id or not (big and taggedScore[e.score]) then
            local key = e.id or (big and e.score) or nil   -- (tags are strings, scores numbers)
            local g = key and groups[key]
            if not g then
                g = { e }
                if key then groups[key] = g end
                list[#list + 1] = g
            else
                g[#g + 1] = e
            end
        end
    end
    local rows = {}
    for _, g in ipairs(list) do
        local best = g[1]
        for _, e in ipairs(g) do
            if e.me or (not best.me and (e.at or 0) > (best.at or 0)) then best = e end
        end
        rows[#rows + 1] = {
            name = best.name, score = best.score, at = best.at, me = best.me,
            got = best.got, from = best.from, id = best.id,
        }
    end
    table.sort(rows, ByScore)
    return rows
end

-- What to send `to` (Network.lua): the top `max` rows of the board (us included, them left
-- out; one character per account, so alts are never passed on), and of those only what
-- moved since `since` that didn't come from them. Entries as Merge reads them.
function LB:ShareList(max, since, to)
    local toKey = to and Normalize(to):lower()
    local now, out, n = time(), {}, 0
    for _, e in ipairs(self:List()) do
        if n >= max then break end
        if not (toKey and e.name:lower() == toKey) then
            n = n + 1
            local fresh = e.me or not since or ((e.got or 0) >= since and e.from ~= toKey)
            if fresh then
                out[#out + 1] = e.name .. "=" .. e.score .. "=" .. math.max(0, now - (e.at or now))
                    .. (e.id and ("=" .. e.id) or "")
            end
        end
    end
    return out
end

-- =========================================================================
-- LEADERBOARD WINDOW
-- Opened by clicking the collection score in the main window, or /tragic top. The mouse
-- wheel scrolls it.
-- =========================================================================
local ROWS = 15
local ROW_H = 20
local backdropTemplate = BackdropTemplateMixin and "BackdropTemplate" or nil

-- "now", "12m", "5h", "3d"
local function Ago(seconds)
    seconds = math.max(0, seconds or 0)
    if seconds < 120 then return L("lb.now") end
    if seconds < 3600 then return L("lb.minutes", math.floor(seconds / 60)) end
    if seconds < 86400 then return L("lb.hours", math.floor(seconds / 3600)) end
    return L("lb.days", math.floor(seconds / 86400))
end

local function BuildWindow()
    local F = CreateFrame("Frame", "TTS_LeaderboardFrame", UIParent, backdropTemplate)
    F:SetSize(420, 140 + ROWS * ROW_H)
    F:SetPoint("CENTER")
    F:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 }
    })
    TTS.SetLayer(F, "DIALOG")
    F:EnableMouse(true)
    F:EnableMouseWheel(true)
    F:SetMovable(true)
    F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart", F.StartMoving)
    F:SetScript("OnDragStop", F.StopMovingOrSizing)
    F:Hide()
    tinsert(UISpecialFrames, "TTS_LeaderboardFrame")

    local bar = F:CreateTexture(nil, "ARTWORK")
    bar:SetPoint("TOPLEFT", 12, -12)
    bar:SetPoint("TOPRIGHT", -12, -12)
    bar:SetHeight(25)
    bar:SetColorTexture(0, 0, 0, 0.35)
    local line = F:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    line:SetHeight(1)
    line:SetColorTexture(1, 0.82, 0, 0.55)

    local title = F:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -11)
    Loc:Bind(title, "lb.title")
    local close = CreateFrame("Button", nil, F, "UIPanelCloseButton")
    close:SetScript("OnClick", TTS.CloseParent)   -- (not HideUIPanel: blocked in combat)
    close:SetPoint("TOPRIGHT", -2, -2)

    F.mine = F:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    F.mine:SetPoint("TOP", 0, -48)

    -- Column headers
    local function Header(key, x, w, justify)
        local h = F:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h:SetPoint("TOPLEFT", 22 + x, -78)
        h:SetWidth(w)
        h:SetJustifyH(justify or "LEFT")
        Loc:Bind(h, key)
    end
    Header("lb.rank", 0, 30, "RIGHT")
    Header("lb.player", 40, 170)
    Header("lb.score", 214, 80, "RIGHT")
    Header("lb.heard", 304, 72, "RIGHT")
    local divider = F:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPLEFT", 20, -92)
    divider:SetPoint("TOPRIGHT", -20, -92)
    divider:SetHeight(1)
    divider:SetColorTexture(1, 0.82, 0, 0.30)

    F.rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Frame", nil, F)
        row:SetSize(376, ROW_H)
        row:SetPoint("TOPLEFT", 22, -96 - (i - 1) * ROW_H)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bg:SetColorTexture(1, 0.82, 0, 0.12)
        row.rank = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.rank:SetPoint("LEFT", 0, 0)
        row.rank:SetWidth(30)
        row.rank:SetJustifyH("RIGHT")
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", 40, 0)
        row.name:SetWidth(170)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.score = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.score:SetPoint("LEFT", 214, 0)
        row.score:SetWidth(80)
        row.score:SetJustifyH("RIGHT")
        row.heard = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.heard:SetPoint("LEFT", 304, 0)
        row.heard:SetWidth(72)
        row.heard:SetJustifyH("RIGHT")
        F.rows[i] = row
    end

    F.footer = F:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    F.footer:SetPoint("BOTTOM", 0, 34)
    F.note = F:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    F.note:SetPoint("BOTTOM", 0, 18)
    F.note:SetWidth(376)
    Loc:Bind(F.note, "lb.note")

    F.offset = 0
    F:SetScript("OnMouseWheel", function(self, delta)
        self.offset = self.offset - delta * 3
        LB:Refresh()
    end)
    F:SetScript("OnShow", function(self)
        -- Opens on our own row
        self.offset = nil
        LB:Refresh()
        -- Asks around for fresh scores (Network.lua, LEADERBOARD SWAPS); answers refresh it
        if TTS.Net and TTS.Net.BoardPoll then TTS.Net:BoardPoll() end
    end)
    if TTS.Sound and TTS.Sound.HookButtons then TTS.Sound:HookButtons(F) end
    return F
end

function LB:Refresh()
    local F = self.frame
    if not F then return end
    local list, now = self:List(), time()
    local myRank = 1
    for i, e in ipairs(list) do
        if e.me then myRank = i break end
    end
    F.mine:SetText(L("lb.yourRank", myRank, #list))

    local maxOffset = math.max(0, #list - ROWS)
    if not F.offset then
        -- Our row in view, near the middle when we're far down
        F.offset = myRank > ROWS and (myRank - math.floor(ROWS / 2)) or 0
    end
    F.offset = math.max(0, math.min(F.offset, maxOffset))

    for i, row in ipairs(F.rows) do
        local idx = F.offset + i
        local e = list[idx]
        if e then
            row.rank:SetText(idx)
            row.name:SetText(e.me and ("|cFFFFD200" .. e.name .. "|r") or e.name)
            row.score:SetText(TTS.ColoredScore and TTS:ColoredScore(e.score) or e.score)
            row.heard:SetText(e.me and "" or Ago(now - (e.at or now)))
            row.bg:SetShown(e.me or false)
            row:Show()
        else
            row:Hide()
        end
    end
    if #list > ROWS then
        F.footer:SetText(L("lb.showing", F.offset + 1, math.min(F.offset + ROWS, #list), #list))
    else
        F.footer:SetText("")
    end
end

-- Opens the window (built on first use) and returns it
function LB:Open()
    self.frame = self.frame or BuildWindow()
    self.frame:Show()
    return self.frame
end

function LB:Toggle()
    if self.frame and self.frame:IsShown() then self.frame:Hide() else self:Open() end
end
