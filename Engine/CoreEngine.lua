--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
TTS = TTS or {}
TTS.Engine = TTS.Engine or {
    inMatch = false,
    isMyTurn = false,
    isSolo = false,
    turn = 0,
    phase = "PREGAME",
    opponent = nil,
    landPlayedThisTurn = false,
    preventCombatDamage = false,
    cantBlockThisTurn = false,
    targeting = nil,
    blockingState = nil,
    stolenCreatures = {},

    localState = {
        life = 20,
        mana = { W = 0, U = 0, B = 0, R = 0, G = 0, C = 0 },
        deck = {},
        hand = {},
        field = {},
        graveyard = {},
        damageShield = 0,
        dots = {},
        hots = {}
    },

    remoteState = {
        life = 20,
        handCount = 0,
        hand = {},
        deck = {},
        mana = { W = 0, U = 0, B = 0, R = 0, G = 0, C = 0 },
        field = {},
        graveyard = {},
        damageShield = 0,
        dots = {},
        hots = {}
    }
}

local E = TTS.Engine
local L = TTS.L

function E:Log(msg, category)
    local prefix = "|cFFFFFF00[TTSE]|r "
    if category == "ACTION" then
        prefix = "|cFF00FF00[TTSE]|r "
    elseif category == "COMBAT" then
        prefix = "|cFFFF4444[TTSE]|r "
    elseif category == "MANA" then
        prefix = "|cFF66BBFF[TTSE]|r "
    elseif category == "ERROR" then
        prefix = "|cFFFF2222[TTSE]|r "
    elseif category == "SYSTEM" then
        prefix = "|cFFFFA500[TTSE]|r "
    end

    local formattedMsg = TTS.FormatSymbols and TTS:FormatSymbols(msg, 14) or msg
    local fullText = prefix .. formattedMsg

    -- While a card's effect resolves, its lines are kept for What Just Happened (CardLogic.lua)
    if self.effectCapture and category ~= "SYSTEM" then
        table.insert(self.effectCapture.lines, formattedMsg)
    end

    if TTS.MatchLog and TTS.MatchLog.AddMessage then
        TTS.MatchLog:AddMessage(fullText)
    else
        DEFAULT_CHAT_FRAME:AddMessage(fullText)
    end
end

function TTS:DeckCardCount(deck)
    local count = 0
    for _, qty in pairs(deck and deck.cards or {}) do count = count + qty end
    return count
end

-- 40-50 cards
function TTS:IsDeckPlayable(deck)
    local count = TTS:DeckCardCount(deck)
    return count >= 40 and count <= 50
end

function TTS:PlayableDeckCount()
    local n = 0
    for _, deck in pairs(TTS_SavedDecks or {}) do
        if TTS:IsDeckPlayable(deck) then n = n + 1 end
    end
    return n
end

-- The active deck (solo games, and the deck a PvP game is played with once picked)
function E:ValidateDeck()
    return TTS:IsDeckPlayable(TTS_SavedDecks and TTS_SavedDecks[TTS_ActiveDeckIndex])
end

-- PvP: the deck is picked when the game starts (UI\DeckPicker.lua), so any playable deck will do
function E:HasPlayableDeck()
    return TTS:PlayableDeckCount() > 0
end

-- =========================================================================
-- ATTACK ABILITY CHECK
-- =========================================================================
function E:CanCreatureAttack(perm)
    if not perm then return false end
    local card = TTS.Cards and TTS.Cards[perm.id]
    if not card or card.type ~= "Creature" then return false end

    if perm.tapped then return false end
    if perm.sick and not self:HasKeyword(perm, false, "haste") then return false end
    if card.defender then return false end

    return true
end

-- =========================================================================
-- MATCH COMPLETION & EMOTES
-- =========================================================================
-- A PvP result's chat emote, and the built-in emote that follows it (nil for none)
local function MatchEmote(outcome, opponentName, rating)
    local emoteText = L("emote." .. outcome, opponentName)
    -- A rated PvP result adds the new rating (PvPRecord.lua)
    if rating then emoteText = emoteText .. L("emote.rating", rating) end
    local followUp = nil
    if outcome == "won" then
        followUp = "CHEER"
    elseif outcome == "lost" or outcome == "conceded" then
        followUp = "CRY"
    end
    return emoteText, followUp
end

-- Sends a chat emote (unless skipChat: it has gone already) and its built-in emote, which
-- is played a moment later so it does not collide with the emote text
local function SendEmote(emoteText, followUp, skipChat)
    if not skipChat then TTS.Dialog:SendEmote(emoteText, nil, "matchResult") end
    TTS.Dialog:DoEmote(followUp, 0.5, "matchResult")
end

function E:PlayMatchEmote(outcome, opponentName, rating)
    SendEmote(MatchEmote(outcome, opponentName, rating))
end

-- Post-game popup: your result, then the opponent's ("Thrall wins!" / "Thrall loses!").
-- The emote is sent from the Accept click: a win often arrives as an
-- addon message, and the chat emote is blocked when no click is behind it.
-- Headline and opponent line per outcome: result.<outcome> / result.opponent.<outcome>
local RESULT_HEADLINES = { won = true, lost = true, conceded = true }
local RESULT_DELAY = 2.2   -- seconds a win or loss waits before its result shows (UI\TargetFX.lua's hits land)
local RESULT_SCALE = 1.6   -- the result popup is drawn this much larger (frame and fonts)

-- The result's emote: its chat text and the built-in emote after it (nil for none)
local function ResultEmote(data)
    if not data then return nil end
    -- No public emote for games against the AI, except for clearing a solo dungeon
    if not data.isSolo then return MatchEmote(data.outcome, data.opponent, data.rating) end
    if data.dungeon then return L("emote.dungeon", data.dungeon), "CHEER" end
    -- An NPC duel (SoloEncounters.lua), won or lost: "/e beat Old Man Heming at a game of
    -- Forever: CCG!" then a /cheer, or "/e lost a game ..." then a /cry
    if data.duel and RESULT_HEADLINES[data.outcome] then
        return L("emote.duel." .. data.outcome, data.duel), (data.outcome == "won") and "CHEER" or "CRY"
    end
    return nil
end

-- The addon's own dialog (UI\Dialog.lua)
TTS.Dialog:Register("TTS_MATCH_RESULT", {
    text = "%s\n\n%s",
    button1 = ACCEPT or "Accept",
    -- With the controller UI on, Accept is a secure macro button that sends this itself
    emote = function(data) return (ResultEmote(data)) end,
    emoteKind = "matchResult",
    OnAccept = function(self, data)
        local emoteText, followUp = ResultEmote(data)
        SendEmote(emoteText, followUp, TTS.Dialog:EmoteSent(self))
        -- Leave the final board (unless a new match has already started on it)
        if not E.inMatch then E:CloseMatchBoard() end
    end,
    -- A win's reward card shows in the board's preview while Accept is hovered (the button
    -- is shared by every popup, so it's hooked once and checks which popup it's on; the
    -- dialog's emote button lies over its Accept)
    OnShow = function(self)
        -- Popup frames are shared, so the scale is put back in OnHide
        self:SetScale(RESULT_SCALE)
        local btns = { self.button1 or (self.GetButton1 and self:GetButton1()) }
        if TTS.Dialog:IsDialog(self) then btns[#btns + 1] = TTS.Dialog.emoteButton end
        for _, btn in ipairs(btns) do
            btn.ttsDialog = self
            if not btn.ttsRewardHooked then
                btn.ttsRewardHooked = true
                btn:HookScript("OnEnter", function(b)
                    local d = b.ttsDialog
                    local card = d and d.which == "TTS_MATCH_RESULT" and d.data and d.data.rewardCard
                    local B = TTS.BoardFrame
                    if card and B and B.ShowRewardCard then B:ShowRewardCard(card) end
                end)
            end
        end
    end,
    OnHide = function(self)
        self:SetScale(1)
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = false,
    preferredIndex = 3,
})

-- Closes the post-match board and returns to the main window
function E:CloseMatchBoard()
    if TTS.BoardFrame and TTS.BoardFrame.CloseAfterMatch then
        TTS.BoardFrame:CloseAfterMatch()
        return
    end
    if TTS.BoardFrame then TTS.BoardFrame:Hide() end
    if TTS.BoardRestoreFrame then TTS.BoardRestoreFrame:Hide() end
    if TTS.MainFrame then
        TTS.MainFrame:Show()
        if TTS.MainFrame.UpdatePlayState then
            TTS.MainFrame:UpdatePlayState()
        end
    end
end

function E:EndMatch(outcome, reason)
    if not self.inMatch then return end
    local opponentName = self.opponent or L("side.opponentCap")

    -- Draw the final board state while still in the match (the board may be minimized),
    -- then freeze it there until the result popup is accepted
    local B = TTS.BoardFrame
    if B then
        if B:IsShown() then self:RefreshUI() else B:Show() end
    end
    self.inMatch = false
    self:ClearChoices()

    -- A finished dungeon can't be attempted again for an hour (SoloEncounters.lua)
    if self.isSolo and self.encounter and TTS.RecordEncounterAttempt then
        TTS:RecordEncounterAttempt(self.encounter)
    end

    -- A solo encounter win records progress and grants the encounter's reward card
    local rewardText, rewardCard, newRating
    if outcome == "won" and self.isSolo and self.encounter then
        local rewardId, copies, wasComplete = TTS:RecordEncounterWin(self.encounter)
        rewardCard = rewardId and TTS.Cards[rewardId]
        if rewardCard then
            rewardText = "\n\n" .. L(wasComplete and "result.rewardComplete" or "result.reward", TTS:CardName(rewardCard), copies)
            self:Log(L("log.rewardEarned", TTS:CardName(rewardCard), copies), "SYSTEM")
        end
    end

    -- The Daily challenge and Endless runs (Systems\Daily.lua, Systems\Endless.lua) handle their
    -- own result, won or not: a pack, the run going on or ending. They return a result line.
    if self.isSolo and self.encounter then
        local kind = self.encounter.kind
        local handler = (kind == "daily" and TTS.Daily) or (kind == "endless" and TTS.Endless) or nil
        if handler and handler.OnMatchEnd then
            local ok, line = pcall(handler.OnMatchEnd, handler, self.encounter, outcome)
            if not ok then
                local handlerFn = geterrorhandler and geterrorhandler()
                if handlerFn then pcall(handlerFn, line) end
            elseif line then rewardText = (rewardText or "") .. "\n\n" .. line end
        end
    end

    -- A finished PvP game moves the rating and record (PvPRecord.lua). Conceding to an
    -- opponent who has gone quiet is a disconnect, which counts for nobody.
    if not self.isSolo and self.opponent and TTS.PvP then
        local quiet = (GetTime() - (self.opponentHeardAt or 0)) >= TTS.PvP.QUIET_SECONDS
        local delta, why = TTS.PvP:RecordResult(self.opponent, self.opponentPvP, outcome, quiet)
        local line = (delta or why) and TTS.PvP:ResultText(delta, why)
        if line then rewardText = (rewardText or "") .. "\n\n" .. line end
        if delta and delta ~= 0 then newRating = TTS.PvP:Get() end
        -- The day's first finished game gives an hour of better card drops (Campfire.lua)
        if TTS.Campfire and (outcome == "won" or outcome == "lost" or outcome == "conceded") and why ~= "disconnect" then
            TTS.Campfire:MatchFinished()
        end
    end

    local headline = outcome and RESULT_HEADLINES[outcome] and L("result." .. outcome)
    local showResult
    if outcome and opponentName ~= "" then
        if headline then
            -- A won solo dungeon is announced with an emote when the popup is accepted
            local dungeon = outcome == "won" and self.isSolo and TTS:IsInstanceEncounter(self.encounter)
                and TTS:EncounterName(self.encounter) or nil
            local isSolo = self.isSolo
            -- An NPC duel is announced with an emote either way (named after the NPC)
            local duel = self.isSolo and self.encounter and self.encounter.kind == "duel" and opponentName or nil
            showResult = function()
                local dialog = TTS.Dialog:Popup("TTS_MATCH_RESULT", headline, L("result.opponent." .. outcome, opponentName) .. (rewardText or ""),
                    { outcome = outcome, opponent = opponentName, isSolo = isSolo, dungeon = dungeon, duel = duel, rewardCard = rewardCard, rating = newRating })
                -- In the middle of the board, not at the top of the screen with the other popups
                if dialog and dialog.SetPoint then
                    local anchor = (B and B:IsShown()) and B or UIParent
                    dialog:ClearAllPoints()
                    dialog:SetPoint("CENTER", anchor, "CENTER", 0, 0)
                end
                if rewardCard and B and B.ShowRewardCard then B:ShowRewardCard(rewardCard) end
                if B and B.ShowMatchResult then B:ShowMatchResult(headline) end
                -- A fanfare for a win, a quest-failed sting for a loss (conceding is one)
                self:CallSound("PlayUI", outcome == "won" and "victory" or "defeat")
            end
        else
            if not self.isSolo then self:PlayMatchEmote(outcome, opponentName, newRating) end
        end
    end

    self:Log(L("log.matchEnded", L("outcome." .. outcome), reason or ""), "SYSTEM")

    if showResult and B and B.ShowMatchResult then
        -- A win or loss lets the final blow's animations (damage numbers, deaths) play out first;
        -- dropped if another match has started by then
        local delay = (outcome == "won" or outcome == "lost") and RESULT_DELAY or 0
        if delay > 0 and C_Timer then
            C_Timer.After(delay, function()
                if not self.inMatch then showResult() end
            end)
        else
            showResult()
        end
    else
        -- No result popup to accept (e.g. a cancelled setup): leave the board straight away
        if showResult then showResult() end
        self:CloseMatchBoard()
    end
end

function E:WinMatch(reason)
    self:EndMatch("won", reason or L("end.victory"))
end

function E:LoseMatch(reason)
    if not self.isSolo and self.opponent then
        TTS.Net:Send(self.opponent, "ACTION:DEFEATED")
    end
    self:EndMatch("lost", reason or L("end.defeat"))
end

function E:ConcedeMatch()
    if not self.isSolo and self.opponent then
        TTS.Net:Send(self.opponent, "ACTION:CONCEDE")
    end
    self:EndMatch("conceded", L("end.conceded"))
end

-- The addon's own dialog (UI\Dialog.lua)
TTS.Dialog:Register("TTS_CONCEDE", {
    text = "%s",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function() if E.inMatch then E:ConcedeMatch() end end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
})

-- The board's Concede button asks first
function E:ConfirmConcede()
    if not self.inMatch then return end
    TTS.Dialog:Popup("TTS_CONCEDE", L("board.concedeConfirm"))
end

-- =========================================================================
-- DISPLAY HOOKS
-- The UI wraps engine functions to show what they do. E:HookDisplay runs that code around
-- the engine's own in pcall, so a display error is reported (the usual error popup) but
-- can never stop, repeat or change the game itself, which would desync a PvP match.
--   before(self, ...) runs first; what it returns is handed on as state
--   after(state, self, results, ...) runs last; results = the engine function's returns
-- after is skipped when before failed (its state would be missing).
-- =========================================================================
local function Pack(...) return { n = select("#", ...), ... } end

local function DisplayError(err)
    local handler = geterrorhandler and geterrorhandler()
    if handler then pcall(handler, err) end
end

function E:HookDisplay(name, before, after)
    local orig = self[name]
    if type(orig) ~= "function" then return end
    self[name] = function(eng, ...)
        local ok, state = true, nil
        if before then
            ok, state = pcall(before, eng, ...)
            if not ok then DisplayError(state) end
        end
        local results = Pack(orig(eng, ...))
        if after and ok then
            local okAfter, err = pcall(after, state, eng, results, ...)
            if not okAfter then DisplayError(err) end
        end
        return unpack(results, 1, results.n)
    end
end

-- Sounds are display too, called the same way: E:CallSound("QueueCreature", "death", id)
-- runs a TTS.Sound method, E:CallDisplay("PlaySpellCastSound", card) one of the engine's
-- own sound functions. A sound error is reported but never stops the game.
function E:CallSound(method, ...)
    local S = TTS.Sound
    if not (S and S[method]) then return end
    local ok, err = pcall(S[method], S, ...)
    if not ok then DisplayError(err) end
end

function E:CallDisplay(name, ...)
    local ok, err = pcall(self[name], self, ...)
    if not ok then DisplayError(err) end
end

-- =========================================================================
-- DAMAGE & LIFE
-- =========================================================================
-- PvP: the opponent's damage shield lives on their client; ours keeps a copy
-- (remoteState.mirror.shield, replaced whenever they send ACTION:EFFECTS). Uses up to amount
-- of it, as their client will, and returns how much it prevented.
function E:UseOpponentShield(amount)
    local m = self.remoteState.mirror
    local prevented = math.min(amount, m and m.shield or 0)
    if prevented > 0 then
        m.shield = m.shield - prevented
        self:Log(L("log.shieldPrevented", prevented, self.opponent), "ACTION")
    end
    return prevented
end

function E:DamagePlayer(isRemote, amount, reason)
    if amount <= 0 then return end
    -- Mirroring the PvP opponent's play (CardLogic.lua, E:RunMirrored): their client sends
    -- damage to us itself, and handles their own shield and defeat; we only track their life.
    if self.mirroring then
        if not isRemote then return end
        amount = amount - self:UseOpponentShield(amount)
        if amount <= 0 then return end
        self.remoteState.life = self.remoteState.life - amount
        self:Log(L("log.oppTookDamage", self.opponent, amount, TTS:ReasonText(reason) or L("reason.effect"), self.remoteState.life), "COMBAT")
        self:RefreshUI()
        return
    end
    local targetState = isRemote and self.remoteState or self.localState

    if (targetState.damageShield or 0) > 0 then
        local prevented = math.min(amount, targetState.damageShield)
        targetState.damageShield = targetState.damageShield - prevented
        amount = amount - prevented
        self:Log(L("log.shieldPrevented", prevented, isRemote and self.opponent or L("side.you")), "ACTION")
        self:SyncEffects()
        if amount <= 0 then
            self:RefreshUI()
            return
        end
    end

    if isRemote then
        if not self.isSolo then
            -- Their client applies their own damage shield to the full amount we send; our copy
            -- of their life has to take the same shield off, or the two clients' life totals drift
            -- apart (one side could see a win the other never had)
            TTS.Net:Send(self.opponent, string.format("ACTION:DAMAGE:%d:%s", amount, reason or "Damage"))
            amount = amount - self:UseOpponentShield(amount)
            if amount <= 0 then
                self:RefreshUI()
                return
            end
        end
        self.remoteState.life = self.remoteState.life - amount
        self:Log(L("log.dealtToOpp", amount, self.opponent, TTS:ReasonText(reason) or L("reason.effect"), self.remoteState.life), "COMBAT")
        if self.remoteState.life <= 0 then
            self:WinMatch(L("end.oppDefeated", self.opponent))
        end
    else
        self.localState.life = self.localState.life - amount
        self:Log(L("log.tookDamage", amount, TTS:ReasonText(reason) or L("reason.damage"), self.localState.life), "COMBAT")
        if self.localState.life <= 0 then
            self:LoseMatch(L("end.zeroLife"))
        end
    end
    self:RefreshUI()
end

-- Damage marked on creatures wears off at the end of every turn (both sides of the board)
function E:ClearCreatureDamage()
    for _, field in ipairs({ self.localState.field, self.remoteState.field }) do
        for _, perm in ipairs(field) do
            perm.damage = 0
        end
    end
end

-- =========================================================================
-- MANA SYSTEM
-- Both functions work for either side's pool (isRemote = the opponent / AI).
-- =========================================================================
local MANA_COLORS = { "W", "U", "B", "R", "G" }

-- What a cost string asks for: { W, U, B, R, G, Generic }
function E:ParseCost(costString)
    local req = { W = 0, U = 0, B = 0, R = 0, G = 0, Generic = 0 }
    for pip in string.gmatch(costString or "", "{(%w+)}") do
        if tonumber(pip) then
            req.Generic = req.Generic + tonumber(pip)
        elseif pip ~= "X" and req[pip] then
            req[pip] = req[pip] + 1
        end
    end
    return req
end

function E:CanPayMana(costString, isRemote)
    if not costString or costString == "" then return true end
    local pool = (isRemote and self.remoteState or self.localState).mana
    local req = self:ParseCost(costString)

    local totalRemaining = 0
    for _, col in ipairs(MANA_COLORS) do
        if (pool[col] or 0) < req[col] then return false end
        totalRemaining = totalRemaining + ((pool[col] or 0) - req[col])
    end
    return totalRemaining >= req.Generic
end

function E:PayMana(costString, isRemote)
    if not self:CanPayMana(costString, isRemote) then return false end
    if not costString or costString == "" then return true end
    local pool = (isRemote and self.remoteState or self.localState).mana
    local req = self:ParseCost(costString)

    for _, col in ipairs(MANA_COLORS) do
        pool[col] = (pool[col] or 0) - req[col]
    end
    local genToPay = req.Generic
    for _, col in ipairs(MANA_COLORS) do
        while (pool[col] or 0) > 0 and genToPay > 0 do
            pool[col] = pool[col] - 1
            genToPay = genToPay - 1
        end
    end
    return true
end

-- =========================================================================
-- PRAYERS AS MANA
-- Untapped prayers count as mana a side could make. The AI always pays this way;
-- the player does when auto-pay is ticked on the board.
-- =========================================================================

-- The colours a prayer can make: { "W" }, or both colours of a dual prayer (colors = { "W", "R" })
function E:ManaColorsOf(card)
    return (card and card.colors) or { card and card.color }
end

-- One side's untapped prayers: basics by colour { W = { perm, ... }, ... }, the prayers
-- that make one of two colours (duals), and those that make both at once when another
-- untapped prayer is tapped with them (doubles, card.makesBoth), or on their own
-- (card.noPartner too)
function E:UntappedLands(isRemote)
    local lands = { W = {}, U = {}, B = {}, R = {}, G = {} }
    local duals, doubles = {}, {}
    for _, perm in ipairs((isRemote and self.remoteState or self.localState).field) do
        local card = TTS.Cards[perm.id]
        if card and card.type == "Land" and not perm.tapped then
            if card.manaBurst then
                -- A one-shot prayer (Black Lotus) is only ever used on purpose: never auto-paid
            elseif card.makesBoth then
                table.insert(doubles, perm)
            elseif card.colors then
                table.insert(duals, perm)
            elseif lands[card.color] then
                table.insert(lands[card.color], perm)
            end
        end
    end
    return lands, duals, doubles
end

-- Whether a prayer can be tapped as a double prayer's partner: not one that uses itself up,
-- as it would lose a use without making any mana
function E:CanPartnerDouble(card)
    return card and card.type == "Land" and not card.deplete and not card.manaBurst and true or false
end

-- The other untapped prayers that could be tapped with a double prayer (perm)
function E:DoublePartners(perm, isRemote)
    local list = {}
    for i, p in ipairs((isRemote and self.remoteState or self.localState).field) do
        local c = TTS.Cards[p.id]
        if p ~= perm and self:CanPartnerDouble(c) and not p.tapped then table.insert(list, i) end
    end
    return list
end

-- The colour of pool mana a double prayer's (1) is paid with instead of a partner: want if
-- the pool has it, else one of the prayer's own colours (it comes straight back), else
-- whichever the pool has most of. nil when the pool is empty.
function E:DoublePoolColor(card, pool, want)
    if want and (pool[want] or 0) > 0 then return want end
    for _, col in ipairs(card.colors) do
        if (pool[col] or 0) > 0 then return col end
    end
    local best
    for _, col in ipairs(MANA_COLORS) do
        if (pool[col] or 0) > 0 and (not best or pool[col] > pool[best]) then best = col end
    end
    return best
end

local BasePlan

-- Which prayers to tap (and the colour each makes) to pay costString, using mana already
-- in the pool first. Returns the prayers in tap order, the colour of each
-- (colorOf[perm]; "BOTH" for a double prayer), whether that pays the whole cost, and for
-- each double prayer the other prayer tapped with it, or the colour of pool mana spent on
-- it instead (partnerOf[perm]); nothing is tapped yet.
-- Double prayers are tried with each possible partner and pool colour, keeping the plan
-- that pays using up the fewest Deplete uses, then with the fewest prayers tapped.
function E:PlanLandTaps(costString, isRemote)
    local req = self:ParseCost(costString)
    local lands, duals, doubles = self:UntappedLands(isRemote)
    -- Copies of one card next to each other, so identical ones are only tried once (Try)
    table.sort(doubles, function(a, b) return a.id < b.id end)
    local mana = (isRemote and self.remoteState or self.localState).mana
    local pool = {}
    for _, col in ipairs(MANA_COLORS) do pool[col] = mana[col] or 0 end

    -- Shallow copies (the prayers themselves stay the same tables)
    local function Copy(t)
        local c = {}
        for k, v in pairs(t) do c[k] = v end
        return c
    end
    local function CopyLands(t)
        local c = {}
        for col, list in pairs(t) do c[col] = { unpack(list) } end
        return c
    end
    local function Remove(list, perm)
        for i, p in ipairs(list) do if p == perm then table.remove(list, i); return true end end
    end

    local best
    local function Consider(plan, colorOf, pays, partnerOf, used, spent)
        local taps = #plan
        for _, p in pairs(partnerOf) do
            if type(p) == "table" then taps = taps + 1 end
        end
        if not best or (pays and not best.pays) or (pays == best.pays and (spent < best.spent
            or (spent == best.spent and (taps < best.taps or (taps == best.taps and used < best.used))))) then
            best = { plan = plan, colorOf = colorOf, pays = pays, partnerOf = partnerOf, taps = taps, used = used, spent = spent }
        end
    end

    -- doubles[i..]: skip it, or tap it with each prayer still free
    -- (spent: how many Deplete uses the plan so far costs)
    local function Try(i, lands, duals, doubles, pool, front, partnerOf, used, spent)
        if i > #doubles then
            local plan, colorOf, pays = BasePlan(self, req, CopyLands(lands), { unpack(duals) }, Copy(pool))
            local full, colors = {}, {}
            for _, p in ipairs(front) do table.insert(full, p); colors[p] = "BOTH" end
            for _, p in ipairs(plan) do table.insert(full, p); colors[p] = colorOf[p] end
            Consider(full, colors, pays, partnerOf, used, spent)
            return
        end
        local d = doubles[i]
        Try(i + 1, lands, duals, doubles, pool, front, partnerOf, used, spent)   -- not used
        if d.planPartner then return end   -- already the partner of an earlier double
        local c = TTS.Cards[d.id]
        if c.noPartner then
            -- Identical copies are interchangeable: only use this one if the one before it is used
            local prev = doubles[i - 1]
            if prev and prev.id == d.id and not Remove({ unpack(front) }, prev) then return end
            -- Both colours on its own
            local p2, f2 = Copy(pool), { unpack(front) }
            p2[c.colors[1]] = p2[c.colors[1]] + 1
            p2[c.colors[2]] = p2[c.colors[2]] + 1
            table.insert(f2, d)
            Try(i + 1, lands, duals, doubles, p2, f2, partnerOf, used + 1, spent + (c.deplete and 1 or 0))
            return
        end
        -- Its (1) paid from the pool (its own colours first: they come straight back)
        local poolCols = { c.colors[1], c.colors[2] }
        for _, col in ipairs(MANA_COLORS) do
            if col ~= c.colors[1] and col ~= c.colors[2] then table.insert(poolCols, col) end
        end
        for _, col in ipairs(poolCols) do
            if pool[col] > 0 then
                local p2, f2, po2 = Copy(pool), { unpack(front) }, Copy(partnerOf)
                p2[col] = p2[col] - 1
                p2[c.colors[1]] = p2[c.colors[1]] + 1
                p2[c.colors[2]] = p2[c.colors[2]] + 1
                table.insert(f2, d)
                po2[d] = col
                Try(i + 1, lands, duals, doubles, p2, f2, po2, used + 1, spent)
            end
        end
        local partners = {}
        for _, col in ipairs(MANA_COLORS) do
            if lands[col][1] then table.insert(partners, lands[col][1]) end   -- one of each colour is enough
        end
        for _, p in ipairs(duals) do table.insert(partners, p) end
        for j = i + 1, #doubles do
            if self:CanPartnerDouble(TTS.Cards[doubles[j].id]) then table.insert(partners, doubles[j]) end
        end
        for _, p in ipairs(partners) do
            local l2, d2, p2 = CopyLands(lands), { unpack(duals) }, Copy(pool)
            local card = TTS.Cards[p.id]
            if not (card.colors and not card.makesBoth and Remove(d2, p)) then
                Remove(l2[card.color] or {}, p)
            end
            p2[c.colors[1]] = p2[c.colors[1]] + 1
            p2[c.colors[2]] = p2[c.colors[2]] + 1
            local f2 = { unpack(front) }
            table.insert(f2, d)
            local po2 = Copy(partnerOf)
            po2[d] = p
            if card.makesBoth then p.planPartner = true end
            Try(i + 1, l2, d2, doubles, p2, f2, po2, used + 1, spent)
            p.planPartner = nil
        end
    end
    Try(1, lands, duals, doubles, pool, {}, {}, 0, 0)
    return best.plan, best.colorOf, best.pays, best.partnerOf
end

-- Taps for costString from basics and duals only (see E:PlanLandTaps); lands, duals and
-- pool are the caller's copies and get used up
BasePlan = function(self, req, lands, duals, pool)
    local plan, colorOf = {}, {}

    local function Tap(perm, col)
        table.insert(plan, perm)
        colorOf[perm] = col
        pool[col] = pool[col] + 1
    end

    -- Coloured pips: basics first, then the dual prayers
    local short = {}
    for _, col in ipairs(MANA_COLORS) do
        while pool[col] < req[col] and #lands[col] > 0 do Tap(table.remove(lands[col]), col) end
        for _ = 1, req[col] - pool[col] do table.insert(short, col) end
    end
    -- Each pip still short goes to a dual prayer that makes its colour (a small search,
    -- so a W/R prayer is kept for the W when another dual can make the R)
    local used = {}
    local function Assign(k)
        if k > #short then return true end
        for _, perm in ipairs(duals) do
            if not used[perm] then
                for _, c in ipairs(self:ManaColorsOf(TTS.Cards[perm.id])) do
                    if c == short[k] then
                        used[perm] = c
                        if Assign(k + 1) then return true end
                        used[perm] = nil
                        break
                    end
                end
            end
        end
        return false
    end
    local paysColours = Assign(1)
    if paysColours then
        for _, perm in ipairs(duals) do
            if used[perm] then Tap(perm, used[perm]) end
        end
    end

    -- Then generic: spare pool mana first, then basics of the colour there are most of,
    -- then dual prayers
    local spare = 0
    for _, col in ipairs(MANA_COLORS) do
        spare = spare + math.max(0, pool[col] - req[col])
    end
    local need = req.Generic - spare
    while need > 0 do
        local best
        for _, col in ipairs(MANA_COLORS) do
            if #lands[col] > 0 and (not best or #lands[col] > #lands[best]) then best = col end
        end
        if best then
            Tap(table.remove(lands[best]), best)
        else
            local perm
            for _, d in ipairs(duals) do
                if not colorOf[d] then perm = d; break end
            end
            if not perm then break end
            Tap(perm, self:ManaColorsOf(TTS.Cards[perm.id])[1])
        end
        need = need - 1
    end
    return plan, colorOf, paysColours and need <= 0
end

-- True if the mana pool plus untapped prayers could pay costString
function E:CanAffordWithLands(costString, isRemote)
    local _, _, pays = self:PlanLandTaps(costString, isRemote)
    return pays
end

function E:AutoPayEnabled()
    return TTS.Options and TTS.Options:Get("autoPayMana") ~= false
end

function E:AutoPassEnabled()
    return TTS.Options and TTS.Options:Get("autoPassBlocks") ~= false
end

-- The player's affordability check: the pool alone, or the pool plus untapped prayers with auto-pay
function E:CanPayManaAuto(costString)
    if self:CanPayMana(costString) then return true end
    return self:AutoPayEnabled() and self:CanAffordWithLands(costString, false)
end

-- With auto-pay on, taps the player's prayers the pool is short of for costString,
-- the same way clicking them would (each tap is sent to the opponent).
-- Called before a play's undo snapshot, so both clients save the prayers tapped.
function E:AutoPayMana(costString)
    if not costString or costString == "" or self:CanPayMana(costString) then return end
    if not (self:AutoPayEnabled() and self:CanAffordWithLands(costString, false)) then return end
    local plan, colorOf, _, partnerOf = self:PlanLandTaps(costString, false)
    local function IndexOf(perm)
        for i, p in ipairs(self.localState.field) do
            if p == perm then return i end
        end
    end
    for _, perm in ipairs(plan) do
        local i = IndexOf(perm)
        if i then
            local partner = partnerOf[perm]
            if type(partner) == "string" then
                self:TapCard(i, partner)   -- a double prayer paid from the pool: the colour to spend
            else
                self:TapCard(i, colorOf[perm], partner and IndexOf(partner))
            end
        end
    end
end

-- =========================================================================
-- TURN & PHASE MANAGEMENT
-- =========================================================================

-- "Your turn" alert. Uses the ready-check chime on the Master channel so it is
-- heard even with effects turned down; respects the Sounds checkbox and the
-- "Your-turn alert" option.
local function TurnSound()
    if not (TTS.Sound and TTS.Sound:IsOn("turn")) then return end
    if SOUNDKIT then
        pcall(PlaySound, 31584, "Master")
    else
        pcall(PlaySound, 31584)
    end
end

local function PlayTurnSound()
    local ok, err = pcall(TurnSound)
    if not ok then DisplayError(err) end
end

-- Phase shown while the solo opponent takes its turn
local AI_TURN_PHASE = "WAITING (Opponent's Turn)"
E.AI_TURN_PHASE = AI_TURN_PHASE

function E:CancelTargeting()
    if self.targeting then
        self:Log(L("log.targetingCancelled"), "SYSTEM")
        self.targeting = nil
        self:RefreshUI()
    end
end

function E:NextPhase()
    if self.phase == "COMBAT_BLOCK" and self.blockingState then
        local bs = self.blockingState
        if bs.isRemoteAttacking then
            if self.isSolo then
                -- The AI has no button to click: resolve right away
                self:AIOrderDamage(bs)
                self:ResolveCombatDamage()
            elseif not bs.attacksDone then
                -- More ATTACK messages may still be on their way
                self:Log(L("err.stillDeclaring", self.opponent), "ERROR")
            elseif not bs.blocksDeclared and next(bs.blocks) == nil then
                -- No blocks to show the attacker: resolve on both clients straight away
                bs.selectedBlocker = nil
                TTS.Net:SendCombatResolution(self.opponent)
                self:ResolveCombatDamage()
            elseif not bs.blocksDeclared then
                -- Defending: send our blocks and hand control back to the attacker
                bs.selectedBlocker = nil
                TTS.Net:SendBlocks(self.opponent, self:BlockPairs(bs))
                bs.blocksDeclared = true
                self:Log(L("log.blocksDeclaredWait"), "SYSTEM")
                self:RefreshUI()
            end
        elseif bs.blocksDeclared then
            -- Attacking: blocks are in and reviewed. An attacker blocked by several creatures
            -- (Support) first picks the order its damage goes in; then combat resolves on
            -- both clients. Pressed again while that pick is open, it waits for it (rather
            -- than starting the pick over).
            if TTS.Choice and TTS.Choice.IsOpen and TTS.Choice:IsOpen() then return end
            if self:ChooseDamageOrders(bs, function()
                if self.blockingState == bs and self.phase == "COMBAT_BLOCK" then self:NextPhase() end
            end) then return end
            if not self.isSolo then
                TTS.Net:SendCombatResolution(self.opponent, bs.damageOrder)
            end
            self:ResolveCombatDamage()
        end
        return
    end

    if not self.isMyTurn then return end
    if self:UndoBlocksAction() then return end
    self:CancelTargeting()

    if self.phase == "MAIN1" then
        self:SetPhase("COMBAT_ATTACK")
        self.blockingState = { attackers = {}, blocks = {}, isRemoteAttacking = false }
        self:Log(L("log.combatPhase"), "SYSTEM")

    elseif self.phase == "COMBAT_ATTACK" then
        -- Herod attacks each combat if able. Not if he already is: a Vigilant one attacks
        -- untapped, and clicking him again would take his attack back.
        for i, perm in ipairs(self.localState.field) do
            if not perm.tapped and not perm.sick and not perm.isAttacking and perm.id == "BOSS11" then
                self:TapCard(i)
            end
        end

        if self.blockingState and #self.blockingState.attackers > 0 then
            -- Commit to Attacks: Aggro happens and the opponent is told of every attacker
            self:CommitAttackers()
            self:SetPhase("COMBAT_BLOCK")
            if self.isSolo then
                -- The AI's Traps first: they can leave no attack to block (Traps.lua)
                if not self:TriggerAttackTraps(true) then return end
                self:AIAssignBlocks()
                if next(self.blockingState.blocks) == nil then
                    -- Nothing blocked, so there are no blocks to review: resolve right away
                    self:Log(L("log.oppNoBlockers", self.opponent), "SYSTEM")
                    self:ResolveCombatDamage()
                    return
                end
                self.blockingState.blocksDeclared = true
                self:Log(L("log.oppBlockers", self.opponent), "SYSTEM")
            else
                -- The complete attacker list was sent atomically by CommitAttackers.
                self:Log(L("log.waitBlockers"), "SYSTEM")
            end
        else
            self.blockingState = nil
            self:SetPhase("MAIN2")
            self:Log(L("log.noAttackers"), "SYSTEM")
            -- Commit & End Turn with every attacker gone meanwhile: the turn still ends
            self:TryEndAfterCombat()
        end

    elseif self.phase == "MAIN2" then
        self:EndTurn()
    end
    self:RefreshUI()
end

-- While our attack waits on blocks (or on our Resolve), End Turn instead asks for the turn
-- to end as soon as combat is over; a second click takes that back.
function E:ToggleEndAfterCombat()
    self.endAfterCombat = not self.endAfterCombat or nil
    self:Log(L(self.endAfterCombat and "log.endAfterCombat" or "log.endAfterCombatOff"), "SYSTEM")
    self:RefreshUI()
end

-- Ends the turn asked for during combat, once combat and any choices it brought are done
function E:TryEndAfterCombat()
    if not self.endAfterCombat then return end
    if not (self.inMatch and self.isMyTurn and self.phase == "MAIN2") then return end
    if self.pendingDiscard or self:HasPendingChoice() or self.targeting then return end
    self.endAfterCombat = nil
    self:EndTurn()
end

-- Seconds the blocks stay on the board (arrows and skulls) before a turn set to end after
-- combat resolves them, so the player still sees who blocked what
local AUTO_RESOLVE_DELAY = 1

-- Our attack's blocks are in and the turn is set to end after combat: show them, then
-- resolve (unless the player resolved, cancelled End Turn After Combat, or the match ended)
function E:ResolveAfterCombatSoon()
    local bs = self.blockingState
    self:RefreshUI()
    TTS:SafeAfter(AUTO_RESOLVE_DELAY, function()
        if self.inMatch and self.isMyTurn and self.endAfterCombat and self.phase == "COMBAT_BLOCK"
            and self.blockingState == bs and bs.blocksDeclared and not bs.isRemoteAttacking then
            self:NextPhase()
        end
    end)
end

-- True when one of our creatures could legally block one of the opponent's attackers
function E:CanBlockAny(bs)
    if self.cantBlockThisTurn then return false end
    for _, atkIdx in ipairs(bs.attackers) do
        local atk = self.remoteState.field[atkIdx]
        if atk and atk.isAttacking then
            for _, blk in ipairs(self.localState.field) do
                if self:AICanBlock(atk, true, blk, false) then return true end
            end
        end
    end
    return false
end

-- Seconds the incoming attack stays on the board before we pass on blocks we can't make
local AUTO_PASS_BLOCK_DELAY = 1

-- The opponent's attack is fully declared: with nothing able to block it, pass on blocks
-- after a moment (unless the board has changed, the player is mid-choice or targeting, or
-- the board's Auto-pass checkbox has been unticked meanwhile)
function E:AutoPassBlocksSoon()
    local bs = self.blockingState
    if not (bs and bs.isRemoteAttacking) or not self:AutoPassEnabled() or self:CanBlockAny(bs) then return end
    TTS:SafeAfter(AUTO_PASS_BLOCK_DELAY, function()
        if self.inMatch and self.phase == "COMBAT_BLOCK" and self.blockingState == bs and self:AutoPassEnabled()
            and not bs.blocksDeclared and next(bs.blocks) == nil and (self.isSolo or bs.attacksDone)
            and not self.targeting and not self:HasPendingChoice() and not self:CanBlockAny(bs) then
            self:NextPhase()
        end
    end)
end

-- Commit to Attacks & End Turn (the End Turn button once attackers are declared): the attack
-- goes in and the turn ends as soon as combat is over, with the blocks resolved shortly after
-- they are in instead of waiting for a review
function E:CommitAttacksAndEndTurn()
    local bs = self.blockingState
    if not (self.isMyTurn and self.phase == "COMBAT_ATTACK" and bs and #bs.attackers > 0) then return end
    self.endAfterCombat = true
    self:Log(L("log.endAfterCombat"), "SYSTEM")
    self:NextPhase()
    -- Solo: the AI's blocks are already in (PvP: when BLOCKS_DECLARED arrives, Network.lua)
    bs = self.blockingState
    if self.endAfterCombat and self.isMyTurn and self.phase == "COMBAT_BLOCK" and bs and bs.blocksDeclared
        and not bs.isRemoteAttacking then
        self:ResolveAfterCombatSoon()
    end
end

function E:EndTurn()
    -- Defending: End Turn sends our blocks on, as Next Phase does (both read "Damage" next)
    local defending = self.blockingState
    if self.phase == "COMBAT_BLOCK" and defending and defending.isRemoteAttacking
        and not defending.blocksDeclared then
        self:NextPhase()
        return
    end
    if not self.isMyTurn then return end
    if self:UndoBlocksAction() then return end
    -- A choice still open (e.g. a discard) would be made after the turn has passed: the
    -- opponent's client could already have moved on (an undo there drops it), so finish it first
    if self:HasPendingChoice() then
        self:Log(L("undo.choice"), "ERROR")
        return
    end
    local bs = self.blockingState
    if self.phase == "COMBAT_ATTACK" and bs and #bs.attackers > 0 then
        self:CommitAttacksAndEndTurn()
        return
    end
    -- Our attack is still being blocked or resolved: end the turn once it's over. With the
    -- blocks already in, that means resolving combat now (TryEndAfterCombat then ends the turn).
    if self.phase == "COMBAT_BLOCK" and bs and not bs.isRemoteAttacking then
        if bs.blocksDeclared then
            self.endAfterCombat = true
            self:NextPhase()
        else
            self:ToggleEndAfterCombat()
        end
        return
    end
    -- Declared attackers have to be resolved first
    if self.phase == "COMBAT_BLOCK" or (self.blockingState and #(self.blockingState.attackers or {}) > 0) then
        self:Log(L("err.finishCombat"), "ERROR")
        return
    end
    self.endAfterCombat = nil

    -- Herod attacks each combat if able: the turn can't end before combat while he could.
    -- After combat (Main 2) there is no combat left for him, e.g. cast there with Quick.
    for _, perm in ipairs(self.localState.field) do
        local mustAttack = (perm.id == "BOSS11") and self.phase ~= "MAIN2"
        if mustAttack and not perm.hasAttackedThisTurn and self:CanCreatureAttack(perm) then
            local card = TTS.Cards[perm.id]
            local cName = card and TTS:CardName(card) or perm.id
            self:Log(L("err.mustAttack", cName), "ERROR")
            return
        end
    end

    self.isMyTurn = false
    self:CloseMulligan()
    self:CancelTargeting()
    self:EndTurnCleanup(false)

    self:Log(L("log.endedTurn"), "SYSTEM")

    if self.isSolo then
        self:SetPhase(AI_TURN_PHASE)
        self:RefreshUI()
        TTS:SafeAfter(1.0, function()
            if not E.inMatch or not E.isSolo then return end
            E:AITakeTurn()
        end)
    else
        self:SetPhase("WAITING")
        TTS.Net:Send(self.opponent, "ACTION:END_TURN")
        -- Their turn starts now: untap their side (frozen creatures stay tapped), tick the
        -- effects we mirrored onto their creatures, and count their draw
        if not self:BeginTurn(true) then return end
        self:RefreshUI()
    end
end

-- Untaps one side's permanents (a frozen permanent stays tapped once) and clears summoning sickness
function E:UntapSide(isRemote)
    for _, perm in ipairs((isRemote and self.remoteState or self.localState).field) do
        perm.sick = false
        perm.isAttacking = nil
        perm.hasAttackedThisTurn = nil
        perm.blockedThisCombat = nil
        perm.workshopUsed = nil
        if perm.freezeUntap then
            perm.freezeUntap = false
        else
            perm.tapped = false
        end
    end
end

-- Start of a turn for either side: untap, tick that side's over-time effects, draw.
-- Returns false if the match ended along the way.
function E:BeginTurn(isRemote)
    local st = isRemote and self.remoteState or self.localState
    self.blockingState = nil
    self.cantBlockThisTurn = false
    self.preventCombatDamage = false
    if isRemote then
        self.remoteLandPlayed = false
        self.remoteTurns = (self.remoteTurns or 0) + 1
    else
        self.landPlayedThisTurn = false
        self:CloseMulligan()
    end

    self:UntapSide(isRemote)
    st.mana = { W = 0, U = 0, B = 0, R = 0, G = 0, C = 0 }

    -- Creatures that die at the start of their controller's turn (diesAtTurnStart, e.g.
    -- Leeroy Jenkins). Both clients run BeginTurn for both sides, so PvP stays in step.
    local doomed = {}
    for _, perm in ipairs(st.field) do
        local c = TTS.Cards[perm.id]
        if c and c.diesAtTurnStart then table.insert(doomed, perm) end
    end
    for _, perm in ipairs(doomed) do
        self:Log(L("log.diesAtTurnStart", TTS:CardName(perm.id)), "COMBAT")
        self:DestroyCreature(perm)
        if not self.inMatch then return false end
    end

    self:TickOverTime(isRemote)
    if not self.inMatch then return false end
    self:RunSettlementTrigger("onTurnStart", isRemote)
    if not self.inMatch then return false end
    self:RunEncounterRules(isRemote and "onAITurnStart" or "onPlayerTurnStart")
    if not self.inMatch then return false end
    self:DrawCardFor(isRemote)
    return self.inMatch
end

-- End of a turn for either side: the mana pool empties, "until end of turn" effects wear off,
-- creatures this side took control of go back, and damage on creatures is removed.
function E:EndTurnCleanup(isRemote)
    local st = isRemote and self.remoteState or self.localState
    self.preventCombatDamage = false
    self.cantBlockThisTurn = false
    self.blockingState = nil
    st.mana = { W = 0, U = 0, B = 0, R = 0, G = 0, C = 0 }

    for i = #self.stolenCreatures, 1, -1 do
        local entry = self.stolenCreatures[i]
        if (entry.controllerIsRemote or false) == isRemote then
            table.remove(self.stolenCreatures, i)
            local from = isRemote and self.remoteState.field or self.localState.field
            local to = entry.isRemoteOwner and self.remoteState.field or self.localState.field
            for fIdx, perm in ipairs(from) do
                if perm == entry.perm then
                    table.remove(from, fIdx)
                    perm.sick = true
                    perm.isAttacking = nil
                    table.insert(to, perm)
                    self:Log(L("log.controlExpired"), "ACTION")
                    break
                end
            end
        end
    end

    -- "Until end of turn" effects wear off on both sides of the board
    for _, field in ipairs({ self.localState.field, self.remoteState.field }) do
        for _, perm in ipairs(field) do
            perm.tempPower = 0
            perm.tempToughness = 0
            perm.tempKw = nil
            perm.mustAttack = nil
            perm.isAttacking = nil
            perm.hasAttackedThisTurn = nil
        end
    end
    self:ClearCreatureDamage()
end

-- The opponent (or the AI) ended their turn: our turn begins
function E:OnRemoteEndTurn()
    self:CancelTargeting()
    self:OnLocalTurnStart()
    self:EndTurnCleanup(true)

    self.isMyTurn = true
    self.turn = self.turn + 1
    self:Log(L("log.turnStart", self.turn), "SYSTEM")
    if not self:BeginTurn(false) then return end
    self:SetPhase("MAIN1")
    PlayTurnSound()
    self:RefreshUI()
end

-- Whether a side's copies of a card are foil (cosmetic only: nothing in the rules reads it)
function E:IsFoil(cardId, isRemote)
    if TTS.Cards[cardId] and TTS.Cards[cardId].alwaysFoil then return true end
    local foils = isRemote and self.remoteFoils or self.localFoils
    return foils and foils[cardId] and true or false
end

-- A permanent keeps the foil of the side it entered on (perm.foil, see NewCreaturePerm),
-- so a creature that changes control still shows its owner's; others go by their side
function E:IsPermFoil(perm, isRemote)
    if perm.foil ~= nil then return perm.foil end
    return self:IsFoil(perm.id, isRemote)
end

-- ACTION:FOILS payload: card ids, comma-separated
function E:AddRemoteFoils(list)
    self.remoteFoils = self.remoteFoils or {}
    for cardId in tostring(list or ""):gmatch("[^,]+") do
        if TTS.Cards[cardId] then self.remoteFoils[cardId] = true end
    end
    self:RefreshUI()
end

-- =========================================================================
-- SEEDED RANDOM
-- WoW's math.random can't be seeded, so a solo encounter that carries a seed (encounter.seed,
-- a number: Endless fights, Systems\Endless.lua) gets its own Park-Miller generator. It drives
-- both shuffles, the mulligan and the encounter rules that pick cards, so the same fight
-- replays the same way after a /reload. Without a seed, E:Rand is math.random.
-- =========================================================================
local RNG_M = 2147483647

-- A generator: rng(n) -> 1..n, rng() -> [0, 1). Exact in doubles (16807 * 2^31 < 2^53).
-- rng("state") returns where it has got to without moving it on: TTS.NewRng(that) carries on
-- from there (a game resumed after a /reload, Core\Resume.lua)
function TTS.NewRng(seed)
    local state = math.floor(tonumber(seed) or 1) % RNG_M
    if state <= 0 then state = state + RNG_M - 1 end
    return function(n)
        if n == "state" then return state end
        state = (state * 16807) % RNG_M
        local f = (state - 1) / (RNG_M - 1)
        if n then return math.floor(f * n) + 1 end
        return f
    end
end

function E:Rand(n)
    if self.rng then return self.rng(n) end
    return math.random(n)
end

function E:StartMatch(opponentName, isHost, isSolo, encounter)
    if TTS.DeckBuilderFrame and TTS.DeckBuilderFrame:IsShown() then
        self:Log(L("err.deckbuilderOpen"), "ERROR")
        return
    end

    -- Starting a game takes the player out of the waiting room
    local WR = TTS.WaitingRoom
    if WR then
        if WR.isQueued then WR:ToggleQueue() end
        if WR.frame then WR.frame:Hide() end
    end
    -- A PvP game takes the player out of the matchmaking queue too; a solo game doesn't
    -- (Systems\Queue.lua: a match found then offers to abandon it)
    if TTS.Queue and not isSolo then TTS.Queue:OnMatchStart(opponentName) end

    if TTS.MatchLog and TTS.MatchLog.Clear then
        TTS.MatchLog:Clear()
    end

    self.inMatch = true
    self.soundHits = nil
    self.opponent = opponentName or L("side.opponentCap")
    self.opponentScore = nil   -- PvP: set by Network.lua from the INVITE/ACCEPT
    self.opponentPvP = nil     -- PvP: their rating and record, the same way (PvPRecord.lua)
    self.opponentHeardAt = GetTime()   -- PvP: their last message (Network.lua), for disconnects
    self.isSolo = isSolo or false
    self.isMyTurn = isHost
    self.awaitingDeckPick = nil   -- set by Network.lua after accepting a challenge
    -- Hero cards (Hero.lua): the opponent's stands in until their HEROINFO arrives; ours goes
    -- to them before any card can be played
    if TTS.Hero then
        TTS.Hero:BuildCard(TTS.Hero.OPP_ID, { name = self.opponent, class = "WARRIOR", upgrades = 0 })
        if not self.isSolo then TTS.Net:Send(self.opponent, "ACTION:HEROINFO:" .. TTS.Hero:Encode()) end
    end
    self.turn = 1
    self.landPlayedThisTurn = false
    self.preventCombatDamage = false
    self.cantBlockThisTurn = false
    self.targeting = nil
    self.blockingState = nil
    self.pendingDiscard = nil
    self.choiceQueue = nil
    self.trapWait, self.trapSnap = nil, nil
    self.endAfterCombat = nil
    self.mulliganOpen = true
    self.stolenCreatures = {}
    self.remoteTurns = 0
    self.remoteLandPlayed = false
    self.checkingSBA = false
    self.encounter = nil
    self.matchReward = nil
    self.bossIndex = nil
    self.remoteStartLife = nil
    -- A seeded solo encounter (see SEEDED RANDOM): set before the first shuffle
    self.rng = (isSolo and encounter and encounter.seed) and TTS.NewRng(encounter.seed) or nil
    self.lastPlayed = nil   -- the board's What Just Happened button (CardLogic.lua)
    self.lastCombat = nil
    self.lastEffect = nil
    self.effectCapture = nil
    self:ResetUndo()
    self.sentDeckCount = nil
    self.sentEffects = nil
    self.remoteState.deckCount = nil
    -- Deck size goes to the opponent once setup is done, not once per opening draw
    self.startingMatch = true

    self.localState.life = 20
    self.localState.mana = { W = 0, U = 0, B = 0, R = 0, G = 0, C = 0 }
    self.localState.hand = {}
    self.localState.field = {}
    self.localState.graveyard = {}
    self.localState.traps = {}   -- (Traps.lua)
    self.localState.deck = {}
    self.localState.damageShield = 0
    self.localState.dots = {}
    self.localState.hots = {}
    self.localState.mirror = nil

    -- A scripted solo game (the tutorial) brings the player's deck too: encounter.playerDeck,
    -- top card first; encounter.fixedOrder keeps both decks in the order given
    local scripted = isSolo and encounter
    if scripted and scripted.playerDeck then
        for _, cardId in ipairs(scripted.playerDeck) do
            if TTS.Cards[cardId] then table.insert(self.localState.deck, cardId) end
        end
    else
        local activeDeck = TTS_SavedDecks and TTS_SavedDecks[TTS_ActiveDeckIndex] and TTS_SavedDecks[TTS_ActiveDeckIndex].cards
        if activeDeck then
            for cardId, qty in pairs(activeDeck) do
                -- Decks are shared by all characters: an alt plays only the hero copies it owns
                if TTS.Cards[cardId] and TTS.Cards[cardId].isHero then
                    qty = math.min(qty, TTS:GetOwnedCopies(TTS.Cards[cardId]) or 1)
                end
                if TTS.Cards[cardId] then
                    for _ = 1, qty do table.insert(self.localState.deck, cardId) end
                end
            end
        end
    end

    -- Foils (BossTracker.lua) play as foils on both clients: ours are the deck's cards whose
    -- foil we own, sent to the opponent; theirs arrive in their ACTION:FOILS (Network.lua)
    self.localFoils, self.remoteFoils = {}, {}
    for _, cardId in ipairs(self.localState.deck) do
        if TTS:HasFoil(cardId) then self.localFoils[cardId] = true end
    end
    if not self.isSolo then TTS.Net:SendFoils(self.opponent, self.localFoils) end

    -- (a fair opening hand: 2-4 Prayers, FAIR OPENING HAND)
    if not (scripted and scripted.fixedOrder) then self:FairShuffle(self.localState.deck, 7) end

    for _ = 1, 7 do self:DrawCard(true) end

    self.remoteState.life = 20
    self.remoteState.handCount = 0
    self.remoteState.hand = {}
    self.remoteState.deck = {}
    self.remoteState.deckCount = nil
    self.remoteState.mana = { W = 0, U = 0, B = 0, R = 0, G = 0, C = 0 }
    self.remoteState.field = {}
    self.remoteState.graveyard = {}
    self.remoteState.traps = {}
    self.remoteState.damageShield = 0
    self.remoteState.dots = {}
    self.remoteState.hots = {}
    self.remoteState.mirror = nil

    if self.isSolo then
        -- Every solo game is an encounter; Practice vs Dummy is the PRACTICE entry
        local enc = encounter or (TTS.SoloEncounters and TTS.SoloEncounters.PRACTICE)
        self.encounter = enc
        self.remoteState.life = enc.life or 20
        if TTS.BoardFrame and TTS.BoardFrame.SetBackground then TTS.BoardFrame:SetBackground(enc.background) end
    elseif TTS.BoardFrame and TTS.BoardFrame.ClearBackground then
        TTS.BoardFrame:ClearBackground()
    end

    if self.isSolo then
        local enc = self.encounter

        self.remoteState.deck = self:BuildEncounterDeck(enc)
        if not enc.fixedOrder then
            for i = #self.remoteState.deck, 2, -1 do
                local j = self:Rand(i)
                self.remoteState.deck[i], self.remoteState.deck[j] = self.remoteState.deck[j], self.remoteState.deck[i]
            end
        end

        for _ = 1, 7 do
            if #self.remoteState.deck > 0 then
                table.insert(self.remoteState.hand, table.remove(self.remoteState.deck, 1))
            end
        end
        self.remoteState.handCount = #self.remoteState.hand
    end

    if TTS.BoardFrame then TTS.BoardFrame:Show() end
    if TTS.MainFrame then TTS.MainFrame:Hide() end

    if self.isSolo then
        self:RunEncounterRules("onStart")
        -- The opponent's life once the rules have set it (Sudden Death; the Raging curse and
        -- the board's life bar measure from it)
        self.remoteStartLife = self.remoteState.life
    end

    if self.isMyTurn then
        self:SetPhase("MAIN1")
    else
        self:SetPhase("WAITING")
    end
    self.startingMatch = false
    -- Ready check at the start of every game, whoever goes first
    PlayTurnSound()
    self:RefreshUI()
end

-- Calls one hook (onStart, onAITurnStart, onPlayerTurnStart, onCreatureDeath) of every
-- rule the current solo encounter lists. See TTS.EncounterRules in SoloEncounters.lua.
function E:RunEncounterRules(hook, ...)
    local enc = self.encounter
    if not (enc and enc.rules and TTS.EncounterRules) then return end
    for _, ruleId in ipairs(enc.rules) do
        local rule = TTS.EncounterRules[ruleId]
        if rule and rule[hook] then rule[hook](self, enc, ...) end
        if not self.inMatch then return end
    end
end

-- Most cards a hand can hold. Drawing with a full hand asks for a discard first.
local MAX_HAND_SIZE = 10

function E:DrawCard(silent)
    -- Already waiting on a discard: this draw waits its turn behind it
    if self.pendingDiscard then
        self.pendingDiscard = self.pendingDiscard + 1
        return
    end
    if #self.localState.deck == 0 then
        self:LoseMatch(L("end.deckOut"))
        return
    end
    if #self.localState.hand >= MAX_HAND_SIZE then
        self.pendingDiscard = 1
        self:CancelTargeting()
        self:Log(L("log.handFull", MAX_HAND_SIZE), "SYSTEM")
        self:RefreshUI()
        return
    end
    local cardId = table.remove(self.localState.deck, 1)
    table.insert(self.localState.hand, cardId)
    local card = TTS.Cards[cardId]
    if not silent and card then
        self:Log(L("log.drew", TTS:CardName(card)), "ACTION")
    end
    self:RefreshUI()
end

-- Draws a card for either side.
--   Local:          the normal draw (hand limit asks the player to discard).
--   Remote in solo: the AI draws from its real deck; an empty deck loses it the match,
--                   and at the hand limit it discards its least useful card first.
--   Remote in PvP:  the other client draws for itself; we only track the hand size.
function E:DrawCardFor(isRemote)
    if not isRemote then
        self:DrawCard()
        return
    end
    local st = self.remoteState
    if not self.isSolo then
        st.handCount = (st.handCount or 0) + 1
        return
    end

    if #st.deck == 0 then
        self:WinMatch(L("end.oppDeckOut", self.opponent))
        return
    end
    if #st.hand >= MAX_HAND_SIZE then
        local worstIdx, worstVal
        for i, id in ipairs(st.hand) do
            local v = self:AICardValue(id)
            if not worstVal or v < worstVal then worstIdx, worstVal = i, v end
        end
        local discarded = table.remove(st.hand, worstIdx)
        table.insert(st.graveyard, discarded)
        local dc = TTS.Cards[discarded]
        self:Log(L("log.oppDiscardFull", self.opponent, dc and TTS:CardName(dc) or discarded), "ACTION")
    end
    table.insert(st.hand, table.remove(st.deck, 1))
    st.handCount = #st.hand
    self:RefreshUI()
end

-- =========================================================================
-- CHOICES
-- Effects that let the player pick (a card to discard, a creature to return...) queue a
-- choice; the popup (UI\Choice.lua) asks them one at a time and can't be dismissed.
-- spec = { title, options = { { value, cardId?, text? }, ... }, onChoose = fn(value, option) }
-- Without the popup (headless tests) the first option is taken at once.
-- =========================================================================
function E:AskChoice(spec)
    self.choiceQueue = self.choiceQueue or {}
    table.insert(self.choiceQueue, spec)
    if #self.choiceQueue == 1 then self:ShowNextChoice() end
end

function E:ShowNextChoice()
    local spec = self.choiceQueue and self.choiceQueue[1]
    if not spec then return end
    local asked = TTS.Choice and TTS.Choice.frame and true or false
    local function Done(value, option)
        if not (self.choiceQueue and self.choiceQueue[1] == spec) then return end
        table.remove(self.choiceQueue, 1)
        if self.inMatch then
            spec.onChoose(value, option)
            -- Picked later from the popup: the effect has finished, so check for deaths now
            if asked then
                self:SyncEffects()
                self:CheckStateBasedActions()
            end
            self:RefreshUI()
        end
        self:ShowNextChoice()
        -- The last choice made: a denizen just played can meet the opponent's Traps, and a
        -- turn waiting to end after combat can end now
        if not self:HasPendingChoice() then
            self:ContinueTrapWait()
            self:TryEndAfterCombat()
        end
    end
    if asked then
        TTS.Choice:Show({ title = spec.title, options = spec.options, required = true, onChoose = Done })
    else
        Done(spec.options[1].value, spec.options[1])
    end
end

function E:HasPendingChoice()
    return self.choiceQueue ~= nil and #self.choiceQueue > 0
end

-- A choice is waiting on us: one queued, or a popup open (such as our damage order, which
-- isn't queued). The step and End Turn buttons grey out meanwhile (Board.lua).
function E:ChoiceOpen()
    if self:HasPendingChoice() then return true end
    return (TTS.Choice and TTS.Choice.IsOpen and TTS.Choice:IsOpen()) and true or false
end

-- Drops every waiting choice (the match is over)
function E:ClearChoices()
    self.choiceQueue = nil
    if TTS.Choice and TTS.Choice.Cancel then TTS.Choice:Cancel(true) end
end

-- One option per different card in ids (a hand or graveyard holds duplicates)
local function CardOptions(ids, keep)
    local options, seen = {}, {}
    for _, id in ipairs(ids) do
        if not seen[id] and (not keep or keep(id)) then
            seen[id] = true
            table.insert(options, { value = id, cardId = id })
        end
    end
    return options
end
E.CardOptions = CardOptions

-- A side discards a card of its choice (forced discards). The player picks it, the AI
-- drops its least useful card. PvP: their client discards and sends ACTION:DISCARD,
-- which updates their hand count.
function E:DiscardChosen(isRemote)
    local st = isRemote and self.remoteState or self.localState
    if isRemote and not self.isSolo then return end
    if #st.hand == 0 then return end

    local function Discard(cardId)
        local idx
        for i, id in ipairs(st.hand) do
            if id == cardId then idx = i; break end
        end
        if not idx then return end
        table.remove(st.hand, idx)
        table.insert(st.graveyard, cardId)
        if isRemote then st.handCount = #st.hand end
        local card = TTS.Cards[cardId]
        local shown = card and TTS:CardName(card) or cardId
        self:Log(isRemote and L("log.oppDiscarded", self.opponent, shown) or L("log.youDiscarded", shown), "ACTION")
        if not isRemote and not self.isSolo then TTS.Net:Send(self.opponent, "ACTION:DISCARD:" .. cardId) end
    end

    if isRemote then
        local worst, worstVal
        for _, id in ipairs(st.hand) do
            local v = self:AICardValue(id)
            if not worstVal or v < worstVal then worst, worstVal = id, v end
        end
        Discard(worst)
    else
        self:AskChoice({ title = L("choice.discard"), options = CardOptions(st.hand),
            onChoose = function(cardId) Discard(cardId) end })
    end
end

-- Discards the hand card the player clicked to make room, then makes the waiting draw(s)
function E:DiscardForDraw(handIndex)
    if not self.pendingDiscard then return end
    local cardId = table.remove(self.localState.hand, handIndex)
    if not cardId then return end

    table.insert(self.localState.graveyard, cardId)
    local card = TTS.Cards[cardId]
    self:Log(L("log.discarded", card and TTS:CardName(card) or cardId), "ACTION")
    if not self.isSolo then TTS.Net:Send(self.opponent, "ACTION:DISCARD:" .. cardId) end

    local waiting = self.pendingDiscard
    self.pendingDiscard = nil
    for _ = 1, waiting do
        if not self.inMatch then break end
        self:DrawCard()
    end
    self:ContinueTrapWait()
    self:RefreshUI()
end

-- =========================================================================
-- MULLIGAN
-- Once per game, before your first play, phase change or draw, the opening hand
-- can go back into the deck for a fresh one. Hand and deck sizes come out the same,
-- so the opponent's view of us doesn't change: ACTION:MULLIGAN only adds a log line
-- (builds without it ignore the message).
-- =========================================================================
local MULLIGAN_HAND_SIZE = 7

-- =========================================================================
-- FAIR OPENING HAND
-- Every opening hand (and a mulligan's) holds 2-4 Prayers (Lands), up to 5 for a deck that is
-- more than half Prayers: the deck is shuffled again until its top `handSize` cards fit, and
-- after FAIR_TRIES the closest shuffle is kept. A deck with fewer than FAIR_MIN Prayers just
-- shuffles. Shuffles use E:Rand, so a seeded solo game still deals the same hand after a
-- /reload. Only our own deck: the opponent's view is its size.
-- =========================================================================
local FAIR_TRIES = 40
local FAIR_MIN = 2

local function IsPrayer(id)
    local c = TTS.Cards[id]
    return c ~= nil and c.type == "Land"
end

function E:ShuffleDeck(deck)
    for i = #deck, 2, -1 do
        local j = self:Rand(i)
        deck[i], deck[j] = deck[j], deck[i]
    end
end

-- How far the top `n` cards of `deck` are from a fair hand (0: fair)
local function Unfairness(deck, n, lo, hi)
    local have = 0
    for i = 1, math.min(n, #deck) do
        if IsPrayer(deck[i]) then have = have + 1 end
    end
    if have < lo then return lo - have end
    if have > hi then return have - hi end
    return 0
end

function E:FairShuffle(deck, handSize)
    handSize = handSize or MULLIGAN_HAND_SIZE
    local prayers = 0
    for _, id in ipairs(deck) do
        if IsPrayer(id) then prayers = prayers + 1 end
    end
    self:ShuffleDeck(deck)
    -- A deck with fewer Prayers than a fair hand wants: whatever comes, comes
    if prayers < FAIR_MIN then return end
    local others = #deck - prayers
    local hi = (#deck > 0 and prayers / #deck > 0.5) and 5 or 4
    local n = math.min(handSize, #deck)
    -- (nor more Prayers than the hand's non-Prayer slots leave room for)
    local lo = math.max(FAIR_MIN, n - others)
    hi = math.max(lo, math.min(hi, prayers))
    local bestScore = Unfairness(deck, n, lo, hi)
    local tries, kept = 1, {}
    while bestScore > 0 and tries < FAIR_TRIES do
        for i, id in ipairs(deck) do kept[i] = id end
        self:ShuffleDeck(deck)
        tries = tries + 1
        local score = Unfairness(deck, n, lo, hi)
        if score < bestScore then
            bestScore = score
        else
            -- (back to the closer shuffle seen so far)
            for i, id in ipairs(kept) do deck[i] = id end
        end
    end
end

function E:CloseMulligan()
    self.mulliganOpen = nil
end

-- Whether the mulligan button can be used now. Returns ok, reason (reason when not ok).
function E:CanMulligan()
    if not self.inMatch then return false end
    if not self.mulliganOpen then return false, L("mulligan.closed") end
    if self.targeting then return false, L("undo.targeting") end
    if self.pendingDiscard then return false, L("undo.discard") end
    if self.undo and self.undo.pending then return false, L("undo.waiting", self.opponent or L("undo.yourOpponent")) end
    return true
end

function E:Mulligan()
    if not self:CanMulligan() then return end
    self:CloseMulligan()

    local st = self.localState
    for i = #st.hand, 1, -1 do
        table.insert(st.deck, table.remove(st.hand, i))
    end
    self:FairShuffle(st.deck, MULLIGAN_HAND_SIZE)
    for _ = 1, math.min(MULLIGAN_HAND_SIZE, #st.deck) do
        table.insert(st.hand, table.remove(st.deck, 1))
    end

    self:Log(L("log.mulligan", MULLIGAN_HAND_SIZE), "ACTION")
    if not self.isSolo then TTS.Net:Send(self.opponent, "ACTION:MULLIGAN") end
    self.handRedrawn = true   -- the board animates the whole new hand being drawn (UI\Board.lua)
    self:RefreshUI()
end

-- The addon's own dialog (UI\Dialog.lua)
TTS.Dialog:Register("TTS_MULLIGAN", {
    text = "%s",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function() E:Mulligan() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
})

function E:ConfirmMulligan()
    if not self:CanMulligan() then return end
    local dialog = TTS.Dialog:Popup("TTS_MULLIGAN", L("mulligan.confirm", MULLIGAN_HAND_SIZE))
    -- In the middle of the board, not at the top of the screen (as the match result)
    if dialog and dialog.SetPoint then
        local B = TTS.BoardFrame
        dialog:ClearAllPoints()
        dialog:SetPoint("CENTER", (B and B:IsShown()) and B or UIParent, "CENTER", 0, 0)
    end
end

-- Phase as shown to the player (phase.<ID>; the ID itself when no translation exists)
function E:PhaseName(phase)
    return TTS.Locale:Data("phase." .. tostring(phase), phase)
end

function E:SetPhase(newPhase)
    self.phase = newPhase
    if self.isMyTurn and newPhase ~= "MAIN1" then self:CloseMulligan() end
    if TTS.BoardFrame and TTS.BoardFrame.phaseText then
        if self.targeting then
            TTS.BoardFrame.phaseText:SetText("|cFFFFD200" .. L("phase.targeting") .. "|r")
        elseif self.phase == "COMBAT_BLOCK" then
            if self.blockingState and self.blockingState.isRemoteAttacking then
                TTS.BoardFrame.phaseText:SetText("|cFFFF4444" .. L("phase.selectBlockers") .. "|r")
            else
                TTS.BoardFrame.phaseText:SetText("|cFFFFD200" .. L("phase.blockersDeclared") .. "|r")
            end
        else
            TTS.BoardFrame.phaseText:SetText(L("phase.label", E:PhaseName(newPhase)))
        end
    end
end

function E:RefreshUI()
    -- PvP: the opponent's board shows how many cards are left in our deck
    self:SyncDeckCount()
    if TTS.BoardFrame and TTS.BoardFrame:IsShown() then
        -- (in pcall: a drawing error must never cut short the game action that redrew,
        -- which would desync a PvP match; see DISPLAY HOOKS)
        local ok, err = pcall(TTS.BoardFrame.UpdateDisplay, TTS.BoardFrame)
        if not ok then DisplayError(err) end
    end
end