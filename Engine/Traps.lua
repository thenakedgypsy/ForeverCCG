--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
TTS = TTS or {}
local E = TTS.Engine
local L = TTS.L

-- =========================================================================
-- TRAPS
-- A Trap (type = "Trap") is paid for and set face down in its owner's main phase, and goes
-- off by itself on the opponent's turn. The owner sees which it is; the opponent only that
-- there is one. At most one goes off per event (the oldest that answers it), then it is
-- revealed and goes to the graveyard. They don't target, so Anti-Magic doesn't stop them.
--
-- Card fields: effect = { ops } as a spell's, and trap = {
--   on           = "spell" (the opponent casts a spell; not Gear, not a card with noTraps),
--                  "denizen" (plays a denizen from their hand, after its Arrival) or
--                  "attack" (commits their attacks, after Aggro),
--   atYou        = true   only a spell that targets its owner or their denizen,
--   needsDenizen = true   only while its owner has a denizen,
--   counter      = true   the spell does nothing,
--   strongest    = true   the effect's "target" is the attacker with the most power }
-- An op's to = "attackers" is every attacking denizen; for "denizen", "target" is the one played.
--
-- st.traps = { { id, uid }, ... } on each side's state, oldest first. In PvP the opponent's
-- have no id: we are never told which they are before they go off, because any addon can read
-- the messages. E:TrapsOf reads the list.
--
-- PvP. The Traps' owner decides, on their own client:
--   ACTION:SET_TRAP                      a Trap was set (no more than that)
--   ACTION:TRAP_SPELL:<as CAST_SPELL>    a spell cast into Traps: answered before it resolves
--   ACTION:TRAP_DENIZEN:<index>:<cardId> a denizen played into Traps, its Arrival (and any
--                                        choice it brought) done: answered before anything else
--   ACTION:TRAP_PASS:<SPELL|DENIZEN>             the answer: nothing went off
--   ACTION:TRAP_FIRE:<SPELL|DENIZEN|ATTACK>:<cardId>:<which one>   ... or this one did
--   ACTION:TRAPS_LOST:<cardId>,...       which of ours an effect destroyed (Flare and the like)
-- An attack asks no question: the attacker waits for the blocks anyway, and an ATTACK answer
-- comes ahead of them. Messages arrive in order, so both clients apply the same things in the
-- same order. While we wait for an answer (E.trapWait) the player can do nothing else.
-- =========================================================================
E.MAX_TRAPS = 3

local NUDGE = 10   -- seconds between "are you still there?" while an answer is due (as Undo.lua's)

function E:TrapsOf(isRemote)
    local st = isRemote and self.remoteState or self.localState
    st.traps = st.traps or {}   -- (a game saved by an earlier version has none)
    return st.traps
end

-- Whether casting this card is something a Trap can answer
function E:TriggersTraps(card)
    return card ~= nil and card.type == "Sorcery" and card.subType ~= "Gear" and not card.noTraps
end

-- Why this side can't set a Trap now (a locale key), or nil if it can. Only our own (or the
-- AI's own) are ever checked: the PvP opponent checks theirs.
function E:TrapProblem(cardId, isRemote)
    local traps = self:TrapsOf(isRemote)
    for _, t in ipairs(traps) do
        if t.id == cardId then return "err.trapSame" end
    end
    if #traps >= self.MAX_TRAPS then return "err.trapsFull" end
end

local function AddTrap(self, isRemote, cardId)
    table.insert(self:TrapsOf(isRemote), { id = cardId, uid = self:NewUid() })
    self:CallDisplay("PlayNonCreatureCardSound")
end

-- Our own Trap, from the hand (E:PlayCard)
function E:PlayTrap(handIndex, card)
    if self.phase ~= "MAIN1" and self.phase ~= "MAIN2" then
        self:Log(L("err.trapMainPhase"), "ERROR")
        return
    end
    local problem = self:TrapProblem(card.id, false)
    if problem then
        self:Log(L(problem, TTS:CardName(card), self.MAX_TRAPS), "ERROR")
        return
    end
    self:AutoPayMana(self:CastCost(card, false))
    local undoSnap = self:BeginUndoablePlay()
    if not self:PayMana(self:CastCost(card, false)) then
        self:Log(L("err.manaPool"), "ERROR")
        return
    end
    table.remove(self.localState.hand, handIndex)
    if not self.isSolo then TTS.Net:Send(self.opponent, "ACTION:SET_TRAP") end
    AddTrap(self, false, card.id)
    self:Log(L("log.trapSet", TTS:CardName(card)), "ACTION")
    self:CommitUndoablePlay(undoSnap, card.id)
end

-- The opponent set one: cardId only for the AI's (its hand is already paid for and shortened)
function E:RemoteTrapSet(cardId)
    AddTrap(self, true, cardId)
    self:Log(L("log.trapSetOpp", self.opponent or L("side.opponentCap")), "ACTION")
end

-- =========================================================================
-- GOING OFF
-- =========================================================================
-- The oldest of a side's Traps that answers an event ("spell", "denizen" or "attack"), or nil.
-- tgt = the spell's target ({ kind, isRemote, perm }).
local function FindTrap(self, ownerIsRemote, event, tgt)
    for i, t in ipairs(self:TrapsOf(ownerIsRemote)) do
        local card = t.id and TTS.Cards[t.id]
        local spec = card and card.trap
        if spec and spec.on == event then
            local ok = true
            if spec.atYou then
                ok = tgt ~= nil and (tgt.isRemote and true or false) == ownerIsRemote
            end
            if ok and spec.needsDenizen then
                ok = false
                for _, p in ipairs((ownerIsRemote and self.remoteState or self.localState).field) do
                    local c = TTS.Cards[p.id]
                    if c and c.type == "Creature" then ok = true; break end
                end
            end
            if ok then return i, t.id end
        end
    end
end

-- Reveals a Trap and carries out its effect. tgt = what the effect's "target" is, if anything.
local function FireTrap(self, ownerIsRemote, index, cardId, tgt)
    local card = TTS.Cards[cardId]
    local st = ownerIsRemote and self.remoteState or self.localState
    local traps = self:TrapsOf(ownerIsRemote)
    table.remove(traps, traps[index] and index or 1)
    table.insert(st.graveyard, cardId)
    -- The play that set it off stands: it can't be taken back on either client
    self.undo, self.remoteUndo = nil, nil
    if not card then return end
    self:Log(L(ownerIsRemote and "log.trapFiredOpp" or "log.trapFired", TTS:CardName(card),
        self.opponent or L("side.opponentCap")), "ACTION")
    self:NoteCardPlayed(cardId, ownerIsRemote)
    self:CallDisplay("PlaySpellCastSound", card)
    self:CallDisplay("ShowTrapFired", cardId, ownerIsRemote)
    local cap = self:BeginEffectCapture(cardId, ownerIsRemote, tgt)
    if card.trap and card.trap.counter then
        self:Log(L("log.trapCountered"), "ACTION")
    else
        self:ResolveEffect(card.effect, card, ownerIsRemote, tgt)
    end
    self:EndEffectCapture(cap)
end

function E:ShowTrapFired() end   -- (the board's: UI\TrapRow.lua)

-- =========================================================================
-- ATTACKS
-- Blocks refer to attackers by field index, so once a Trap has gone off (it can kill an
-- attacker, return it or take it out of combat) the list is made again from what is left.
-- =========================================================================
local function FireAttackTrap(self, ownerIsRemote, index, cardId)
    local bs = self.blockingState
    local card = TTS.Cards[cardId]
    local field = (ownerIsRemote and self.localState or self.remoteState).field
    local perms, tgt, best = {}, nil, nil
    for _, i in ipairs(bs.attackers) do
        local perm = field[i]
        if perm then
            perms[#perms + 1] = perm
            local p = self:GetCreatureStats(perm, not ownerIsRemote)
            if not best or p > best then
                best, tgt = p, { kind = "CREATURE", isRemote = not ownerIsRemote, perm = perm }
            end
        end
    end
    FireTrap(self, ownerIsRemote, index, cardId, card and card.trap and card.trap.strongest and tgt or nil)
    if not self.inMatch or self.blockingState ~= bs then return end
    bs.attackers, bs.attackerSet = {}, {}
    for _, perm in ipairs(perms) do
        for i, p in ipairs(field) do
            if p == perm and perm.isAttacking then
                table.insert(bs.attackers, i)
                bs.attackerSet[i] = true
            end
        end
    end
end

-- Every attacker is gone before blocks: combat is over
local function EndEmptyCombat(self, attackerIsRemote)
    self.blockingState = nil
    self:Log(L("log.trapNoAttackers"), "COMBAT")
    if attackerIsRemote then
        self:SetPhase(self.isSolo and self.AI_TURN_PHASE or "WAITING")
    else
        self:SetPhase("MAIN2")
        self:Log(L("log.main2"), "SYSTEM")
    end
    self:RefreshUI()
    if not attackerIsRemote then self:TryEndAfterCombat() end
end

-- The attack is final (Aggro done, blockingState made): the defender's Trap, if one answers
-- it. Not called for a PvP opponent's Traps, which their client decides (OnTrapFired).
-- Returns false if that left no attackers, and combat is over (or the match is).
function E:TriggerAttackTraps(defenderIsRemote)
    local bs = self.blockingState
    if not (bs and #bs.attackers > 0) then return true end
    local index, cardId = FindTrap(self, defenderIsRemote, "attack")
    if not index then return true end
    -- Told first, so any damage it leads to (a Martyrdom) reaches them after it
    if not self.isSolo then
        TTS.Net:Send(self.opponent, string.format("ACTION:TRAP_FIRE:ATTACK:%s:%d", cardId, index))
    end
    FireAttackTrap(self, defenderIsRemote, index, cardId)
    if not self.inMatch then return false end
    if self.blockingState == bs and #bs.attackers == 0 then
        EndEmptyCombat(self, not defenderIsRemote)
        return false
    end
    self:RefreshUI()
    return true
end

-- =========================================================================
-- OUR OWN PLAYS, INTO THE OPPONENT'S TRAPS
-- E.trapWait = { kind = "SPELL", cardId, tgt = { kind, isRemote, idx } }
--           or { kind = "DENIZEN", cardId, uid, asked = true once the question has gone }
-- Plain data, so a /reload in between carries on (Core\Resume.lua). The board can't change
-- while it is set, so the target's field index stays right.
-- =========================================================================
local function Nudge(wait)
    TTS:SafeAfter(NUDGE, function()
        if E.trapWait ~= wait or not E.inMatch then return end
        -- An answer lost on the way shows up as a gap once they send anything else
        if TTS.Net.OpponentAnswersAlive and TTS.Net:OpponentAnswersAlive() then
            TTS.Net:SendPing(E.opponent, "ALIVE?")
        end
        Nudge(wait)
    end)
end

-- True (and says so) while an answer is due: nothing else can be done until it comes
function E:TrapBlocksAction()
    if not (self.trapWait and self.inMatch) then return false end
    self:Log(L("err.trapWait", self.opponent or L("side.opponentCap")), "ERROR")
    return true
end

-- The message a spell of ours goes out as
function E:CastMessage(card)
    return (#self:TrapsOf(true) > 0 and self:TriggersTraps(card)) and "TRAP_SPELL" or "CAST_SPELL"
end

-- A spell of ours is paid for, in the graveyard and (PvP) sent: resolves it, unless a Trap
-- counters it. In PvP with Traps down that waits for their answer (OnTrapAnswer).
function E:ResolveCast(card, tgt, undoSnap)
    if #self:TrapsOf(true) == 0 or not self:TriggersTraps(card) then
        self:ResolveSpell(card, tgt)
        self:CommitUndoablePlay(undoSnap, card.id)
        return
    end
    if self.isSolo then
        local index, trapId = FindTrap(self, true, "spell", tgt)
        if not index then self:ResolveSpell(card, tgt) end
        self:CommitUndoablePlay(undoSnap, card.id)
        if index then FireTrap(self, true, index, trapId) end
        return
    end
    self.trapSnap = undoSnap
    self.trapWait = { kind = "SPELL", cardId = card.id,
        tgt = tgt and { kind = tgt.kind, isRemote = tgt.isRemote and true or false, idx = tgt.idx } or nil }
    self:Log(L("log.trapWait", self.opponent), "SYSTEM")
    Nudge(self.trapWait)
end

local function DenizenByUid(self, uid)
    for i, p in ipairs(self.localState.field) do
        if p.uid == uid then return p, i end
    end
end

-- A denizen of ours, played from the hand, has arrived
function E:AfterDenizenPlayed(perm)
    if not (perm and self.inMatch) or #self:TrapsOf(true) == 0 then return end
    self.trapWait = { kind = "DENIZEN", cardId = perm.id, uid = perm.uid }
    self:ContinueTrapWait()
end

-- Asks about the denizen once every choice its Arrival brought is made, so what those send
-- comes before the question. Called again as each choice (or discard) is done, and after a
-- /reload.
function E:ContinueTrapWait()
    local w = self.trapWait
    if not (w and self.inMatch) or w.kind ~= "DENIZEN" or w.asked then return end
    if self.pendingDiscard or self:HasPendingChoice() then return end
    local perm, idx = DenizenByUid(self, w.uid)
    if not perm then   -- its own Arrival was the end of it
        self.trapWait = nil
        return
    end
    if self.isSolo then
        self.trapWait = nil
        local index, trapId = FindTrap(self, true, "denizen")
        if index then
            FireTrap(self, true, index, trapId, { kind = "CREATURE", isRemote = false, perm = perm })
            self:RefreshUI()
        end
        return
    end
    w.asked = true
    TTS.Net:Send(self.opponent, string.format("ACTION:TRAP_DENIZEN:%d:%s", idx, w.cardId))
    self:Log(L("log.trapWait", self.opponent), "SYSTEM")
    Nudge(w)
    self:RefreshUI()
end

-- After a /reload (Core\Resume.lua): the question goes if it hadn't, and we wait again
function E:ResumeTrapWait()
    local w = self.trapWait
    if not w then return end
    if w.kind == "SPELL" or w.asked then Nudge(w) else self:ContinueTrapWait() end
end

-- Their answer. kind = SPELL, DENIZEN or ATTACK; cardId and index = the Trap that went off.
function E:OnTrapAnswer(kind, cardId, index)
    if not self.inMatch or self.isSolo then return end
    if kind == "ATTACK" then
        local bs = self.blockingState
        if not (cardId and bs and not bs.isRemoteAttacking) then return end
        FireAttackTrap(self, true, index, cardId)
        if self.inMatch and self.blockingState == bs and #bs.attackers == 0 then
            EndEmptyCombat(self, false)
        end
        self:RefreshUI()
        return
    end

    local w = self.trapWait
    if not (w and w.kind == kind) then return end
    self.trapWait = nil
    if kind == "SPELL" then
        local snap = self.trapSnap
        self.trapSnap = nil
        local card = TTS.Cards[w.cardId]
        if not cardId and card then
            local tgt = w.tgt
            if tgt and tgt.kind == "CREATURE" then
                tgt.perm = (tgt.isRemote and self.remoteState or self.localState).field[tgt.idx or 0]
                if not tgt.perm then tgt = nil end
            end
            self:ResolveSpell(card, tgt)
        end
        if snap then
            self:CommitUndoablePlay(snap, w.cardId)
        else   -- a /reload lost what the board was: the play counts, but can't be taken back
            self:NoteCardPlayed(w.cardId, false)
            self.playsThisTurn = (self.playsThisTurn or 0) + 1
        end
        if cardId then FireTrap(self, true, index, cardId) end
    elseif cardId then
        local perm = DenizenByUid(self, w.uid)
        FireTrap(self, true, index, cardId, perm and { kind = "CREATURE", isRemote = false, perm = perm } or nil)
    end
    self:RefreshUI()
end

-- =========================================================================
-- THE OPPONENT'S PLAYS, INTO OUR TRAPS
-- PvP: asked by TRAP_SPELL and TRAP_DENIZEN (Core\Network.lua), always answered. Solo: the
-- AI's plays (Engine\AI.lua).
-- =========================================================================
local function Answer(self, kind, index, cardId)
    if self.isSolo then return end
    if index then
        TTS.Net:Send(self.opponent, string.format("ACTION:TRAP_FIRE:%s:%s:%d", kind, cardId, index))
    else
        TTS.Net:Send(self.opponent, "ACTION:TRAP_PASS:" .. kind)
    end
end

-- Their spell, before it resolves. Returns true if a Trap of ours countered it.
function E:TrapRemoteSpell(card, tgt)
    local index, cardId
    if self:TriggersTraps(card) then index, cardId = FindTrap(self, false, "spell", tgt) end
    Answer(self, "SPELL", index, cardId)
    if index then FireTrap(self, false, index, cardId) end
    return index ~= nil
end

-- Their denizen, once it has arrived
function E:TrapRemoteDenizen(perm)
    local index, cardId
    if perm and select(2, self:FindPerm(perm)) then index, cardId = FindTrap(self, false, "denizen") end
    Answer(self, "DENIZEN", index, cardId)
    if index then FireTrap(self, false, index, cardId, { kind = "CREATURE", isRemote = true, perm = perm }) end
    return index ~= nil
end

-- =========================================================================
-- DESTROYING TRAPS (one spell in each colour: CardLogic.lua's destroyTraps op)
-- Oldest first, so both clients take the same ones. In PvP the caster can't name what was
-- destroyed: the owner's client reports it.
-- =========================================================================
local function TrapNames(ids)
    local names = {}
    for i, id in ipairs(ids) do names[i] = TTS.Cards[id] and TTS:CardName(id) or id end
    return table.concat(names, ", ")
end

-- n: how many (nil: all of them)
function E:DestroyTraps(ownerIsRemote, n)
    local st = ownerIsRemote and self.remoteState or self.localState
    local traps = self:TrapsOf(ownerIsRemote)
    if #traps == 0 then return end
    local lost, left = {}, {}
    for i, t in ipairs(traps) do
        table.insert((not n or i <= n) and lost or left, t)
    end
    st.traps = left
    if ownerIsRemote and not self.isSolo then
        self:Log(L("log.trapsDestroyed", #lost), "ACTION")
        return
    end
    local ids = {}
    for _, t in ipairs(lost) do
        table.insert(st.graveyard, t.id)
        ids[#ids + 1] = t.id
    end
    self:Log(L("log.trapsRevealed", TrapNames(ids)), "ACTION")
    if not self.isSolo then TTS.Net:Send(self.opponent, "ACTION:TRAPS_LOST:" .. table.concat(ids, ",")) end
end

function E:OnRemoteTrapsLost(encoded)
    local ids = {}
    for id in (encoded or ""):gmatch("[^,]+") do
        table.insert(self.remoteState.graveyard, id)
        ids[#ids + 1] = id
    end
    if #ids > 0 then self:Log(L("log.trapsRevealed", TrapNames(ids)), "ACTION") end
    self:RefreshUI()
end
