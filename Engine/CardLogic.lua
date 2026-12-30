--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
TTS = TTS or {}
TTS.Engine = TTS.Engine or {}
local E = TTS.Engine
local L = TTS.L

-- Enrage: power gained for each damage marked on the denizen (E:GetCreatureStats, E:PlanCombatDamage)
E.ENRAGE_PER_DAMAGE = 2

-- =========================================================================
-- SMALL HELPERS
-- =========================================================================
local function IsCreaturePerm(perm)
    local c = perm and TTS.Cards[perm.id]
    return (c and c.type == "Creature") and true or false
end

-- Returns isRemote, index for a permanent on either battlefield (nil if it is gone).
function E:FindPerm(perm)
    for i, p in ipairs(self.localState.field) do
        if p == perm then return false, i end
    end
    for i, p in ipairs(self.remoteState.field) do
        if p == perm then return true, i end
    end
    return nil, nil
end

-- =========================================================================
-- ATTACHMENTS & MODIFIERS
-- =========================================================================
function E:DetachAttachments(perm, isRemotePermanent)
    if not perm or not perm.attachments or #perm.attachments == 0 then return end

    for _, att in ipairs(perm.attachments) do
        local attId = type(att) == "table" and att.id or att
        local attCard = TTS.Cards[attId]
        local isEquip = type(att) == "table" and att.isEquipment or (attCard and (attCard.type == "Equipment" or attCard.isEquipment or attCard.subType == "Equipment"))

        local isAttRemote = isRemotePermanent
        if type(att) == "table" and att.controllerIsRemote ~= nil then
            isAttRemote = att.controllerIsRemote
        end

        local controllerState = isAttRemote and self.remoteState or self.localState
        
        if isEquip then
            table.insert(controllerState.field, {
                id = attId,
                tapped = false,
                sick = false,
                damage = 0,
                tempPower = 0,
                tempToughness = 0,
                uid = time() + math.random(1000)
            })
            self:Log(L(isAttRemote and "log.equipReturnedOpp" or "log.equipReturnedYou", attCard and TTS:CardName(attCard) or attId, self.opponent or L("side.opponentCap")), "ACTION")
        else
            table.insert(controllerState.graveyard, attId)
            self:Log(L("log.enchantDestroyed", attCard and TTS:CardName(attCard) or attId, TTS.Cards[perm.id] and TTS:CardName(perm.id) or L("side.creature")), "ACTION")
        end
    end

    perm.attachments = nil
end

-- =========================================================================
-- TAGS (faction / zone / creature type) & TRIBAL EFFECTS
-- the Cards files creature fields used as tags:
--   faction = "Defias"           -> tag "faction" (and each of moreFactions: TTS:CardFactions)
--   zone = "Westfall"            -> tag "zone"
--   creatureType = "Beast"       -> tag "type"
-- Tribal abilities on a creature card:
--   anthem = { tag, value, p, t, kw } : other creatures you control with the tag get +p/+t (and keywords)
--   rally  = { tag, value, p, t }     : this creature gets +p/+t for each other creature you control with the tag
-- tag = "any" matches every creature ("other creatures you control get ...").
-- Spell ops accept filter = { tag, value } to hit only matching creatures ("each enemy Undead").
-- =========================================================================
local TAG_FIELDS = { faction = "faction", zone = "zone", type = "creatureType" }

function E:CardHasTag(card, tag, value)
    if not card then return false end
    if tag == "any" then return true end
    if tag == "faction" then return TTS:CardHasFaction(card, value) end
    local field = TAG_FIELDS[tag]
    return field ~= nil and card[field] == value
end

-- Calls fn(otherCard) for every other creature on the given side of the board
local function ForEachOtherCreature(field, perm, fn)
    for _, other in ipairs(field) do
        if other ~= perm then
            local oc = TTS.Cards[other.id]
            if oc and oc.type == "Creature" then fn(oc) end
        end
    end
end

function E:HasKeyword(perm, isRemote, keyword)
    local card = TTS.Cards[perm.id]
    if not card then return end

    -- Shielded is used up by the first damage it negates (E:DamageCreature), so it is
    -- state on the permanent: set when it enters (card.shielded) or by a spell
    if keyword == "shielded" then return perm.shielded and true or false end

    if keyword == "haste" then
        local allPerms = {}
        for _, p in ipairs(self.localState.field) do table.insert(allPerms, p) end
        for _, p in ipairs(self.remoteState.field) do table.insert(allPerms, p) end
        for _, p in ipairs(allPerms) do
            if p.id == "BOSS20" and p ~= perm then
                return false
            end
        end
    end

    -- Emperor Dagran Thaurissan: other denizens you control have Support
    if keyword == "support" then
        local teamField = isRemote and self.remoteState.field or self.localState.field
        for _, other in ipairs(teamField) do
            if other ~= perm and other.id == "BOSS18" then
                return true
            end
        end
    end

    -- Taken away for good by an effect (the loseKw op: Flare's Stealth). What a spell or Gear
    -- grants it afterwards still counts.
    if perm.lostKw and perm.lostKw[keyword] then
        return (perm.tempKw and perm.tempKw[keyword]) or (perm.permKw and perm.permKw[keyword]) or false
    end

    -- Keywords granted by tribal anthems on other creatures you control
    local granted = false
    ForEachOtherCreature(isRemote and self.remoteState.field or self.localState.field, perm, function(oc)
        local a = oc.anthem
        if a and a.kw and self:CardHasTag(card, a.tag, a.value) then
            for _, kw in ipairs(a.kw) do
                if kw == keyword then granted = true end
            end
        end
    end)
    if granted then return true end

    -- Keywords granted by a Settlement's aura (yours, or an enemy one's on your denizens)
    if card.type == "Creature" then
        self:SettlementAuras(card, isRemote, function(a)
            for _, kw in ipairs(a.kw or {}) do
                if kw == keyword then granted = true end
            end
        end)
        if granted then return true end
    end

    -- Keywords granted by spells until end of turn, or for good (Gear). A numbered one
    -- (the buff op's kwN: Thorns 2) adds its number to the card's own
    local temp = perm.tempKw and perm.tempKw[keyword]
    local lasting = perm.permKw and perm.permKw[keyword]
    if type(temp) == "number" or type(lasting) == "number" then
        return (tonumber(card[keyword]) or 0) + (tonumber(temp) or 0) + (tonumber(lasting) or 0)
    end
    if temp or lasting then return true end

    return card[keyword] or false
end

function E:GetCreatureStats(perm, isRemote)
    local card = TTS.Cards[perm.id]
    if not card or card.type ~= "Creature" then return 0, 0 end

    local p = (card.power or 0) + (perm.tempPower or 0) + (perm.permPower or 0)
    local t = (card.toughness or 0) + (perm.tempToughness or 0) + (perm.permToughness or 0)

    local checkField = isRemote and self.remoteState.field or self.localState.field
    local myLife = isRemote and self.remoteState.life or self.localState.life

    for _, other in ipairs(checkField) do
        if other ~= perm then
            if other.id == "BOSS18" then
                p = p + 1
                t = t + 1
            end
        end
    end

    if perm.id == "BOSS15" and myLife <= 10 then
        p = p + 3
    end

    -- Tribal anthems from other creatures, and this creature's own rally bonus
    local rally = card.rally
    ForEachOtherCreature(checkField, perm, function(oc)
        local a = oc.anthem
        if a and self:CardHasTag(card, a.tag, a.value) then
            p = p + (a.p or 0)
            t = t + (a.t or 0)
        end
        if rally and self:CardHasTag(oc, rally.tag, rally.value) then
            p = p + (rally.p or 0)
            t = t + (rally.t or 0)
        end
    end)

    -- Settlement auras: its controller's (anthem) and the other side's (enemyAnthem)
    self:SettlementAuras(card, isRemote, function(a)
        p = p + (a.p or 0)
        t = t + (a.t or 0)
    end)

    -- Solo encounter rules (Enrage)
    if self.encounter and self.EncounterStatBonus then
        local bp, bt = self:EncounterStatBonus(perm, isRemote)
        p, t = p + bp, t + bt
    end

    -- Enrage (the keyword): +2/+0 for each damage marked on it, the health it's missing
    -- (E.ENRAGE_PER_DAMAGE)
    if (perm.damage or 0) > 0 and self:HasKeyword(perm, isRemote, "enrage") then
        p = p + perm.damage * E.ENRAGE_PER_DAMAGE
    end

    return math.max(0, p), t
end

-- =========================================================================
-- SPELL EFFECTS ON CREATURES
-- Lingering spell effects remember the card that caused them (perm.spellEffects)
-- so the board can tuck that card under the creature while the effect lasts.
-- An entry stays only while the state it created is still on the creature.
-- =========================================================================
local LINGERING_OPS = { buff = true, shield = true, freeze = true, regen = true, shielded = true }

local function RecordSpellEffect(perm, op, card)
    local kind
    if op.op == "buff" then
        kind = op.perm and "perm" or "temp"
    elseif op.op == "shield" then
        kind = "temp"
    else
        kind = op.op
    end
    local harmful = (op.op == "freeze") or (op.op == "buff" and ((op.p or 0) < 0 or (op.t or 0) < 0))
    perm.spellEffects = perm.spellEffects or {}
    table.insert(perm.spellEffects, { id = card.id, kind = kind, harmful = harmful })
end

local function SpellEffectActive(perm, e)
    if e.kind == "freeze" then return perm.freezeUntap and true or false end
    if e.kind == "regen" then return perm.regenerateShield and true or false end
    if e.kind == "shielded" then return perm.shielded and true or false end
    local p, t = perm.tempPower or 0, perm.tempToughness or 0
    if e.kind == "perm" then p, t = perm.permPower or 0, perm.permToughness or 0 end
    if e.harmful then return p < 0 or t < 0 end
    return p > 0 or t > 0 or (e.kind == "temp" and perm.tempKw ~= nil) or (e.kind == "perm" and perm.permKw ~= nil)
end

-- Ids of the cards whose effects are currently on this creature (oldest first, no duplicates)
function E:GetPermEffectCards(perm)
    local ids, seen = {}, {}
    if not perm then return ids end
    local function add(id)
        if id and TTS.Cards[id] and not seen[id] then
            seen[id] = true
            table.insert(ids, id)
        end
    end
    if perm.spellEffects then
        for i = #perm.spellEffects, 1, -1 do
            if not SpellEffectActive(perm, perm.spellEffects[i]) then
                table.remove(perm.spellEffects, i)
            end
        end
        for _, e in ipairs(perm.spellEffects) do add(e.id) end
    end
    for _, e in ipairs(perm.dots or {}) do add(e.srcId) end
    for _, e in ipairs(perm.hots or {}) do add(e.srcId) end
    return ids
end

-- =========================================================================
-- STATE-BASED ACTIONS & DEATH TRIGGERS
-- =========================================================================
function E:HandleCreatureDeath(perm, isRemote)
    -- Both clients see every death and handle it by its own rules, even when the
    -- opponent's (mirrored) spell caused it
    if self.mirroring then
        self:RunMirrored(function() self:HandleCreatureDeath(perm, isRemote) end, false)
        return
    end
    local card = TTS.Cards[perm.id]
    if not card then return end

    self:CallSound("QueueCreature", "death", perm.id)

    self:DetachAttachments(perm, isRemote)

    if perm.id == "BOSS09" then
        self:DrawCardFor(isRemote)
        self:Log(L("log.diedDrew", TTS:CardName(card)), "ACTION")
    end

    for _, other in ipairs(isRemote and self.localState.field or self.remoteState.field) do
        -- PvP: both clients see the death; the Baron's controller sends the damage to us
        if other.id == "BOSS25" and (isRemote or self.isSolo) then
            self:DamagePlayer(isRemote, 2, "BOSS25")
        end
    end

    for _, other in ipairs(isRemote and self.remoteState.field or self.localState.field) do
        if other.id == "BOSS24" and other ~= perm then
            self:DrawCardFor(isRemote)
            self:Log(L("log.siphonDrew", TTS:CardName("BOSS24")), "ACTION")
        end
    end

    -- Data-driven death trigger, resolved by the creature's controller
    if card.onDeath and self.inMatch then
        self:ResolveEffect(card.onDeath, card, isRemote)
    end

    if self.inMatch then
        self:RunEncounterRules("onCreatureDeath", perm, isRemote)
    end
end

-- Puts a card that left the battlefield into a graveyard, hand or library (front = on top).
-- Tokens only exist on the battlefield, so one that would go anywhere else vanishes.
function E:PutInZone(zone, cardId, front)
    local c = TTS.Cards[cardId]
    if c and c.isToken then return false end
    if front then table.insert(zone, 1, cardId) else table.insert(zone, cardId) end
    return true
end

-- Sides in the order deaths are checked: the side whose turn it is first, so both PvP
-- clients put denizens that die together into graveyards (and run their Martyrdoms) in the
-- same order. Each client checking its own side first left the order differing, and
-- Whitemane returns the last denizen put into the graveyard.
local ACTIVE_SIDE_FIRST = { [true] = { false, true }, [false] = { true, false } }

-- Returns the first creature (isRemote, index, perm) with lethal damage, or nil
local function FindLethalCreature(self)
    for _, isRemote in ipairs(ACTIVE_SIDE_FIRST[self.isMyTurn and true or false]) do
        local field = isRemote and self.remoteState.field or self.localState.field
        for i = #field, 1, -1 do
            local perm = field[i]
            if IsCreaturePerm(perm) then
                local _, effT = self:GetCreatureStats(perm, isRemote)
                if (perm.damage or 0) >= effT or effT <= 0 then
                    return isRemote, i, perm
                end
            end
        end
    end
end

-- Puts every creature with lethal damage into its graveyard, one at a time, until none are
-- left. Death triggers can kill more creatures; a call made while a check is already running
-- is picked up by the running loop instead of re-entering it.
function E:CheckStateBasedActions()
    if self.checkingSBA then return end
    self.checkingSBA = true
    while self.inMatch do
        local isRemote, i, perm = FindLethalCreature(self)
        if not perm then break end
        local card = TTS.Cards[perm.id]
        local st = isRemote and self.remoteState or self.localState
        if perm.regenerateShield then
            perm.damage = 0
            perm.tapped = true
            perm.regenerateShield = false
            if isRemote then
                self:Log(L("log.regeneratedOpp", self.opponent, TTS:CardName(card)), "ACTION")
            else
                self:Log(L("log.regenerated", TTS:CardName(card)), "ACTION")
            end
        else
            table.remove(st.field, i)
            self:PutInZone(st.graveyard, perm.id)
            if isRemote then
                self:Log(L("log.destroyedOpp", self.opponent, TTS:CardName(card)), "COMBAT")
            else
                self:Log(L("log.died", TTS:CardName(card)), "COMBAT")
            end
            self:HandleCreatureDeath(perm, isRemote)
        end
    end
    self.checkingSBA = false
    self:CallDisplay("PlayHitSounds")

    self:RefreshUI()
end

-- Destroys a creature wherever it is (used by spell effects).
function E:DestroyCreature(perm)
    local isRemote, idx = self:FindPerm(perm)
    if not idx then return end
    local st = isRemote and self.remoteState or self.localState
    table.remove(st.field, idx)
    self:PutInZone(st.graveyard, perm.id)
    local card = TTS.Cards[perm.id]
    self:Log(L("log.destroyed", card and TTS:CardName(card) or perm.id), "COMBAT")
    self:HandleCreatureDeath(perm, isRemote)
end

-- =========================================================================
-- SPELL EFFECT ENGINE
-- Every class spell carries an `effect = { target = <spec>, ops = { ... } }` table, and creature
-- cards may carry `etb`, `onAttack` and `onDeath` tables of the same shape.
-- Everything resolves from the caster's point of view (casterIsRemote): "enemy" and "friendly"
-- are relative to the caster, so the same card works for the player and for the AI.
-- =========================================================================
local SPELL_TARGET_UI = {
    enemy_creature    = "CREATURE",
    friendly_creature = "CREATURE",
    creature          = "CREATURE",
    enemy_any         = "ANY",
    creature_or_enemy = "ANY",
    friendly_any      = "ANY",
    any               = "ANY",
    enemy_player      = "PLAYER",
    player            = "PLAYER",
}

-- What a card targets as it's cast: a spell's effect.target, or a creature's targeted
-- Arrival (etb.target, chosen as it's cast like a spell's)
function E:GetCardTargetSpec(card)
    if not card then return nil end
    if card.effect and card.effect.target then return card.effect.target end
    if card.type == "Creature" and card.etb and card.etb.target then return card.etb.target end
    return nil
end

-- Whether anything on the board is a legal target for the local player's spec
-- (card: whose conditions on its target count too, E:CardAllowsTarget)
function E:HasLegalTarget(spec, card)
    if self:IsValidSpellTarget(spec, "PLAYER", false, false) or self:IsValidSpellTarget(spec, "PLAYER", true, false) then
        return true
    end
    for _, isRemote in ipairs({ false, true }) do
        for _, perm in ipairs(isRemote and self.remoteState.field or self.localState.field) do
            if IsCreaturePerm(perm) and self:IsValidSpellTarget(spec, "CREATURE", isRemote, false)
                and not self:IsHexproofAgainst(perm, isRemote, false)
                and (not card or self:CardAllowsTarget(card, { kind = "CREATURE", isRemote = isRemote, perm = perm })) then
                return true
            end
        end
    end
    return false
end

function E:GetSpellTargetType(card)
    local spec = self:GetCardTargetSpec(card)
    if not spec then return nil end
    -- A creature with nothing to target is cast as usual; its Arrival does nothing
    if not card.effect and not self:HasLegalTarget(spec, card) then return nil end
    return SPELL_TARGET_UI[spec]
end

-- isRemote is the side the target is on; casterIsRemote the side casting
function E:IsValidSpellTarget(spec, kind, isRemote, casterIsRemote)
    local isEnemy = (isRemote and true or false) ~= (casterIsRemote and true or false)
    if spec == "enemy_creature" then return kind == "CREATURE" and isEnemy end
    if spec == "friendly_creature" then return kind == "CREATURE" and not isEnemy end
    if spec == "creature" then return kind == "CREATURE" end
    if spec == "enemy_any" then return isEnemy end
    -- Any denizen (yours too: an Enrage one hits harder hurt) or the opponent, not yourself
    if spec == "creature_or_enemy" then return kind == "CREATURE" or isEnemy end
    if spec == "friendly_any" then return not isEnemy end
    if spec == "any" then return true end
    if spec == "enemy_player" then return kind == "PLAYER" and isEnemy end
    if spec == "player" then return kind == "PLAYER" end
    return false
end

-- True if the caster may not target this creature (an opponent's Hexproof creature)
function E:IsHexproofAgainst(perm, isRemote, casterIsRemote)
    if (isRemote and true or false) == (casterIsRemote and true or false) then return false end
    return self:HasKeyword(perm, isRemote, "hexproof") and true or false
end

-- Whether the player's current targeting (or the one given) would accept this target.
-- kind "PLAYER" or "CREATURE"; perm for creatures. Used to highlight what can be chosen.
function E:IsValidTargetNow(kind, isRemote, perm, targeting)
    local t = targeting or self.targeting
    if not t then return false end
    isRemote = isRemote and true or false
    if kind == "CREATURE" and not IsCreaturePerm(perm) then return false end
    if t.targetMode == "ABILITY" then
        local source = t.sourcePerm or self.localState.field[t.sourceIndex]
        if not source then return false end
        return self:IsValidAbilityTarget(source, false, { kind = kind, isRemote = isRemote, perm = perm })
    end
    local card = TTS.Cards[t.cardId]
    local spec = self:GetCardTargetSpec(card)
    if not spec or not self:IsValidSpellTarget(spec, kind, isRemote, false) then return false end
    if kind == "CREATURE" and self:IsHexproofAgainst(perm, isRemote, false) then return false end
    -- The spell's conditions on its target (op.only: "destroy target Shadow denizen")
    if not self:CardAllowsTarget(card, { kind = kind, isRemote = isRemote, perm = perm }) then return false end
    return true
end

-- Builds the list of things an op applies to: {kind="PLAYER"|"CREATURE", isRemote=bool, perm=perm}
-- filter = { tag, value } keeps only creatures with that tag. op (optional): its conditions
-- (op.only, E:OpAllows) keep only the denizens they allow from "each ..." lists.
-- to = "attackers": the enemy denizens that are attacking (a Trap's, Traps.lua).
-- to = "strongest_enemy": the enemy denizen with the most power that the op allows (a
-- Martyrdom's or Arrival's own pick, not a target: Warded doesn't stop it).
function E:CollectSpellTargets(to, tgt, casterIsRemote, filter, op)
    local cr = casterIsRemote and true or false
    local list = {}
    if to == "target" then
        if tgt then list[1] = tgt end
    elseif to == "self_player" then
        list[1] = { kind = "PLAYER", isRemote = cr }
    elseif to == "enemy_player" then
        list[1] = { kind = "PLAYER", isRemote = not cr }
    else
        local function add(isRemote)
            local field = isRemote and self.remoteState.field or self.localState.field
            for _, perm in ipairs(field) do
                if IsCreaturePerm(perm) and (not filter or self:CardHasTag(TTS.Cards[perm.id], filter.tag, filter.value)) then
                    table.insert(list, { kind = "CREATURE", isRemote = isRemote, perm = perm })
                end
            end
        end
        if to == "enemy_creatures" or to == "all_creatures" or to == "strongest_enemy" or to == "attackers" then add(not cr) end
        if to == "friendly_creatures" or to == "all_creatures" then add(cr) end
        if op and op.only then
            for i = #list, 1, -1 do
                if not self:OpAllows(op, list[i]) then table.remove(list, i) end
            end
        end
        if to == "attackers" then
            for i = #list, 1, -1 do
                if not list[i].perm.isAttacking then table.remove(list, i) end
            end
        end
        if to == "strongest_enemy" then
            local best, bestP
            for _, d in ipairs(list) do
                local p = self:GetCreatureStats(d.perm, d.isRemote)
                if not bestP or p > bestP then best, bestP = d, p end
            end
            list = { best }
        end
    end
    return list
end

local function CreatureName(perm)
    local c = TTS.Cards[perm.id]
    return c and TTS:CardName(c) or perm.id
end

-- "you" for the player, the opponent's name for the other side
function E:SideName(isRemote)
    return isRemote and (self.opponent or L("side.opponent")) or L("side.you")
end

-- Display name for the target of an over-time effect
local function TargetName(self, d)
    if d.kind == "PLAYER" then
        return self:SideName(d.isRemote)
    end
    return "|cFFFFD200" .. CreatureName(d.perm) .. "|r"
end

local SPELL_OPS = {}

-- Marks n damage on a creature, unless it is Shielded: then this instance of damage is
-- negated and the creature loses Shielded. Returns the damage actually marked.
-- srcId: the card dealing it (for its slay sound, E:PlayHitSounds).
function E:DamageCreature(perm, n, srcId)
    if n <= 0 then return 0 end
    if perm.shielded then
        perm.shielded = nil
        self:Log(L("log.shieldedAbsorbed", CreatureName(perm)), "COMBAT")
        return 0
    end
    perm.damage = (perm.damage or 0) + n
    self:NoteSoundHit(srcId, perm)
    return n
end

-- Damage marked since deaths were last checked: { src = card id or nil, dst = perm }
function E:NoteSoundHit(srcId, perm)
    if not TTS.Sound then return end
    self.soundHits = self.soundHits or {}
    table.insert(self.soundHits, { src = srcId, dst = perm })
end

-- Once deaths are checked: a denizen that destroyed another says its slay line, and one
-- that lived through damage with half its toughness or less left its hurt line
function E:PlayHitSounds()
    local hits = self.soundHits
    self.soundHits = nil
    if not hits or not self.inMatch then return end
    local slew, hurt = {}, {}
    for _, h in ipairs(hits) do
        local dstRemote, idx = self:FindPerm(h.dst)
        if not idx then
            if h.src and h.src ~= h.dst.id and not slew[h.src] then
                slew[h.src] = true
                TTS.Sound:QueueCreature("slay", h.src)
            end
        elseif not hurt[h.dst] and (h.dst.damage or 0) > 0 then
            local _, t = self:GetCreatureStats(h.dst, dstRemote)
            if (t - h.dst.damage) * 2 <= t then
                hurt[h.dst] = true
                TTS.Sound:QueueCreature("hurt", h.dst.id)
            end
        end
    end
end

SPELL_OPS.damage = function(self, op, d, card, cr)
    local n = op.n
    if d.kind == "PLAYER" then
        self:DamagePlayer(d.isRemote, n, card.id)
    else
        if op.bonusIfTapped and d.perm.tapped then n = n + op.bonusIfTapped end
        if self:DamageCreature(d.perm, n, card.id) > 0 then
            self:Log(L("log.dealtDamage", TTS:CardName(card), n, CreatureName(d.perm)), "COMBAT")
        end
    end
end

SPELL_OPS.heal = function(self, op, d, card, cr)
    if d.kind == "PLAYER" then
        local st = d.isRemote and self.remoteState or self.localState
        st.life = st.life + op.n
        self:Log(L("log.restoredLife", TTS:CardName(card), op.n, self:SideName(d.isRemote)), "ACTION")
    else
        -- Damage clears at end of turn, so on a creature the heal is a permanent +0/+t
        d.perm.damage = math.max(0, (d.perm.damage or 0) - op.n)
        if op.t then
            d.perm.permToughness = (d.perm.permToughness or 0) + op.t
            self:Log(L("log.affected", TTS:CardName(card), CreatureName(d.perm)), "ACTION")
        else
            self:Log(L("log.healed", TTS:CardName(card), CreatureName(d.perm), op.n), "ACTION")
        end
    end
end

SPELL_OPS.buff = function(self, op, d, card, cr)
    if d.kind ~= "CREATURE" then return end
    local perm = d.perm
    if op.perm then
        perm.permPower = (perm.permPower or 0) + (op.p or 0)
        perm.permToughness = (perm.permToughness or 0) + (op.t or 0)
    else
        perm.tempPower = (perm.tempPower or 0) + (op.p or 0)
        perm.tempToughness = (perm.tempToughness or 0) + (op.t or 0)
    end
    if op.kw then
        -- A lasting buff (Gear) grants its keywords for as long as the denizen stays
        local key = op.perm and "permKw" or "tempKw"
        perm[key] = perm[key] or {}
        for _, kw in ipairs(op.kw) do perm[key][kw] = true end
    end
    if op.kwN then
        -- Numbered keywords: kwN = { fireShield = 2 } (Thorns 2), adding up with repeat casts
        local key = op.perm and "permKw" or "tempKw"
        perm[key] = perm[key] or {}
        for kw, n in pairs(op.kwN) do perm[key][kw] = (tonumber(perm[key][kw]) or 0) + n end
    end
    self:Log(L(card.subType == "Gear" and "log.equipped" or "log.affected", TTS:CardName(card), CreatureName(d.perm)), "ACTION")
end

SPELL_OPS.tap = function(self, op, d, card, cr)
    if d.kind ~= "CREATURE" then return end
    d.perm.tapped = true
    self:Log(L("log.wasTapped", CreatureName(d.perm)), "ACTION")
end

SPELL_OPS.freeze = function(self, op, d, card, cr)
    if d.kind ~= "CREATURE" then return end
    d.perm.tapped = true
    d.perm.freezeUntap = true
    self:Log(L("log.frozen", CreatureName(d.perm)), "ACTION")
end

-- Out of combat (a Trap's, before blocks: E:TriggerAttackTraps makes the attack again without it)
SPELL_OPS.stopAttack = function(self, op, d, card, cr)
    if d.kind ~= "CREATURE" then return end
    d.perm.isAttacking = nil
    self:Log(L("log.stoppedAttack", CreatureName(d.perm)), "COMBAT")
end

-- Takes keywords (op.lose) away for good, printed or granted (E:HasKeyword's lostKw)
SPELL_OPS.loseKw = function(self, op, d, card, cr)
    if d.kind ~= "CREATURE" then return end
    local perm = d.perm
    for _, kw in ipairs(op.lose or {}) do
        if self:HasKeyword(perm, d.isRemote, kw) then
            if perm.tempKw then perm.tempKw[kw] = nil end
            if perm.permKw then perm.permKw[kw] = nil end
            perm.lostKw = perm.lostKw or {}
            perm.lostKw[kw] = true
            self:Log(L("log.lostKeyword", CreatureName(perm), TTS.Tooltip:Def("keyword", kw, "name")), "ACTION")
        end
    end
end

SPELL_OPS.destroy = function(self, op, d, card, cr)
    if d.kind ~= "CREATURE" then return end
    local c = TTS.Cards[d.perm.id]
    if op.damaged and (d.perm.damage or 0) <= 0 then
        -- orElse: the op an undamaged target gets instead (Execute's permanent -0/-1)
        if op.orElse then
            SPELL_OPS[op.orElse.op](self, op.orElse, d, card, cr)
            return
        end
        self:Log(L("log.fizzleUndamaged", TTS:CardName(card), CreatureName(d.perm)), "ERROR")
        return
    end
    if op.nonColor and c and c.color == op.nonColor then
        self:Log(L("log.fizzleImmune", TTS:CardName(card), CreatureName(d.perm)), "ERROR")
        return
    end
    self:DestroyCreature(d.perm)
end

SPELL_OPS.tuck = function(self, op, d, card, cr)
    if d.kind ~= "CREATURE" then return end
    local isRemote, idx = self:FindPerm(d.perm)
    if not idx then return end
    local st = isRemote and self.remoteState or self.localState
    self:DetachAttachments(d.perm, isRemote)
    table.remove(st.field, idx)
    self:PutInZone(st.deck, d.perm.id, true)
    self:Log(L("log.tucked", TTS:CardName(card), CreatureName(d.perm)), "ACTION")
end

-- =========================================================================
-- RETURN TO HAND (Blink, and the "bounce" spell op)
-- A denizen on the battlefield goes back to its owner's hand. The Gear Cards on it go back
-- to the hand of whoever controls it (they cast them), out of that graveyard; anything else
-- attached falls off (E:DetachAttachments). An Add disappears instead; one borrowed until end
-- of turn goes back to the side it was taken from. A full hand sends a card to the graveyard
-- (its Gear stays there). In PvP the other client puts its own cards in its hand, and we only
-- count them. Returns true if the denizen left the battlefield.
-- =========================================================================
local HAND_LIMIT = 10   -- (CoreEngine.lua's MAX_HAND_SIZE)

-- The Gear Cards on a denizen, one id per copy: each records one lasting effect per lasting
-- buff it has (E:GetPermEffectCards' perm.spellEffects), so its entries are counted in those
local function GearOn(perm)
    local entries, out = {}, {}
    for _, e in ipairs(perm.spellEffects or {}) do
        local c = TTS.Cards[e.id]
        if c and c.subType == "Gear" and e.kind == "perm" then entries[e.id] = (entries[e.id] or 0) + 1 end
    end
    for id, n in pairs(entries) do
        local per = 0
        for _, op in ipairs((TTS.Cards[id].effect and TTS.Cards[id].effect.ops) or {}) do
            if op.op == "buff" and op.perm then per = per + 1 end
        end
        for _ = 1, math.max(1, math.floor(n / math.max(1, per))) do out[#out + 1] = id end
    end
    table.sort(out)
    return out
end

-- Takes one copy of cardId out of a side's graveyard into its hand (the latest copy put there).
-- Returns true if it went to the hand.
function E:GraveyardToHand(isRemote, cardId)
    local st = isRemote and self.remoteState or self.localState
    local at
    for i = #st.graveyard, 1, -1 do
        if st.graveyard[i] == cardId then at = i; break end
    end
    if not at then return false end
    if isRemote and not self.isSolo then
        -- (their hand is a count here: full, it stays put on their client too)
        if (st.handCount or 0) >= HAND_LIMIT then return false end
        table.remove(st.graveyard, at)
        st.handCount = (st.handCount or 0) + 1
        return true
    end
    if #st.hand >= HAND_LIMIT then return false end
    table.remove(st.graveyard, at)
    table.insert(st.hand, cardId)
    if isRemote then st.handCount = #st.hand end
    return true
end

function E:ReturnToHand(perm, reason)
    local isRemote, idx = self:FindPerm(perm)
    if not idx then return false end
    local card = TTS.Cards[perm.id]
    -- Its Gear goes back to its controller's hand with it
    for _, gearId in ipairs(GearOn(perm)) do
        if self:GraveyardToHand(isRemote, gearId) then
            self:Log(L("log.gearReturned", TTS:CardName(gearId), CreatureName(perm)), "ACTION")
        end
    end
    perm.spellEffects = nil
    local ownerRemote = isRemote
    for i = #self.stolenCreatures, 1, -1 do
        local entry = self.stolenCreatures[i]
        if entry.perm == perm then
            ownerRemote = entry.isRemoteOwner
            table.remove(self.stolenCreatures, i)
        end
    end
    self:DetachAttachments(perm, isRemote)
    isRemote, idx = self:FindPerm(perm)   -- (dropped Gear may have joined the field)
    if not idx then return false end
    table.remove((isRemote and self.remoteState or self.localState).field, idx)
    perm.isAttacking = nil

    local name = CreatureName(perm)
    if card and card.isToken then
        self:Log(L("log.returnedToken", name), "ACTION")
        return true
    end
    local owner = ownerRemote and self.remoteState or self.localState
    -- The opponent's hand is only a count here; a full one sends the card to their
    -- graveyard, as their own client does
    local counted = ownerRemote and not self.isSolo
    local inHand = counted and (owner.handCount or 0) or #owner.hand
    if inHand >= HAND_LIMIT then
        self:PutInZone(owner.graveyard, perm.id)
        self:Log(L("log.returnedHandFull", name), "ACTION")
        return true
    elseif counted then
        owner.handCount = (owner.handCount or 0) + 1
    else
        table.insert(owner.hand, perm.id)
        if ownerRemote then owner.handCount = #owner.hand end
    end
    self:Log(L(reason == "blink" and "log.blinked" or "log.returned", name), "ACTION")
    return true
end

SPELL_OPS.bounce = function(self, op, d, card, cr)
    if d.kind ~= "CREATURE" then return end
    self:ReturnToHand(d.perm)
end

-- Takes an enemy creature for the caster (until end of turn with untilEnd)
SPELL_OPS.steal = function(self, op, d, card, cr)
    if d.kind ~= "CREATURE" then return end
    local isRemote, idx = self:FindPerm(d.perm)
    if not idx or isRemote == cr then return end
    if op.maxPower then
        local effP = self:GetCreatureStats(d.perm, isRemote)
        if effP > op.maxPower then
            self:Log(L("log.fizzlePowerful", TTS:CardName(card), CreatureName(d.perm)), "ERROR")
            return
        end
    end
    self:GainControl(d.perm, cr, op.untilEnd)
    if op.untilEnd then
        self:Log(L("log.controlTemp", TTS:CardName(card), self:SideName(cr), CreatureName(d.perm)), "ACTION")
    else
        self:Log(L("log.control", TTS:CardName(card), self:SideName(cr), CreatureName(d.perm)), "ACTION")
    end
end

-- Mirroring an over-time effect or shield the opponent put on a player: their client ticks
-- it and sends its effects (ACTION:EFFECTS), which replace st.mirror. Shown here straight
-- away, so the tracker doesn't depend on that message arriving.
local function MirrorPlayerEffects(self, d)
    local st = d.isRemote and self.remoteState or self.localState
    st.mirror = st.mirror or { shield = 0, dots = {}, hots = {} }
    return st.mirror
end

SPELL_OPS.dot = function(self, op, d, card, cr)
    local holder = d.perm
    if d.kind == "PLAYER" then
        if self.mirroring then   -- the caster's client ticks it
            table.insert(MirrorPlayerEffects(self, d).dots, { n = op.n, turns = op.turns, src = card.id, srcId = card.id })
            return
        end
        holder = d.isRemote and self.remoteState or self.localState
    end
    holder.dots = holder.dots or {}
    table.insert(holder.dots, { n = op.n, turns = op.turns, src = card.id, srcId = card.id, byRemote = cr })
    if d.kind == "PLAYER" then
        self:Log(L("log.dot", TTS:CardName(card), TargetName(self, d), op.n, op.turns), "ACTION")
    else
        self:Log(L("log.dotCreature", TTS:CardName(card), TargetName(self, d), op.turns), "ACTION")
    end
end

SPELL_OPS.hot = function(self, op, d, card, cr)
    local holder = d.perm
    if d.kind == "PLAYER" then
        if self.mirroring then   -- the caster's client ticks it
            table.insert(MirrorPlayerEffects(self, d).hots, { n = op.n, turns = op.turns, src = card.id, srcId = card.id })
            return
        end
        holder = d.isRemote and self.remoteState or self.localState
    end
    holder.hots = holder.hots or {}
    table.insert(holder.hots, { n = op.n, turns = op.turns, src = card.id, srcId = card.id, byRemote = cr })
    if d.kind == "PLAYER" then
        self:Log(L("log.hot", TTS:CardName(card), TargetName(self, d), op.n, op.turns), "ACTION")
    else
        self:Log(L("log.hotCreature", TTS:CardName(card), TargetName(self, d), op.turns), "ACTION")
    end
end

SPELL_OPS.shield = function(self, op, d, card, cr)
    if d.kind == "PLAYER" then
        if self.mirroring then   -- the caster's client tracks it
            local m = MirrorPlayerEffects(self, d)
            m.shield = (m.shield or 0) + op.n
            return
        end
        local st = d.isRemote and self.remoteState or self.localState
        st.damageShield = (st.damageShield or 0) + op.n
        self:Log(L("log.shieldPlayer", TTS:CardName(card), op.n, self:SideName(d.isRemote)), "ACTION")
    elseif not op.playerOnly then
        d.perm.tempToughness = (d.perm.tempToughness or 0) + op.n
        self:Log(L("log.shieldCreature", TTS:CardName(card), CreatureName(d.perm), op.n), "ACTION")
    end
end

SPELL_OPS.regen = function(self, op, d, card, cr)
    if d.kind ~= "CREATURE" then return end
    d.perm.regenerateShield = true
end

-- Grants the Shielded keyword (lasts until it negates an instance of damage)
SPELL_OPS.shielded = function(self, op, d, card, cr)
    if d.kind ~= "CREATURE" then return end
    d.perm.shielded = true
    self:Log(L("log.shieldedGained", TTS:CardName(card), CreatureName(d.perm)), "ACTION")
end

SPELL_OPS.dispel = function(self, op, d, card, cr)
    if d.kind ~= "CREATURE" then return end
    local perm = d.perm
    if d.isRemote ~= cr then
        -- strip beneficial effects from an enemy
        if (perm.tempPower or 0) > 0 then perm.tempPower = 0 end
        if (perm.tempToughness or 0) > 0 then perm.tempToughness = 0 end
        if (perm.permPower or 0) > 0 then perm.permPower = 0 end
        if (perm.permToughness or 0) > 0 then perm.permToughness = 0 end
        perm.tempKw = nil
        perm.permKw = nil
        perm.regenerateShield = nil
        perm.shielded = nil
        perm.hots = nil
    else
        -- cleanse harmful effects from our own creature
        if (perm.tempPower or 0) < 0 then perm.tempPower = 0 end
        if (perm.tempToughness or 0) < 0 then perm.tempToughness = 0 end
        if (perm.permPower or 0) < 0 then perm.permPower = 0 end
        if (perm.permToughness or 0) < 0 then perm.permToughness = 0 end
        perm.dots = nil
        perm.freezeUntap = nil
    end
    self:Log(L("log.dispelled", TTS:CardName(card), CreatureName(perm)), "ACTION")
end

-- Effects that do not iterate over targets; they act for the caster
local SPELL_GLOBAL_OPS = {}

SPELL_GLOBAL_OPS.draw = function(self, op, card, cr)
    for _ = 1, op.n do
        if not self.inMatch then break end
        self:DrawCardFor(cr)
    end
end

SPELL_GLOBAL_OPS.mana = function(self, op, card, cr)
    local pool = (cr and self.remoteState or self.localState).mana
    pool[op.color] = (pool[op.color] or 0) + op.n
    self:Log(L(cr and "log.manaAddedOpp" or "log.manaAddedYou", TTS:CardName(card), op.n, op.color, self.opponent or L("side.opponent")), "MANA")
end

-- Returns a creature card of the caster's choice from its graveyard (op.src = "any": or the
-- opponent's) to the battlefield. The player picks it, the AI takes its best. PvP: the
-- caster's client picks and sends ACTION:RAISE:<MINE|THEIRS>:<cardId>:<sourceCardId>.
SPELL_GLOBAL_OPS.raise = function(self, op, card, cr)
    if cr and not self.isSolo then return end
    local mine = cr and self.remoteState.graveyard or self.localState.graveyard
    local theirs = cr and self.localState.graveyard or self.remoteState.graveyard
    local function IsCreature(id) local c = TTS.Cards[id]; return c and c.type == "Creature" end
    -- Most recently put there first
    local function Newest(gy)
        local list = {}
        for i = #gy, 1, -1 do table.insert(list, gy[i]) end
        return list
    end

    local options = self.CardOptions(Newest(mine), IsCreature)
    if op.src == "any" then
        for _, o in ipairs(self.CardOptions(Newest(theirs), IsCreature)) do
            o.fromTheirs = true
            o.value = "THEIRS:" .. o.cardId
            o.text = L("choice.theirs", TTS:CardName(o.cardId))
            table.insert(options, o)
        end
    end
    if #options == 0 then
        self:Log(L("log.reanimateNone", TTS:CardName(card)), "ERROR")
        return
    end

    local function Raise(o)
        local gy = o.fromTheirs and theirs or mine
        local idx
        for i = #gy, 1, -1 do
            if gy[i] == o.cardId then idx = i; break end
        end
        if not idx then
            self:Log(L("log.reanimateNone", TTS:CardName(card)), "ERROR")
            return
        end
        table.remove(gy, idx)
        local cap = self:ReopenLastEffect(card.id)   -- (picked after the spell has resolved)
        self:Log(L(cr and "log.reanimatedOpp" or "log.reanimatedYou", TTS:CardName(card), TTS:CardName(o.cardId), self.opponent or L("side.opponent")), "ACTION")
        if not cr and not self.isSolo then
            TTS.Net:Send(self.opponent, string.format("ACTION:RAISE:%s:%s:%s", o.fromTheirs and "THEIRS" or "MINE", o.cardId, card.id))
        end
        self:PutCreatureOntoBattlefield(o.cardId, cr)
        self:EndEffectCapture(cap)
    end

    if cr then
        Raise(self:AIChooseCreatureCard(options))
    else
        self:AskChoice({ title = L("choice.raise", TTS:CardName(card)), options = options,
            onChoose = function(_, o) Raise(o) end })
    end
end

-- Creates op.n (default 1) copies of the token card op.id on the caster's battlefield. Each
-- remembers the card that made it (perm.tokenSource: its zone art, UI\Board.lua).
-- op.attacking (an Aggro's tokens): they come in Exhausted and attacking, in the attack being
-- declared (every client adds them the same way, as every client resolves the Aggro: field
-- indices stay in step). The AI's attack list is made after its Aggros, so they wait in
-- E.joiningAttackers for it (AI.lua E:AIDeclareAttack).
SPELL_GLOBAL_OPS.token = function(self, op, card, cr)
    local tok = TTS.Cards[op.id]
    if not tok then return end
    for _ = 1, op.n or 1 do
        if not self.inMatch then break end
        local perm = self:PutCreatureOntoBattlefield(op.id, cr, { source = card and card.id })
        if perm and op.attacking then
            perm.isAttacking, perm.tapped, perm.hasAttackedThisTurn = true, true, true
            local _, idx = self:FindPerm(perm)
            local bs = self.blockingState
            if idx and bs and bs.attackers then
                table.insert(bs.attackers, idx)
                if bs.attackerSet then bs.attackerSet[idx] = true end
            elseif idx then
                self.joiningAttackers = self.joiningAttackers or {}
                table.insert(self.joiningAttackers, idx)
            end
        end
    end
    self:Log(L(cr and "log.tokensOpp" or "log.tokensYou", TTS:CardName(card), op.n or 1, TTS:CardName(tok), self.opponent or L("side.opponent")), "ACTION")
end

-- Destroys Settlements (Cards: Settlement section above): op.side = "enemy" (the default),
-- "friendly" or "each". Nothing happens on a side without one.
-- The opponent's Traps (Traps.lua): the op.n oldest, or all of them
SPELL_GLOBAL_OPS.destroyTraps = function(self, op, card, cr) self:DestroyTraps(not cr, op.n) end

SPELL_GLOBAL_OPS.raze = function(self, op, card, cr)
    local side = op.side or "enemy"
    if side == "enemy" or side == "each" then self:RemoveSettlement(not cr, "razed", card) end
    if side == "friendly" or side == "each" then self:RemoveSettlement(cr, "razed", card) end
end

-- =========================================================================
-- CONDITIONS ON AN OP (op.only)
-- What a denizen must be for an op to touch it: color (a sphere in its cost, so a two-sphere
-- card counts as both), nonColor (no such sphere), minPower / maxPower (its power now),
-- maxCmc (its mana value), kw (a keyword it has), type (its creature type).
-- A single target that fails fizzles; "each ..." ops pass it by. Players always pass.
-- =========================================================================
function E:OpAllows(op, d)
    local w = op.only
    if not w or d.kind ~= "CREATURE" or not d.perm then return true end
    local c = TTS.Cards[d.perm.id]
    if not c then return false end
    local cost = c.cost or ""
    if w.color and not cost:find("{" .. w.color .. "}", 1, true) then return false end
    if w.nonColor and cost:find("{" .. w.nonColor .. "}", 1, true) then return false end
    if w.maxCmc and (c.cmc or 0) > w.maxCmc then return false end
    if w.type and c.creatureType ~= w.type then return false end
    if w.kw and not self:HasKeyword(d.perm, d.isRemote, w.kw) then return false end
    if w.minPower or w.maxPower then
        local p = self:GetCreatureStats(d.perm, d.isRemote)
        if w.minPower and p < w.minPower then return false end
        if w.maxPower and p > w.maxPower then return false end
    end
    return true
end

-- Whether a card's targeted ops all allow this target (the player's targeting, the AI's):
-- a spell's effect, or a denizen's targeted Arrival
function E:CardAllowsTarget(card, d)
    local eff = card and (card.effect or (card.type == "Creature" and card.etb))
    for _, op in ipairs((eff and eff.ops) or {}) do
        if op.to == "target" and op.only and not self:OpAllows(op, d) then return false end
    end
    return true
end

function E:ApplySpellOp(op, tgt, card, casterIsRemote)
    local cr = casterIsRemote and true or false
    local global = SPELL_GLOBAL_OPS[op.op]
    if global then
        global(self, op, card, cr)
        return
    end
    local handler = SPELL_OPS[op.op]
    if not handler then return end
    for _, d in ipairs(self:CollectSpellTargets(op.to, tgt, cr, op.filter, op)) do
        if not self.inMatch then return end
        if not self:OpAllows(op, d) then
            if op.to == "target" then self:Log(L("log.fizzleImmune", TTS:CardName(card), CreatureName(d.perm)), "ERROR") end
        else
            handler(self, op, d, card, cr)
            if d.kind == "CREATURE" and d.perm and LINGERING_OPS[op.op] then
                RecordSpellEffect(d.perm, op, card)
            end
        end
    end
end

-- Runs fn while mirroring the PvP opponent's own play. Both clients resolve every effect, but
-- what the opponent's client already tells us about is skipped here: damage to us (it sends
-- ACTION:DAMAGE) and the over-time effects and shields on players (it sends ACTION:EFFECTS).
-- mirror = false runs fn as our own play (an effect of ours triggered inside a mirrored one).
function E:RunMirrored(fn, mirror)
    local was = self.mirroring
    self.mirroring = (mirror ~= false)
    local ok, err = pcall(fn)
    self.mirroring = was
    if not ok then geterrorhandler()(err) end
end

-- Resolves an effect table ({ target, ops }) for the caster, then checks for deaths
function E:ResolveEffect(eff, card, casterIsRemote, tgt)
    if eff and eff.ops then
        self:RunMirrored(function()
            for _, op in ipairs(eff.ops) do
                if not self.inMatch then break end
                self:ApplySpellOp(op, tgt, card, casterIsRemote)
            end
        end, (casterIsRemote and not self.isSolo) and true or false)
    end
    if not self.inMatch then return end
    self:SyncEffects()
    self:CheckStateBasedActions()
end

-- What a card's effect did, for the board's What Just Happened button: E:Log's lines while it
-- resolves, and its target. E.lastEffect = { id, isRemote, lines, target = { id, foil } or
-- targetPlayer = whether it was the opponent }. An effect inside another one (returns nil
-- here) adds its lines to the outer one. It is one of Undo.lua's ENGINE_KEYS.
function E:BeginEffectCapture(cardId, isRemote, tgt)
    if self.effectCapture then return nil end
    local cap = { id = cardId, isRemote = isRemote and true or false, lines = {} }
    if tgt and tgt.kind == "PLAYER" then
        cap.targetPlayer = tgt.isRemote and true or false
    elseif tgt and tgt.perm then
        cap.target = { id = tgt.perm.id, foil = self:IsPermFoil(tgt.perm, tgt.isRemote) }
    end
    self.effectCapture = cap
    return cap
end

function E:EndEffectCapture(cap)
    if not cap then return end
    self.effectCapture = nil
    self.lastEffect = cap
end

-- For what an effect does after it has resolved (a raise's choice, PvP damage the opponent's
-- client sends us): if it's still the last effect (cardId), carries on capturing into it.
-- Ended by E:EndEffectCapture.
function E:ReopenLastEffect(cardId)
    local cap = self.lastEffect
    if self.effectCapture or not cap or cap.id ~= cardId then return nil end
    self.effectCapture = cap
    return cap
end

function E:ResolveSpell(card, tgt, casterIsRemote)
    if casterIsRemote then
        self:Log(L("log.resolvedOpp", self.opponent or L("side.opponentCap"), TTS:CardTypeName(card), TTS:CardName(card)), "ACTION")
    else
        self:Log(L("log.resolved", TTS:CardTypeName(card), TTS:CardName(card)), "ACTION")
    end
    local cap = self:BeginEffectCapture(card.id, casterIsRemote, tgt)
    if card.subType == "Gear" then self:RecoverWorkshops(casterIsRemote) end
    self:ResolveEffect(card.effect, card, casterIsRemote, tgt)
    self:EndEffectCapture(cap)
end

-- Workshop (keyword): casting a Gear Card Recovers the caster's Exhausted Workshop prayers,
-- each once a turn (perm.workshopUsed, cleared in E:UntapSide). Runs as the Gear resolves on
-- every client, so a PvP opponent's board matches without a message of its own.
function E:RecoverWorkshops(casterIsRemote)
    for _, perm in ipairs((casterIsRemote and self.remoteState or self.localState).field) do
        local c = TTS.Cards[perm.id]
        if c and c.workshop and perm.tapped and not perm.workshopUsed then
            perm.tapped = false
            perm.workshopUsed = true
            self:Log(L("log.workshopRecovered", TTS:CardName(c)), "MANA")
        end
    end
end

-- A prayer's Arrival (card.etb, untargeted ops only) as it comes into play, on every client
function E:OnPrayerArrive(card, isRemote)
    if not (card and card.etb and self.inMatch) then return end
    local cap = self:BeginEffectCapture(card.id, isRemote)
    self:ResolveEffect(card.etb, card, isRemote)
    self:EndEffectCapture(cap)
end

-- A prayer has just been Exhausted for mana: one that uses itself up may now leave the
-- battlefield for its owner's graveyard (card.deplete counts down perm.uses; card.manaBurst
-- goes at once, destroying it is the cost). Run by every client in the same order as the
-- taps, so field indices in later messages still agree. Returns true if it left.
function E:AfterPrayerTap(perm, isRemote)
    local card = TTS.Cards[perm.id]
    if not card or card.type ~= "Land" then return false end
    local logKey
    if card.manaBurst then
        logKey = "log.prayerDestroyed"
    elseif card.deplete then
        perm.uses = (perm.uses or card.deplete) - 1
        if perm.uses <= 0 then logKey = "log.prayerDepleted" end
    end
    if not logKey then return false end
    local st = isRemote and self.remoteState or self.localState
    for i, p in ipairs(st.field) do
        if p == perm then
            table.remove(st.field, i)
            table.insert(st.graveyard, perm.id)
            self:Log(L(logKey, TTS:CardName(card)), "MANA")
            return true
        end
    end
    return false
end

-- Damage / healing over time. Each effect ticks at the start of its caster's turn
-- (byRemote = cast by the opponent / AI).
local function TickList(list, isRemoteTurn, apply)
    if not list then return end
    for i = #list, 1, -1 do
        local e = list[i]
        if (e.byRemote or false) == isRemoteTurn then
            apply(e)
            e.turns = e.turns - 1
            if e.turns <= 0 then table.remove(list, i) end
        end
    end
end

function E:TickOverTime(isRemoteTurn)
    isRemoteTurn = isRemoteTurn and true or false
    for _, isRemote in ipairs({ false, true }) do
        local st = isRemote and self.remoteState or self.localState
        -- (UI\TargetFX.lua flies each tick's number from its icon on the player's effect bar)
        TickList(st.hots, isRemoteTurn, function(e)
            if TTS.NoteOverTimeTick then pcall(TTS.NoteOverTimeTick, isRemote, "hot", e.srcId) end
            st.life = st.life + e.n
            self:Log(L("log.restoredLife", TTS:ReasonText(e.src), e.n, self:SideName(isRemote)), "ACTION")
            -- PvP: only the client that cast it ticks it, so tell the other one
            if not self.isSolo then
                TTS.Net:Send(self.opponent, string.format("ACTION:HEAL:%d:%s:%s", e.n, isRemote and "THEIRS" or "MINE", e.src or ""))
            end
        end)
        TickList(st.dots, isRemoteTurn, function(e)
            if TTS.NoteOverTimeTick and self.inMatch then pcall(TTS.NoteOverTimeTick, isRemote, "dot", e.srcId) end
            if self.inMatch then self:DamagePlayer(isRemote, e.n, e.src) end
        end)
        for _, perm in ipairs(st.field) do
            if IsCreaturePerm(perm) then
                -- Damage on creatures wears off each turn, so on a creature each tick is a
                -- lasting +0/+1 (healing) or -0/-1 (damage) instead
                TickList(perm.hots, isRemoteTurn, function(e)
                    perm.permToughness = (perm.permToughness or 0) + 1
                    self:Log(L("log.hotToughness", TTS:ReasonText(e.src), CreatureName(perm)), "ACTION")
                end)
                TickList(perm.dots, isRemoteTurn, function(e)
                    perm.permToughness = (perm.permToughness or 0) - 1
                    self:Log(L("log.dotToughness", TTS:ReasonText(e.src), CreatureName(perm)), "COMBAT")
                end)
            end
        end
    end
    if self.inMatch then
        self:SyncEffects()
        self:CheckStateBasedActions()
    end
end

-- =========================================================================
-- SETTLEMENTS
-- A Settlement (type = "Settlement") is a permanent that isn't a denizen: it can't attack, block
-- or be damaged, and nothing that targets or sweeps denizens touches it. Each player has at
-- most one: playing another sends the current one to its owner's graveyard first. It sits in
-- its side's field list like a prayer does (so field indices, undo and spectating need nothing
-- of their own); the board draws it at the start of the prayer row (UI\Board.lua).
-- Card fields, any mix of them:
--   etb         = { ops }   Arrival: untargeted ops as it comes into play
--   anthem      = { tag, value, p, t, kw }   your denizens with the tag get +p/+t (and keywords)
--   enemyAnthem = { tag, value, p, t, kw }   the same on the opponent's denizens
--   onTurnStart = { ops }   at the start of each of its controller's turns
--   ability     = { tap, cost, target, tapped, ops }   used like a denizen's activated ability:
--                 tap = Exhaust it (once a turn: it Recovers in your Recover step), cost = mana,
--                 target = a spell target spec, tapped = the target must be Exhausted
-- Removed by the "raze" spell op (SPELL_GLOBAL_OPS.raze).
-- =========================================================================
local function IsSettlementPerm(perm)
    local c = perm and TTS.Cards[perm.id]
    return (c and c.type == "Settlement") and true or false
end

-- A side's Settlement and its field index, or nil
function E:GetSettlement(isRemote)
    local st = isRemote and self.remoteState or self.localState
    for i, p in ipairs(st and st.field or {}) do
        if IsSettlementPerm(p) then return p, i end
    end
    return nil
end

-- What casting a card costs side isRemote: its printed cost, less a Settlement's Gear
-- discount (card.gearDiscount, Ratchet): that much less generic mana for a Gear Card, never
-- below a total of 1
-- A Critter card costs what a denizen on its side's battlefield says (card.critterCost: Mr.
-- Bigglesworth makes them {1})
function E:CastCost(card, isRemote)
    local cost = card and card.cost or ""
    if card and card.isCritter then
        for _, p in ipairs((isRemote and self.remoteState or self.localState).field or {}) do
            local pc = TTS.Cards[p.id]
            if pc and pc.critterCost then return pc.critterCost end
        end
        return cost
    end
    if not (card and card.subType == "Gear") then return cost end
    local s = self:GetSettlement(isRemote)
    local n = s and TTS.Cards[s.id] and tonumber(TTS.Cards[s.id].gearDiscount)
    if not n then return cost end
    local generic = tonumber(cost:match("{(%d+)}")) or 0
    local cut = math.min(n, generic, math.max(0, (card.cmc or 0) - 1))
    if cut <= 0 then return cost end
    local rest = generic - cut
    return (cost:gsub("{%d+}", rest > 0 and ("{" .. rest .. "}") or "", 1))
end

-- Calls fn(aura) for each Settlement aura that reaches a denizen card on side isRemote: its own
-- side's Settlement's anthem and the other side's Settlement's enemyAnthem, if the tag matches
function E:SettlementAuras(card, isRemote, fn)
    if not (self.localState and self.remoteState) then return end
    local own = self:GetSettlement(isRemote)
    local oc = own and TTS.Cards[own.id]
    if oc and oc.anthem and self:CardHasTag(card, oc.anthem.tag, oc.anthem.value) then fn(oc.anthem) end
    local their = self:GetSettlement(not isRemote)
    local tc = their and TTS.Cards[their.id]
    if tc and tc.enemyAnthem and self:CardHasTag(card, tc.enemyAnthem.tag, tc.enemyAnthem.value) then fn(tc.enemyAnthem) end
end

-- Takes a side's Settlement off the battlefield, to its owner's graveyard. how: "replaced" (by a
-- new one; newId) or "razed" (by sourceCard's effect). Returns the card id, or nil if none.
function E:RemoveSettlement(isRemote, how, sourceCard, newId)
    local perm, idx = self:GetSettlement(isRemote)
    if not perm then return nil end
    local st = isRemote and self.remoteState or self.localState
    table.remove(st.field, idx)
    table.insert(st.graveyard, perm.id)
    if how == "replaced" then
        self:Log(L("log.settlementReplaced", TTS:CardName(perm.id), newId and TTS:CardName(newId) or ""), "ACTION")
    else
        local source = sourceCard and TTS:CardName(sourceCard) or L("side.card")
        if isRemote then
            self:Log(L("log.settlementRazedOpp", source, self.opponent or L("side.opponentCap"), TTS:CardName(perm.id)), "ACTION")
        else
            self:Log(L("log.settlementRazedYou", source, TTS:CardName(perm.id)), "ACTION")
        end
    end
    return perm.id
end

-- Puts a Settlement onto a side's battlefield (not cast: no mana, no network message), first
-- sending away the one already there, then runs its Arrival. Returns the new permanent.
function E:PutSettlementOntoBattlefield(cardId, isRemote)
    local card = TTS.Cards[cardId]
    if not card then return nil end
    self:RemoveSettlement(isRemote, "replaced", nil, cardId)
    local perm = {
        id = cardId, tapped = false, sick = false,   -- an ability can be used the turn it arrives
        damage = 0, tempPower = 0, tempToughness = 0,
        uid = self:NewUid(),
        foil = self:IsFoil(cardId, isRemote),
    }
    table.insert((isRemote and self.remoteState or self.localState).field, perm)
    if card.etb and card.etb.ops and not card.etb.target and self.inMatch then
        local cap = self:BeginEffectCapture(card.id, isRemote)
        self:ResolveEffect(card.etb, card, isRemote)
        self:EndEffectCapture(cap)
    end
    -- An aura that takes toughness away (enemyAnthem) can leave a denizen at 0 or less;
    -- so can losing the one it replaced
    if self.inMatch then self:CheckStateBasedActions() end
    return perm
end

-- Runs a side's Settlement trigger (key: "onTurnStart"), if it has one. Both PvP clients run it
-- for both sides at the same moment (E:BeginTurn), mirrored for the opponent's.
function E:RunSettlementTrigger(key, isRemote)
    local perm = self:GetSettlement(isRemote)
    local card = perm and TTS.Cards[perm.id]
    local eff = card and card[key]
    if not (eff and eff.ops and self.inMatch) then return end
    local cap = self:BeginEffectCapture(card.id, isRemote)
    self:ResolveEffect(eff, card, isRemote)
    self:EndEffectCapture(cap)
end

-- =========================================================================
-- CREATURES ENTERING, CHANGING CONTROL, ATTACKING
-- =========================================================================
function E:NewUid()
    self.uidCounter = (self.uidCounter or (time() * 100)) + 1
    return self.uidCounter
end

-- A fresh battlefield entry for a creature card
function E:NewCreaturePerm(cardId, isRemote)
    return {
        id = cardId,
        tapped = false,
        sick = not self:HasKeyword({ id = cardId }, isRemote, "haste"),
        shielded = TTS.Cards[cardId] and TTS.Cards[cardId].shielded or nil,
        damage = 0,
        tempPower = 0,
        tempToughness = 0,
        uid = self:NewUid(),
        foil = self:IsFoil(cardId, isRemote),   -- cosmetic (E:IsPermFoil)
    }
end

-- Unique (keyword): a player can have only one copy of the card on their battlefield.
-- The copy that is already there is destroyed when another arrives (put onto the
-- battlefield by an effect, or gained control of); casting a second one isn't allowed.
function E:HasCopyOnField(cardId, isRemote, except)
    for _, p in ipairs((isRemote and self.remoteState or self.localState).field) do
        if p.id == cardId and p ~= except then return p end
    end
    return nil
end

-- A Unique card's copy on a side's battlefield: the same card, or one of its uniqueGroup
-- (Onyxia's five colours are one Unique denizen)
function E:FindUniqueCopy(cardId, isRemote, except)
    local card = TTS.Cards[cardId]
    local group = card and card.uniqueGroup
    if not group then return self:HasCopyOnField(cardId, isRemote, except) end
    for _, p in ipairs((isRemote and self.remoteState or self.localState).field) do
        local c = TTS.Cards[p.id]
        if p ~= except and (p.id == cardId or (c and c.uniqueGroup == group)) then return p end
    end
    return nil
end

function E:EnforceUnique(cardId, isRemote, newPerm)
    local card = TTS.Cards[cardId]
    if not (card and card.unique) then return end
    local old = self:FindUniqueCopy(cardId, isRemote, newPerm)
    if old then
        self:Log(L("log.uniqueReplaced", TTS:CardName(card)), "ACTION")
        self:DestroyCreature(old)
    end
end

-- Puts a creature card onto a side's battlefield (not cast: no mana, no network message)
-- and fires its enter trigger. Returns the new permanent. opts.tgt: its Arrival's target.
-- opts.spawned: made by an encounter rule, so it shows up as a token does (UI\Board.lua)
-- opts.source: the card id of what made it (a token's creator)
function E:PutCreatureOntoBattlefield(cardId, isRemote, opts)
    self:EnforceUnique(cardId, isRemote)
    local perm = self:NewCreaturePerm(cardId, isRemote)
    if opts and opts.ready then perm.sick = false end
    if opts and opts.spawned then perm.spawned = true end
    if opts and opts.source then perm.tokenSource = opts.source end
    table.insert((isRemote and self.remoteState or self.localState).field, perm)
    -- A token (or spawned card) sounds when its card shows instead (UI\Board.lua token spawns)
    local card = TTS.Cards[cardId]
    if not (card and card.isToken) and not perm.spawned then self:CallSound("QueueCreature", "enter", cardId) end
    self:OnCreatureEnter(perm, isRemote, opts and opts.tgt)
    return perm
end

-- Moves a creature to newControllerIsRemote's battlefield. untilEnd returns it at the end
-- of that controller's turn (see EndTurnCleanup).
function E:GainControl(perm, newControllerIsRemote, untilEnd)
    local fromRemote, idx = self:FindPerm(perm)
    if not idx then return end
    local from = fromRemote and self.remoteState.field or self.localState.field
    table.remove(from, idx)
    perm.tapped = false
    perm.isAttacking = nil
    if untilEnd then
        perm.sick = false
        table.insert(self.stolenCreatures, { perm = perm, isRemoteOwner = fromRemote, controllerIsRemote = newControllerIsRemote })
    else
        perm.sick = true
    end
    table.insert((newControllerIsRemote and self.remoteState or self.localState).field, perm)
    self:EnforceUnique(perm.id, newControllerIsRemote, perm)
end

-- The opposing creature an automatic trigger picks: the highest power one that passes `ok`
local function BestEnemyCreature(self, isRemote, ok)
    local best, bestP
    for _, p in ipairs(isRemote and self.localState.field or self.remoteState.field) do
        if IsCreaturePerm(p) and not self:IsHexproofAgainst(p, not isRemote, isRemote) and (not ok or ok(p)) then
            local pw = self:GetCreatureStats(p, not isRemote)
            if not bestP or pw > bestP then best, bestP = p, pw end
        end
    end
    return best
end

-- Enter-the-battlefield triggers for either side. tgt: the targeted Arrival's target
-- (etb.target), chosen as it was cast.
function E:OnCreatureEnter(perm, isRemote, tgt)
    local card = TTS.Cards[perm.id]
    if not card then return end

    if perm.id == "BOSS19" then
        for _, oppPerm in ipairs(isRemote and self.localState.field or self.remoteState.field) do
            if IsCreaturePerm(oppPerm) then
                self:DamageCreature(oppPerm, 3, perm.id)
            end
        end
        self:Log(L("log.boss.wyrmthalak", TTS:CardName(perm.id)), "COMBAT")
        self:CheckStateBasedActions()
    elseif perm.id == "BOSS12" then
        -- Whitemane returns the last other denizen put into her controller's graveyard
        local gy = isRemote and self.remoteState.graveyard or self.localState.graveyard
        for idx = #gy, 1, -1 do
            local resCardId = gy[idx]
            local resCard = TTS.Cards[resCardId]
            if resCard and resCard.type == "Creature" and resCardId ~= "BOSS12" then
                table.remove(gy, idx)
                self:PutCreatureOntoBattlefield(resCardId, isRemote)
                self:Log(L("log.resurrected", TTS:CardName("BOSS12"), TTS:CardName(resCard)), "ACTION")
                break
            end
        end
    elseif perm.id == "BOSS26" then
        local target = BestEnemyCreature(self, isRemote, function(p)
            return (self:GetCreatureStats(p, not isRemote)) <= 4
        end)
        if target then
            self:GainControl(target, isRemote, false)
            self:Log(L("log.boss.stole", TTS:CardName(perm.id), CreatureName(target)), "ACTION")
        end
    end

    if card.etb and self.inMatch then
        -- The solo AI doesn't choose: its targeted Arrival takes your strongest denizen
        if card.etb.target and not tgt and isRemote and self.isSolo then
            local best = BestEnemyCreature(self, isRemote, function(p)
                return self:CardAllowsTarget(card, { kind = "CREATURE", isRemote = not isRemote, perm = p })
            end)
            if best and self:IsValidSpellTarget(card.etb.target, "CREATURE", false, true) then
                tgt = { kind = "CREATURE", isRemote = false, perm = best }
            elseif self:IsValidSpellTarget(card.etb.target, "PLAYER", false, true) then
                -- No denizen to take: an Arrival that can hit you does (Rotting Dead)
                tgt = { kind = "PLAYER", isRemote = false }
            end
        end
        -- A targeted Arrival with no target (nothing to choose, or it has left) does nothing,
        -- except its parts that don't touch the target (a hero card's other Arrival talents,
        -- Systems\HeroTalents.lua, which share its one Arrival)
        if not card.etb.target or tgt then
            local cap = self:BeginEffectCapture(card.id, isRemote, tgt)
            self:ResolveEffect(card.etb, card, isRemote, tgt)
            self:EndEffectCapture(cap)
        else
            local rest = {}
            for _, op in ipairs(card.etb.ops or {}) do
                if op.to ~= "target" then rest[#rest + 1] = op end
            end
            if #rest > 0 then
                local cap = self:BeginEffectCapture(card.id, isRemote)
                self:ResolveEffect({ ops = rest }, card, isRemote)
                self:EndEffectCapture(cap)
            end
        end
    end

    if card.chainPull and self.inMatch then self:ChainPull(card, isRemote) end
end

-- =========================================================================
-- CHAIN PULL (card.chainPull)
-- As the denizen arrives, its controller searches their deck for a denizen of its faction
-- (any of them, if it has several; or, with no faction, its creature type) with a different name, reveals it, puts it in
-- their hand, then shuffles the deck. Pull one and the rest of its pack comes along.
-- The player picks (one button per name), the AI takes its most valuable. With nothing to
-- find, the deck is shuffled anyway; with a full hand, the card found goes to the graveyard.
-- PvP: the caster's client picks and sends ACTION:CHAINPULL:<cardId or NONE>:<sourceCardId>,
-- and the other side moves one card from their deck count to their hand count (or graveyard).
-- =========================================================================
E.MAX_HAND_SIZE = E.MAX_HAND_SIZE or 10

-- Whether a card in the deck answers this Chain Pull
function E:ChainPullFinds(card, other)
    if not (card and other) or other.type ~= "Creature" or other.isHero or other.isToken then return false end
    if TTS:CardName(other) == TTS:CardName(card) then return false end
    if card.faction then return TTS:ShareFaction(card, other) end
    return card.creatureType ~= nil and self:CardHasTag(other, "type", card.creatureType)
end

function E:ShuffleDeck(deck)
    for i = #deck, 2, -1 do
        local j = self:Rand(i)
        deck[i], deck[j] = deck[j], deck[i]
    end
end

-- The card found leaves the deck for the hand (or the graveyard, with a full hand); logged
-- for both players either way, as the card is revealed
local function TakePulled(self, st, cardId, source, isRemote)
    for i, id in ipairs(st.deck) do
        if id == cardId then table.remove(st.deck, i); break end
    end
    local full = #st.hand >= self.MAX_HAND_SIZE
    if full then
        table.insert(st.graveyard, cardId)
    else
        table.insert(st.hand, cardId)
        if isRemote then st.handCount = #st.hand end
    end
    local who = self:SideName(isRemote)
    self:Log(L(full and "log.chainPullBurned" or "log.chainPulled", TTS:CardName(source), who, TTS:CardName(cardId)), "ACTION")
end

function E:ChainPull(card, isRemote)
    -- PvP: their client searches its own deck and tells us what it found (OnRemoteChainPull)
    if isRemote and not self.isSolo then return end
    local st = isRemote and self.remoteState or self.localState
    local options = self.CardOptions(st.deck, function(id) return self:ChainPullFinds(card, TTS.Cards[id]) end)

    local function Finish(cardId)
        if not self.inMatch then return end
        if cardId then
            TakePulled(self, st, cardId, card, isRemote)
        else
            self:Log(L("log.chainPullNone", TTS:CardName(card), self:SideName(isRemote)), "ACTION")
        end
        self:ShuffleDeck(st.deck)
        if not isRemote then
            self:LockInPlays()   -- the deck has been searched: no undo past it
            if not self.isSolo then
                TTS.Net:Send(self.opponent, string.format("ACTION:CHAINPULL:%s:%s", cardId or "NONE", card.id))
            end
            self:SyncDeckCount()
        end
        self:RefreshUI()
    end

    if #options == 0 then Finish(nil); return end
    if isRemote then
        local best, bestV
        for _, o in ipairs(options) do
            local v = self:AICardValue(o.cardId)
            if not bestV or v > bestV then best, bestV = o.cardId, v end
        end
        Finish(best)
        return
    end
    -- Copies are counted on their button ("Defias Pillager x3")
    local counts = {}
    for _, id in ipairs(st.deck) do counts[id] = (counts[id] or 0) + 1 end
    for _, o in ipairs(options) do
        if counts[o.cardId] > 1 then o.text = L("choice.chainPullCopies", TTS:CardName(o.cardId), counts[o.cardId]) end
    end
    self:AskChoice({ title = L("choice.chainPull", TTS:CardName(card)), options = options,
        onChoose = function(value) Finish(value) end })
end

-- Their Chain Pull (PvP): cardId is what they found (nil: nothing)
function E:OnRemoteChainPull(cardId, sourceId)
    local st = self.remoteState
    local source = TTS.Cards[sourceId] or { id = sourceId, name = sourceId }
    if cardId and TTS.Cards[cardId] then
        local full = (st.handCount or 0) >= self.MAX_HAND_SIZE
        if full then
            table.insert(st.graveyard, cardId)
        else
            st.handCount = (st.handCount or 0) + 1
        end
        if st.deckCount and st.deckCount > 0 then st.deckCount = st.deckCount - 1 end
        self:Log(L(full and "log.chainPullBurned" or "log.chainPulled", TTS:CardName(source), self:SideName(true), TTS:CardName(cardId)), "ACTION")
    else
        self:Log(L("log.chainPullNone", TTS:CardName(source), self:SideName(true)), "ACTION")
    end
    self:RefreshUI()
end

-- Attack triggers for either side (the creature has just been declared as an attacker)
function E:OnCreatureAttack(perm, isRemote)
    local card = TTS.Cards[perm.id]
    if not card then return end

    if perm.id == "BOSS03" then
        self:DiscardChosen(not isRemote)
        self:DamagePlayer(not isRemote, 1, "BOSS03")
        self:Log(L("log.boss.mutanus", TTS:CardName(perm.id)), "ACTION")
    elseif perm.id == "BOSS13" then
        local target = BestEnemyCreature(self, isRemote, function(p) return not p.tapped end)
        if target then
            target.tapped = true
            target.freezeUntap = true
            self:Log(L("log.boss.amnennar", TTS:CardName(perm.id), CreatureName(target)), "ACTION")
        end
    elseif perm.id == "BOSS23" or perm.id == "BOSS11" then
        perm.tempPower = (perm.tempPower or 0) + 2
        self:Log(L("log.boss.gordok", TTS:CardName(perm.id)), "ACTION")
    end

    if card.onAttack and self.inMatch then
        self:ResolveEffect(card.onAttack, card, isRemote)
    end
end

-- =========================================================================
-- ACTIVATED ABILITIES
-- target: what the ability needs ("enemy_player", "creature"); tapped = target must be tapped;
-- tap = costs {T}; cost = mana paid from the controller's pool.
-- =========================================================================
local ABILITIES = {
    BOSS01 = { tap = true, target = "enemy_player" },
    BOSS04 = { tap = true, cost = "{2}{U}", target = "creature", tapped = true },
    BOSS07 = { tap = true, cost = "{1}{R}" },
    BOSS08 = { tap = true, cost = "{1}{G}", target = "creature" },
    BOSS10 = { tap = true, cost = "{1}{R}" },
    BOSS21 = { tap = true },
    BOSS22 = { cost = "{2}{U}" },
}

-- A boss's ability above, or a Settlement's own (card.ability, with its ops: Settlement section),
-- a hero card's signature talent (Systems\HeroTalents.lua), or any denizen's own card.ability
-- (Aggem Thorncurse's), all the same shape: { tap, cost, target, ops }
function E:GetAbility(cardId)
    if ABILITIES[cardId] then return ABILITIES[cardId] end
    local card = TTS.Cards[cardId]
    return card and card.ability and card.ability.ops and card.ability or nil
end

-- How the board asks for an ability's target: "PLAYER", "CREATURE" or "ANY"
function E:AbilityTargetType(ab)
    return SPELL_TARGET_UI[ab and ab.target] or "CREATURE"
end

-- True if the permanent's controller may use its ability right now (ignores mana for cost abilities)
function E:CanActivateAbility(perm, isRemote)
    local ab = perm and self:GetAbility(perm.id)
    if not ab then return false end
    if ab.tap then
        if perm.tapped then return false end
        if perm.sick and not self:HasKeyword(perm, isRemote, "haste") then return false end
    end
    return true
end

-- Whether tgt ({ kind, isRemote, perm }) is a legal target for the ability
function E:IsValidAbilityTarget(perm, isRemote, tgt)
    local ab = self:GetAbility(perm.id)
    if not ab or not ab.target then return tgt == nil end
    if not tgt then return false end
    if not self:IsValidSpellTarget(ab.target, tgt.kind, tgt.isRemote, isRemote) then return false end
    if tgt.kind == "CREATURE" then
        if not IsCreaturePerm(tgt.perm) then return false end
        if self:IsHexproofAgainst(tgt.perm, tgt.isRemote, isRemote) then return false end
        if ab.tapped and not tgt.perm.tapped then return false end
        -- A Settlement's conditions on its target (op.only: "with power 2 or less")
        for _, op in ipairs(ab.ops or {}) do
            if op.to == "target" and op.only and not self:OpAllows(op, tgt) then return false end
        end
    end
    return true
end

-- Uses a creature's activated ability for either side. Returns true if it resolved.
function E:ActivateAbility(perm, isRemote, tgt)
    local ab = self:GetAbility(perm.id)
    if not ab or not self:CanActivateAbility(perm, isRemote) then return false end
    if not self:IsValidAbilityTarget(perm, isRemote, tgt) then return false end
    -- A mirrored PvP ability was paid for on their client (we don't track their mana pool)
    if ab.cost and not (isRemote and self.mirroring) and not self:PayMana(ab.cost, isRemote) then return false end
    if ab.tap then perm.tapped = true end
    -- An ability used after a card was played locks that play in (no undo past it)
    if not isRemote then self:LockInPlays() end

    -- PvP: sent before resolving, like a spell. ABILITY:<source field index>, then
    -- optionally <PLAYER|CREATURE>:<MINE|THEIRS from our side>:<target field index>
    if not isRemote and not self.isSolo then
        local _, srcIdx = self:FindPerm(perm)
        local msg = "ACTION:ABILITY:" .. (srcIdx or 0)
        if tgt then
            local tIdx
            if tgt.perm then _, tIdx = self:FindPerm(tgt.perm) end
            msg = msg .. string.format(":%s:%s:%d", tgt.kind, tgt.isRemote and "THEIRS" or "MINE", tIdx or 0)
        end
        TTS.Net:Send(self.opponent, msg)
    end

    local st = isRemote and self.remoteState or self.localState
    local id = perm.id
    self:CallSound("QueueCreature", "ability", id)
    self:NoteCardPlayed(id, isRemote, true)
    local cap = self:BeginEffectCapture(id, isRemote, tgt)
    if id == "BOSS01" then
        self:DamagePlayer(tgt.isRemote, 2, "BOSS01")
        st.life = st.life + 2
        self:Log(L("log.boss.drain", TTS:CardName(id)), "ACTION")

    elseif id == "BOSS04" then
        local targetRemote, idx = self:FindPerm(tgt.perm)
        if idx then
            self:DetachAttachments(tgt.perm, targetRemote)
            table.remove((targetRemote and self.remoteState or self.localState).field, idx)
            self:PutInZone((targetRemote and self.remoteState or self.localState).deck, tgt.perm.id, true)
            self:Log(L("log.boss.arugal", TTS:CardName(id)), "ACTION")
        end

    elseif id == "BOSS07" or id == "BOSS10" then
        for _, p in ipairs(isRemote and self.localState.field or self.remoteState.field) do
            if IsCreaturePerm(p) then
                self:DamageCreature(p, 1, id)
            end
        end
        self:Log(L("log.boss.sweep", CreatureName(perm)), "COMBAT")
        self:CheckStateBasedActions()

    elseif id == "BOSS08" then
        tgt.perm.tapped = true
        tgt.perm.freezeUntap = true
        self:Log(L("log.boss.charlga", TTS:CardName(id)), "ACTION")

    elseif ab.ops then
        -- A Settlement's ability: its ops, as a spell's effect
        self:ResolveEffect({ target = ab.target, ops = ab.ops }, TTS.Cards[id], isRemote, tgt)

    elseif id == "BOSS21" then
        st.life = st.life + 4
        self:Log(L("log.boss.alzzin", TTS:CardName(id)), "ACTION")

    elseif id == "BOSS22" then
        self:DrawCardFor(isRemote)
        self:DiscardChosen(isRemote)
        perm.tempPower = (perm.tempPower or 0) + 1
        perm.tempToughness = (perm.tempToughness or 0) + 1
        self:Log(L("log.boss.tortheldrin", TTS:CardName(id)), "ACTION")
    end

    self:EndEffectCapture(cap)
    self:RefreshUI()
    return true
end

-- =========================================================================
-- PLAYER EFFECT TRACKING
-- Each client ticks the over-time effects it created (st.dots / st.hots / st.damageShield).
-- Those are sent to the opponent as a snapshot so both boards can display every effect;
-- the opponent's copy is kept in st.mirror and is display-only (never ticked).
-- Wire format: ACTION:EFFECTS:<sender's own side>:<sender's opponent side>
--   side = <shield>;<D|H>,<amount>,<turns>,<cardId>;...
-- =========================================================================
local function EncodeEffects(st)
    local parts = { tostring(st.damageShield or 0) }
    for _, e in ipairs(st.dots or {}) do
        table.insert(parts, string.format("D,%d,%d,%s", e.n, e.turns, e.srcId or "?"))
    end
    for _, e in ipairs(st.hots or {}) do
        table.insert(parts, string.format("H,%d,%d,%s", e.n, e.turns, e.srcId or "?"))
    end
    return table.concat(parts, ";")
end

local function DecodeEffects(str)
    local mirror = { shield = 0, dots = {}, hots = {} }
    if not str or str == "" then return mirror end
    local entries = { strsplit(";", str) }
    mirror.shield = tonumber(entries[1]) or 0
    for i = 2, #entries do
        local kind, n, turns, srcId = strsplit(",", entries[i])
        n, turns = tonumber(n), tonumber(turns)
        if n and turns then
            local c = srcId and TTS.Cards[srcId]
            local e = { n = n, turns = turns, srcId = srcId, src = c and srcId or L("log.unknown") }
            if kind == "D" then table.insert(mirror.dots, e)
            elseif kind == "H" then table.insert(mirror.hots, e) end
        end
    end
    return mirror
end

function E:SyncEffects()
    if self.isSolo or not self.inMatch or not self.opponent then return end
    local payload = EncodeEffects(self.localState) .. ":" .. EncodeEffects(self.remoteState)
    -- Only when something changed (StartMatch clears it), to save the addon-message budget
    if payload == self.sentEffects then return end
    self.sentEffects = payload
    TTS.Net:Send(self.opponent, "ACTION:EFFECTS:" .. payload)
end

-- theirSide = effects the opponent tracks on themselves, mySide = effects they track on us
function E:ReceiveEffects(theirSide, mySide)
    self.remoteState.mirror = DecodeEffects(theirSide)
    self.localState.mirror = DecodeEffects(mySide)
    self:RefreshUI()
end

-- Every effect currently on a player: { kind = "dot"|"hot"|"shield", n, turns, srcId, src }
function E:GetPlayerEffects(isRemote)
    local st = isRemote and self.remoteState or self.localState
    local list = {}
    local function addFrom(shield, dots, hots)
        if (shield or 0) > 0 then
            table.insert(list, { kind = "shield", n = shield })
        end
        for _, e in ipairs(dots or {}) do
            table.insert(list, { kind = "dot", n = e.n, turns = e.turns, srcId = e.srcId, src = e.src })
        end
        for _, e in ipairs(hots or {}) do
            table.insert(list, { kind = "hot", n = e.n, turns = e.turns, srcId = e.srcId, src = e.src })
        end
    end
    addFrom(st.damageShield, st.dots, st.hots)
    if st.mirror then
        addFrom(st.mirror.shield, st.mirror.dots, st.mirror.hots)
    end
    return list
end

-- =========================================================================
-- PLAYING CARDS
-- =========================================================================

-- Sound for a prayer or attachment being played by either side.
-- Creatures play their own aggro sound instead. Respects the board's Sounds checkbox.
function E:PlayNonCreatureCardSound()
    if TTS.Sound and TTS.Sound.enabled then
        pcall(PlaySound, 830, "SFX")   -- spellbook close (the Deckbuilder uses the open one)
    end
end


-- card (optional): the spell being cast. It plays its own WoW spell's cast sound
-- (card.castSound, else TTS.SpellSounds in Sound.lua), or the generic SPELL_SOUND without one
-- or when the client can't play it. A Gear card is hammered out (Blacksmithing) instead.
-- Craft sounds can loop until the game stops them (normally when the cast ends), so it is
-- stopped after GEAR_SOUND_TIME seconds, fading out over GEAR_SOUND_FADE ms.
local SPELL_SOUND = 1430
local GEAR_SOUND = 4614   -- BlackSmithing: the blacksmithing craft sound
local GEAR_SOUND_TIME, GEAR_SOUND_FADE = 1.2, 300
function E:PlaySpellCastSound(card)
    if not (TTS.Sound and TTS.Sound.enabled) then return end
    if not (card and card.subType == "Gear") then
        local own = card and (card.castSound or (TTS.SpellSounds and TTS.SpellSounds[card.id]))
        local ok, willPlay = false, false
        if own then ok, willPlay = pcall(PlaySound, own, "SFX") end
        if not (ok and willPlay) then pcall(PlaySound, SPELL_SOUND, "SFX") end
        return
    end
    local ok, willPlay, handle = pcall(PlaySound, GEAR_SOUND, "SFX")
    if ok and willPlay and handle and StopSound then
        TTS:SafeAfter(GEAR_SOUND_TIME, function() pcall(StopSound, handle, GEAR_SOUND_FADE) end)
    end
end

-- The last card played from a hand by either side, for the board's What Just Happened button:
-- { id = cardId, isRemote = true when the opponent played it, ability = true when it was an
-- activated ability instead }. Our plays are noted by CommitUndoablePlay (Undo.lua), the
-- opponent's by Network.lua (PvP) or AI.lua (solo), abilities by E:ActivateAbility.
-- It is one of Undo.lua's ENGINE_KEYS, so a play that is taken back takes this back too.
function E:NoteCardPlayed(cardId, isRemote, ability)
    if not cardId then return end
    self.lastPlayed = { id = cardId, isRemote = isRemote and true or false, ability = ability or nil }
end

-- bounceIndex (optional): for a prayer that returns a basic prayer to hand as it arrives
-- (card.bouncesPrayer), the field index of the prayer returned; without one the player picks it.
function E:PlayCard(handIndex, bounceIndex)
    -- Hand is full and a draw is waiting: clicking a card discards it instead
    if self.pendingDiscard then
        self:DiscardForDraw(handIndex)
        return
    end

    if not self.isMyTurn then
        self:Log(L("err.notYourTurnPlay"), "ERROR")
        return
    end
    if self:UndoBlocksAction() then return end

    local cardId = self.localState.hand[handIndex]
    local card = TTS.Cards and TTS.Cards[cardId]
    if not card then return end

    if card.type == "Trap" then
        self:PlayTrap(handIndex, card)
        self:RefreshUI()
        return
    end

    if card.type == "Land" then
        if self.landPlayedThisTurn then
            self:Log(L("err.onePrayer"), "ERROR")
            return
        end
        if self.phase ~= "MAIN1" and self.phase ~= "MAIN2" then
            self:Log(L("err.prayerMainPhase"), "ERROR")
            return
        end

        local field = self.localState.field
        -- Only a basic prayer (no colors, not a profession's) can be returned
        local function IsBasic(p)
            local c = p and TTS.Cards[p.id]
            return c and c.type == "Land" and not c.colors and not c.isProfession
        end
        local bounced = card.bouncesPrayer and bounceIndex and field[bounceIndex]
        if card.bouncesPrayer and not IsBasic(bounced) then
            local options = {}
            for i, p in ipairs(field) do
                local c = TTS.Cards[p.id]
                if IsBasic(p) then
                    table.insert(options, { value = i, perm = p, cardId = p.id, tapped = p.tapped,
                        text = p.tapped and L("choice.exhaustedPrayer", TTS:CardName(c)) or nil })
                end
            end
            if #options == 0 then
                self:Log(L("err.bounceNeedsPrayer", TTS:CardName(card)), "ERROR")
                return
            end
            -- Exhausted ones first (returning one costs no mana this turn); one option per
            -- kind of prayer and state, since which copy goes back makes no difference
            table.sort(options, function(a, b)
                if (a.tapped or false) ~= (b.tapped or false) then return a.tapped and true or false end
                return a.value < b.value
            end)
            local seen, shown = {}, {}
            for _, o in ipairs(options) do
                local key = o.cardId .. (o.tapped and "T" or "")
                if not seen[key] then seen[key] = true; table.insert(shown, o) end
            end
            if #shown == 1 or not (TTS.Choice and TTS.Choice.frame) then
                self:PlayCard(handIndex, shown[1].value)
            else
                -- Cards played while it's open can move both: find them again
                TTS.Choice:Show({ title = L("choice.bouncePrayer", TTS:CardName(card)), options = shown,
                    onChoose = function(_, o)
                        local h, f
                        for i, id in ipairs(self.localState.hand) do if id == cardId then h = i; break end end
                        for i, p in ipairs(self.localState.field) do if p == o.perm then f = i; break end end
                        if h and f then self:PlayCard(h, f) end
                    end })
            end
            return
        end

        -- Auto-pay: an untapped prayer gives its mana before it goes back to hand. Before the
        -- undo snapshot, as for E:AutoPayMana, so both clients save it tapped.
        if bounced and not bounced.tapped and self:AutoPayEnabled() then
            self:TapCard(bounceIndex)
        end

        local undoSnap = self:BeginUndoablePlay()
        table.remove(self.localState.hand, handIndex)
        if bounced then
            table.remove(field, bounceIndex)
            self:PutInZone(self.localState.hand, bounced.id)
        end
        table.insert(field, { id = cardId, tapped = card.entersTapped and true or false, uid = time() + handIndex })
        self.landPlayedThisTurn = true
        self:Log(L("log.playedPrayer", TTS:CardName(card)), "ACTION")
        if bounced then self:Log(L("log.bouncedPrayer", TTS:CardName(bounced.id)), "ACTION") end
        self:CallDisplay("PlayNonCreatureCardSound")

        if not self.isSolo then
            TTS.Net:Send(self.opponent, "ACTION:PLAY_LAND:" .. cardId .. (bounced and (":" .. bounceIndex) or ""))
        end
        self:OnPrayerArrive(card, false)
        self:CommitUndoablePlay(undoSnap, cardId)
        self:RefreshUI()
        return
    end

    local targetType = self:GetSpellTargetType(card)
    if targetType then
        if (self.phase ~= "MAIN1" and self.phase ~= "MAIN2") then
            self:Log(L("err.castMainPhase"), "ERROR")
            return
        end

        if not self:CanPayManaAuto(self:CastCost(card, false)) then
            self:Log(L("err.manaCast", TTS:CardName(card), self:CastCost(card, false)), "ERROR")
            return
        end
        if card.unique and self:FindUniqueCopy(cardId, false) then
            self:Log(L("err.uniqueInPlay", TTS:CardName(card)), "ERROR")
            return
        end

        self.targeting = {
            targetMode = "SPELL",
            cardId = cardId,
            handIndex = handIndex,
            targetType = targetType,
            cardName = TTS:CardName(card)
        }
        self:Log(L("log.selectTarget", TTS:CardName(card)) .. " " .. L("log.cancelHint"), "SYSTEM")
        self:RefreshUI()
        return
    end

    if card.type == "Settlement" then
        if self.phase ~= "MAIN1" and self.phase ~= "MAIN2" then
            self:Log(L("err.permanentMainPhase"), "ERROR")
            return
        end
        -- Replacing a Settlement with another copy of itself would only waste the card
        local current = self:GetSettlement(false)
        if current and current.id == cardId then
            self:Log(L("err.settlementInPlay", TTS:CardName(card)), "ERROR")
            return
        end
        self:AutoPayMana(self:CastCost(card, false))
        local undoSnap = self:BeginUndoablePlay()
        if not self:PayMana(self:CastCost(card, false)) then
            self:Log(L("err.manaPool"), "ERROR")
            return
        end

        table.remove(self.localState.hand, handIndex)
        self:Log(L("log.cast", TTS:CardTypeName(card), TTS:CardName(card)), "ACTION")
        self:CallDisplay("PlayNonCreatureCardSound")
        -- Sent before its Arrival runs, so the opponent has it on their board first
        if not self.isSolo then TTS.Net:Send(self.opponent, "ACTION:PLAY_SETTLEMENT:" .. cardId) end
        self:PutSettlementOntoBattlefield(cardId, false)
        self:CommitUndoablePlay(undoSnap, cardId)
        self:RefreshUI()
        return
    end

    if card.type == "Creature" then
        if self.phase ~= "MAIN1" and self.phase ~= "MAIN2" then
            self:Log(L("err.permanentMainPhase"), "ERROR")
            return
        end
        if card.unique and self:FindUniqueCopy(cardId, false) then
            self:Log(L("err.uniqueInPlay", TTS:CardName(card)), "ERROR")
            return
        end
        self:AutoPayMana(self:CastCost(card, false))
        local undoSnap = self:BeginUndoablePlay()
        if not self:PayMana(self:CastCost(card, false)) then
            self:Log(L("err.manaPool"), "ERROR")
            return
        end

        table.remove(self.localState.hand, handIndex)
        self:Log(L("log.cast", TTS:CardTypeName(card), TTS:CardName(card)), "ACTION")
        -- Tell the opponent before enter triggers run, so the creature is on their board first
        if not self.isSolo then TTS.Net:Send(self.opponent, "ACTION:PLAY_PERM:" .. cardId) end
        local perm = self:PutCreatureOntoBattlefield(cardId, false)
        self:CommitUndoablePlay(undoSnap, cardId)
        self:AfterDenizenPlayed(perm)   -- the opponent's Traps (Traps.lua)

    elseif card.type == "Sorcery" then
        if self.phase ~= "MAIN1" and self.phase ~= "MAIN2" then
            self:Log(L("err.sorceryMainPhase"), "ERROR")
            return
        end
        self:AutoPayMana(self:CastCost(card, false))
        local undoSnap = self:BeginUndoablePlay()
        if not self:PayMana(self:CastCost(card, false)) then
            self:Log(L("err.manaPool"), "ERROR")
            return
        end

        table.remove(self.localState.hand, handIndex)
        table.insert(self.localState.graveyard, cardId)
        self:CallDisplay("PlaySpellCastSound", card)
        -- Sent before resolving, so the opponent sees the card before the damage it causes
        if not self.isSolo then TTS.Net:Send(self.opponent, "ACTION:" .. self:CastMessage(card) .. ":" .. cardId) end
        self:ResolveCast(card, nil, undoSnap)
    end

    self:RefreshUI()
end

function E:ResolveAbilityTarget(targetKind, isRemote, fieldIndex)
    if not self.targeting or self.targeting.targetMode ~= "ABILITY" then return end
    local sourceIdx = self.targeting.sourceIndex
    local sourcePerm = self.localState.field[sourceIdx]
    if not sourcePerm then
        self.targeting = nil
        self:RefreshUI()
        return
    end

    isRemote = isRemote and true or false
    local tgt
    if targetKind == "PLAYER" then
        tgt = { kind = "PLAYER", isRemote = isRemote }
    else
        local perm = fieldIndex and (isRemote and self.remoteState.field or self.localState.field)[fieldIndex]
        if not perm or not IsCreaturePerm(perm) then
            self:Log(L("err.invalidTarget"), "ERROR")
            return
        end
        tgt = { kind = "CREATURE", isRemote = isRemote, perm = perm, idx = fieldIndex }
    end

    if tgt.kind == "CREATURE" and self:IsHexproofAgainst(tgt.perm, tgt.isRemote, false) then
        self:Log(L("err.warded", CreatureName(tgt.perm)), "ERROR")
        return
    end

    if not self:IsValidAbilityTarget(sourcePerm, false, tgt) then
        local ab = self:GetAbility(sourcePerm.id)
        if ab and ab.tapped then
            self:Log(L("err.onlyTapped", CreatureName(sourcePerm)), "ERROR")
        else
            self:Log(L("err.cannotTarget", CreatureName(sourcePerm)) .. " " .. L("log.cancelHint"), "ERROR")
        end
        return
    end

    self.targeting = nil
    local ab = self:GetAbility(sourcePerm.id)
    if ab and ab.cost then self:AutoPayMana(ab.cost) end
    self:ActivateAbility(sourcePerm, false, tgt)
    self:RefreshUI()
end

function E:ResolveTarget(targetKind, isRemote, fieldIndex)
    if not self.targeting then return end

    if self.targeting.targetMode == "ABILITY" then
        self:ResolveAbilityTarget(targetKind, isRemote, fieldIndex)
        return
    end

    local cardId = self.targeting.cardId
    local handIndex = self.targeting.handIndex
    local card = TTS.Cards[cardId]
    local spec = self:GetCardTargetSpec(card)
    if not spec then
        self.targeting = nil
        self:RefreshUI()
        return
    end

    isRemote = isRemote and true or false

    -- Build the target descriptor
    local tgt
    if targetKind == "PLAYER" then
        tgt = { kind = "PLAYER", isRemote = isRemote }
    else
        local field = isRemote and self.remoteState.field or self.localState.field
        local perm = fieldIndex and field[fieldIndex]
        if not perm or not IsCreaturePerm(perm) then
            self:Log(L("err.invalidTarget"), "ERROR")
            return
        end
        tgt = { kind = "CREATURE", isRemote = isRemote, perm = perm, idx = fieldIndex }
    end

    if not self:IsValidSpellTarget(spec, tgt.kind, tgt.isRemote, false) then
        self:Log(L("err.cannotTarget", TTS:CardName(card)) .. " " .. L("log.cancelHint"), "ERROR")
        return
    end

    if tgt.kind == "CREATURE" and self:IsHexproofAgainst(tgt.perm, tgt.isRemote, false) then
        self:Log(L("err.warded", TTS:CardName(tgt.perm.id)), "ERROR")
        return
    end

    self:AutoPayMana(self:CastCost(card, false))
    local undoSnap = self:BeginUndoablePlay()
    if not self:PayMana(self:CastCost(card, false)) then
        self:Log(L("err.payFailed"), "ERROR")
        self.targeting = nil
        self:RefreshUI()
        return
    end

    self.targeting = nil
    table.remove(self.localState.hand, handIndex)
    -- Paying can move the target along its field (a Deplete prayer used up leaves it): the
    -- index the opponent is sent is where it is now
    if tgt.kind == "CREATURE" then
        local _, now = self:FindPerm(tgt.perm)
        tgt.idx = now or tgt.idx
    end

    -- A creature with a targeted Arrival: cast it, and its Arrival takes the target
    if card.type == "Creature" then
        self:Log(L("log.cast", TTS:CardTypeName(card), TTS:CardName(card)), "ACTION")
        -- Target as for CAST_SPELL; optional, so a plain PLAY_PERM still reads the same
        if not self.isSolo then
            TTS.Net:Send(self.opponent, string.format("ACTION:PLAY_PERM:%s:%s:%s:%d", cardId, tgt.kind,
                tgt.isRemote and "THEIRS" or "MINE", tgt.idx or 0))
        end
        local perm = self:PutCreatureOntoBattlefield(cardId, false, { tgt = tgt })
        self:CommitUndoablePlay(undoSnap, cardId)
        self:AfterDenizenPlayed(perm)
        self:RefreshUI()
        return
    end

    table.insert(self.localState.graveyard, cardId)
    self:CallDisplay("PlaySpellCastSound", card)
    -- Sent before resolving, so the opponent sees the card and its target before the damage
    -- it causes. Target: PLAYER or CREATURE, MINE/THEIRS from our side, and its field index.
    if not self.isSolo then
        TTS.Net:Send(self.opponent, string.format("ACTION:%s:%s:%s:%s:%d", self:CastMessage(card), cardId, tgt.kind,
            tgt.isRemote and "THEIRS" or "MINE", tgt.idx or 0))
    end
    self:ResolveCast(card, tgt, undoSnap)
    self:RefreshUI()
end

-- =========================================================================
-- BATTLEFIELD ACTIVATIONS & ATTACKS
-- =========================================================================
-- =========================================================================
-- BLOCKS
-- bs.blocks[blockerIdx] = attackerIdx holds each blocker's (first) block. A Bulwark X
-- creature (bulwark = X) can block up to X attackers: the ones after the first are listed
-- in bs.moreBlocks[blockerIdx]. An attacker can be blocked by several creatures as long
-- as all but one of them have Support; it then splits its damage between them in the order
-- its player picks (bs.damageOrder[atkIdx], E:DamageOrder).
-- =========================================================================

-- How many attackers a creature can block at once
function E:MaxBlocks(perm, isRemote)
    local v = perm and self:HasKeyword(perm, isRemote, "bulwark")
    if type(v) == "number" then return math.max(1, v) end
    return v and 2 or 1
end

-- Every block as { blocker, attacker } pairs, first blocks before the rest
function E:BlockPairs(bs)
    local list = {}
    if not bs then return list end
    for b, a in pairs(bs.blocks or {}) do table.insert(list, { b, a }) end
    for b, more in pairs(bs.moreBlocks or {}) do
        for _, a in ipairs(more) do table.insert(list, { b, a }) end
    end
    return list
end

-- How many attackers a creature is blocking
function E:BlockCount(bs, blockerIdx)
    if not bs.blocks[blockerIdx] then return 0 end
    return 1 + #((bs.moreBlocks and bs.moreBlocks[blockerIdx]) or {})
end

-- Every creature blocking an attacker, lowest field index first
function E:BlockersOf(bs, atkIdx)
    local list = {}
    for _, p in ipairs(self:BlockPairs(bs)) do
        if p[2] == atkIdx then table.insert(list, p[1]) end
    end
    table.sort(list)
    return list
end

-- The (first) creature blocking an attacker, or nil
function E:BlockerOf(bs, atkIdx)
    return self:BlockersOf(bs, atkIdx)[1]
end

-- The creature that keeps this blocker from joining the block on an attacker: when neither
-- has Support, only one of them can block it. nil if it can join.
function E:BlockInTheWay(bs, atkIdx, blockerIdx, isRemote)
    local field = isRemote and self.remoteState.field or self.localState.field
    local perm = field[blockerIdx]
    if perm and self:HasKeyword(perm, isRemote, "support") then return nil end
    for _, b in ipairs(self:BlockersOf(bs, atkIdx)) do
        local other = field[b]
        if b ~= blockerIdx and not (other and self:HasKeyword(other, isRemote, "support")) then return b end
    end
end

-- Takes back every block a creature has
function E:ClearBlocks(bs, blockerIdx)
    bs.blocks[blockerIdx] = nil
    if bs.moreBlocks then bs.moreBlocks[blockerIdx] = nil end
end

-- Takes back one creature's block on an attacker; a Bulwark's next block moves up to first
function E:ClearBlock(bs, blockerIdx, atkIdx)
    local more = bs.moreBlocks and bs.moreBlocks[blockerIdx]
    if bs.blocks[blockerIdx] == atkIdx then
        bs.blocks[blockerIdx] = more and table.remove(more, 1)
    elseif more then
        for i, a in ipairs(more) do
            if a == atkIdx then table.remove(more, i); break end
        end
    end
    if more and #more == 0 then bs.moreBlocks[blockerIdx] = nil end
end

-- The attackers a creature blocks, in the order their damage reaches it: bs.blocks first,
-- then bs.moreBlocks. That's the order its player assigned the blocks in (numbered on the
-- block arrows, UI/BlockArrows.lua; taking the Bulwark's blocks back and assigning them
-- again reorders them). It travels as the order of the block pairs (E:BlockPairs), so both
-- clients agree on it.
function E:BulwarkOrder(bs, blockerIdx)
    local list = {}
    if not (bs and bs.blocks[blockerIdx]) then return list end
    list[1] = bs.blocks[blockerIdx]
    for _, a in ipairs((bs.moreBlocks and bs.moreBlocks[blockerIdx]) or {}) do list[#list + 1] = a end
    return list
end

-- Puts a Bulwark's blocks in this order (order holds the same attackers it already blocks)
function E:SetBulwarkOrder(bs, blockerIdx, order)
    if not order[1] then return end
    bs.blocks[blockerIdx] = order[1]
    local more = {}
    for i = 2, #order do more[#more + 1] = order[i] end
    bs.moreBlocks = bs.moreBlocks or {}
    bs.moreBlocks[blockerIdx] = #more > 0 and more or nil
end

-- Whether a creature that already blocks can take on another attacker
function E:CanBlockMore(bs, blockerIdx, perm, isRemote)
    local n = self:BlockCount(bs, blockerIdx)
    return n > 0 and n < self:MaxBlocks(perm, isRemote)
end

-- Assigns a block: a Bulwark with room left blocks this attacker as well, any other
-- creature moves its (last) block. Returns false if it was already blocking it.
function E:AssignBlock(bs, blockerIdx, atkIdx, perm, isRemote)
    for _, p in ipairs(self:BlockPairs(bs)) do
        if p[1] == blockerIdx and p[2] == atkIdx then return false end
    end
    local more = bs.moreBlocks and bs.moreBlocks[blockerIdx]
    if self:CanBlockMore(bs, blockerIdx, perm, isRemote) then
        bs.moreBlocks = bs.moreBlocks or {}
        bs.moreBlocks[blockerIdx] = more or {}
        table.insert(bs.moreBlocks[blockerIdx], atkIdx)
    elseif more and #more > 0 then
        more[#more] = atkIdx
    else
        bs.blocks[blockerIdx] = atkIdx
    end
    return true
end

-- manaColor (optional): the colour a dual prayer makes (it makes its first colour otherwise).
-- partnerIndex (optional): for a double prayer (card.makesBoth), the other untapped prayer
-- tapped with it; without one its (1) is paid from the pool when there is mana there
-- (manaColor: the colour to spend, see E:DoublePoolColor), else the player picks a partner
-- (or the only one there is is used).
function E:TapCard(fieldIndex, manaColor, partnerIndex)
    local perm = self.localState.field[fieldIndex]
    if not perm then return end
    local card = TTS.Cards and TTS.Cards[perm.id]
    if not card then return end

    if self.phase == "COMBAT_BLOCK" and self.blockingState and self.blockingState.isRemoteAttacking then
        -- Blocks are locked in once they have been declared to the attacker
        if self.blockingState.blocksDeclared then
            self:Log(L("err.blocksDeclared"), "ERROR")
            return
        end
        if card.type ~= "Creature" then
            self:Log(L("err.onlyCreaturesBlock"), "ERROR")
            return
        end
        if perm.tapped then
            self:Log(L("err.tappedCantBlock"), "ERROR")
            return
        end
        if self.cantBlockThisTurn then
            self:Log(L("err.cantBlockThisTurn"), "ERROR")
            return
        end

        local bs = self.blockingState
        if bs.selectedBlocker == fieldIndex then
            bs.selectedBlocker = nil
            if bs.blocks[fieldIndex] then
                -- A Bulwark picked for another block: a second click takes its blocks back
                self:ClearBlocks(bs, fieldIndex)
                self:Log(L("log.unblocked", TTS:CardName(card)), "COMBAT")
            else
                self:Log(L("log.deselectedBlocker"), "SYSTEM")
            end
            self:RefreshUI()
            return
        end

        -- A Bulwark with room for another block can be picked again
        if self:CanBlockMore(bs, fieldIndex, perm, false) then
            bs.selectedBlocker = fieldIndex
            self:Log(L("log.selectedSecondBlock", TTS:CardName(card)), "SYSTEM")
            self:RefreshUI()
            return
        end

        -- Clicking a creature that is already blocking takes the block back
        local blocking = bs.blocks[fieldIndex]
        if blocking and self:BlockCount(bs, fieldIndex) > 1 then
            self:ClearBlocks(bs, fieldIndex)
            bs.selectedBlocker = nil
            self:Log(L("log.unblocked", TTS:CardName(card)), "COMBAT")
            self:RefreshUI()
            return
        end
        if blocking then
            self.blockingState.blocks[fieldIndex] = nil
            self.blockingState.selectedBlocker = nil
            local attacker = self.remoteState.field[blocking]
            self:Log(L("log.noLongerBlocking", TTS:CardName(card),
                attacker and TTS.Cards[attacker.id] and TTS:CardName(attacker.id) or L("side.theAttacker")), "SYSTEM")
            self:RefreshUI()
            return
        end

        self.blockingState.selectedBlocker = fieldIndex
        self:Log(L("log.selectedBlocker", TTS:CardName(card)), "SYSTEM")
        self:RefreshUI()
        return
    end

    if not self.isMyTurn then
        self:Log(L("err.notYourTurnActivate"), "ERROR")
        return
    end
    if self:UndoBlocksAction() then return end

    -- A double prayer that needs no partner (card.noPartner): both colours on its own
    if card.type == "Land" and not perm.tapped and card.makesBoth and card.noPartner then
        perm.tapped = true
        for _, col in ipairs(card.colors) do
            self.localState.mana[col] = (self.localState.mana[col] or 0) + 1
        end
        self:Log(L("log.tappedBoth", TTS:CardName(card), card.colors[1], card.colors[2]), "MANA")
        if not self.isSolo then TTS.Net:Send(self.opponent, "ACTION:TAP_PERM:" .. fieldIndex) end
        self:AfterPrayerTap(perm, false)
        self:RefreshUI()
        return
    end

    if card.type == "Land" and not perm.tapped and card.makesBoth then
        local field, mana = self.localState.field, self.localState.mana
        local spend = not partnerIndex and self:DoublePoolColor(card, mana, manaColor)
        if spend then
            mana[spend] = mana[spend] - 1
            perm.tapped = true
            for _, col in ipairs(card.colors) do
                mana[col] = (mana[col] or 0) + 1
            end
            self:Log(L("log.tappedDoublePool", TTS:CardName(card), spend, card.colors[1], card.colors[2]), "MANA")
            if not self.isSolo then TTS.Net:Send(self.opponent, "ACTION:TAP_PERM:" .. fieldIndex) end
            self:RefreshUI()
            return
        end
        local partner = partnerIndex and field[partnerIndex]
        local pc = partner and TTS.Cards[partner.id]
        if not (partner and partner ~= perm and self:CanPartnerDouble(pc) and not partner.tapped) then
            local options = {}
            for _, i in ipairs(self:DoublePartners(perm, false)) do
                table.insert(options, { value = i, cardId = field[i].id })
            end
            if #options == 0 then
                self:Log(L("err.needPartnerPrayer", TTS:CardName(card)), "ERROR")
            elseif #options == 1 or not (TTS.Choice and TTS.Choice.frame) then
                self:TapCard(fieldIndex, nil, options[1].value)
            else
                -- One option per kind of prayer: which copy is tapped makes no difference
                local seen, shown = {}, {}
                for _, o in ipairs(options) do
                    if not seen[o.cardId] then seen[o.cardId] = true; table.insert(shown, o) end
                end
                TTS.Choice:Show({ title = L("choice.partnerPrayer", TTS:CardName(card)), options = shown,
                    onChoose = function(i)
                        if field[fieldIndex] == perm then self:TapCard(fieldIndex, nil, i) end
                    end })
            end
            return
        end
        perm.tapped = true
        partner.tapped = true
        for _, col in ipairs(card.colors) do
            self.localState.mana[col] = (self.localState.mana[col] or 0) + 1
        end
        self:Log(L("log.tappedDouble", TTS:CardName(card), TTS:CardName(pc), card.colors[1], card.colors[2]), "MANA")
        if not self.isSolo then
            TTS.Net:Send(self.opponent, "ACTION:TAP_PERM:" .. fieldIndex)
            TTS.Net:Send(self.opponent, "ACTION:TAP_PERM:" .. partnerIndex)
        end
        self:RefreshUI()
        return
    end

    if card.type == "Land" and not perm.tapped then
        local colors = self:ManaColorsOf(card)
        local col = colors[1]
        for _, c in ipairs(colors) do
            if c == manaColor then col = c end
        end
        perm.tapped = true
        -- card.manaBurst: several mana of the one colour picked (Black Lotus)
        local amount = card.manaBurst or 1
        self.localState.mana[col] = (self.localState.mana[col] or 0) + amount
        if card.manaBurst then
            self:Log(L("log.tappedBurst", TTS:CardName(card), amount, col), "MANA")
        else
            self:Log(L("log.tappedPrayer", TTS:CardName(card), col), "MANA")
        end
        if not self.isSolo then TTS.Net:Send(self.opponent, "ACTION:TAP_PERM:" .. fieldIndex) end
        self:AfterPrayerTap(perm, false)
        self:RefreshUI()
        return
    end
    if card.type == "Land" then
        self:Log(L("err.alreadyTapped", TTS:CardName(card)), "ERROR")
        return
    end

    local ability = self:GetAbility(perm.id)
    if ability and (self.phase == "MAIN1" or self.phase == "MAIN2") then
        if ability.tap then
            if perm.tapped then
                self:Log(L("err.alreadyTapped", TTS:CardName(card)), "ERROR")
                return
            end
            if perm.sick and not self:HasKeyword(perm, false, "haste") then
                self:Log(L("err.summoningSick", TTS:CardName(card)), "ERROR")
                return
            end
        end
        -- (a {T} ability's mana too, before it asks for a target: a Settlement's "{T}, {3}:")
        if ability.cost and not self:CanPayManaAuto(ability.cost) then
            self:Log(L("err.manaActivate", TTS:CardName(card), ability.cost), "ERROR")
            return
        end

        if ability.target then
            local targetType = self:AbilityTargetType(ability)
            local prompt = (ability.target == "enemy_player" and L("prompt.targetOpponent"))
                or (ability.tapped and L("prompt.targetTapped"))
                or (targetType == "CREATURE" and L("prompt.targetCreature")) or L("prompt.targetAny")
            self.targeting = {
                targetMode = "ABILITY",
                sourceIndex = fieldIndex,
                targetType = targetType,
                cardName = TTS:CardName(card)
            }
            self:Log(L("log.selectFor", prompt, TTS:CardName(card)) .. " " .. L("log.cancelHint"), "SYSTEM")
            self:RefreshUI()
            return
        end

        if ability.cost then self:AutoPayMana(ability.cost) end
        self:ActivateAbility(perm, false, nil)
        return
    end

    if card.type == "Creature" and self.phase == "MAIN1" and self.Hint then
        self:Hint(L("hint.attackInCombat"))
        return
    end

    if card.type == "Creature" and self.phase == "COMBAT_ATTACK" then
        if perm.isAttacking then
            -- Not committed yet (Commit to Attacks moves on to COMBAT_BLOCK): take it back
            self:WithdrawAttacker(perm, fieldIndex)
            return
        end
        if perm.tapped then
            self:Log(L("err.tappedCantAttack", TTS:CardName(card)), "ERROR")
            return
        end
        if perm.sick and not self:HasKeyword(perm, false, "haste") then
            self:Log(L("err.sickCantAttack", TTS:CardName(card)), "ERROR")
            return
        end
        if card.defender then
            self:Log(L("err.blockerCantAttack", TTS:CardName(card)), "ERROR")
            return
        end

        -- Remembered so the attack can be taken back until it is committed (WithdrawAttacker)
        perm.attackUndo = { tapped = perm.tapped, hasAttacked = perm.hasAttackedThisTurn }
        if not self:HasKeyword(perm, false, "vigilance") then
            perm.tapped = true
        end

        perm.isAttacking = true
        perm.hasAttackedThisTurn = true
        self.blockingState = self.blockingState or { attackers = {}, blocks = {}, isRemoteAttacking = false }
        table.insert(self.blockingState.attackers, fieldIndex)
        self:CallSound("QueueCreature", "aggro", perm.id, perm)

        -- Its Aggro, and telling the opponent, wait for Commit to Attacks (E:CommitAttackers)
        self:Log(L("log.declaredAttacker", TTS:CardName(card)), "COMBAT")
        self:RefreshUI()
    end
end

-- An attacker picked this combat, before Commit to Attacks: no longer attacking, as it was before
function E:WithdrawAttacker(perm, fieldIndex)
    local undo = perm.attackUndo or {}
    perm.isAttacking = nil
    perm.tapped = undo.tapped
    perm.hasAttackedThisTurn = undo.hasAttacked
    perm.attackUndo = nil
    local bs = self.blockingState
    for i = #((bs and bs.attackers) or {}), 1, -1 do
        if bs.attackers[i] == fieldIndex then table.remove(bs.attackers, i) end
    end
    self:Log(L("log.attackWithdrawn", TTS:CardName(perm.id)), "COMBAT")
    self:RefreshUI()
end

-- Commit to Attacks: the attackers are final. Their Aggro happens now, and the opponent
-- receives the complete attacker list in one message (or count-checked chunks if needed).
function E:CommitAttackers()
    local bs = self.blockingState
    local attackers = {}
    for _, fieldIndex in ipairs((bs and bs.attackers) or {}) do
        local perm = self.localState.field[fieldIndex]
        if perm then
            attackers[#attackers + 1] = fieldIndex
            perm.attackUndo = nil
            self:OnCreatureAttack(perm, false)
        end
    end
    if not self.isSolo then TTS.Net:SendAttackers(self.opponent, attackers) end
end

function E:ClickOpponentCard(fieldIndex)
    if self.targeting then
        local tType = self.targeting.targetType
        if tType == "CREATURE" or tType == "ANY" then
            self:ResolveTarget("CREATURE", true, fieldIndex)
            return
        end
    end

    if self.phase == "COMBAT_BLOCK" and self.blockingState and self.blockingState.isRemoteAttacking
        and self.blockingState.blocksDeclared then
        self:Log(L("err.blocksDeclared"), "ERROR")
        return
    end

    if self.phase == "COMBAT_BLOCK" and self.blockingState and self.blockingState.isRemoteAttacking
        and not self.blockingState.blocksDeclared then
        local attackerPerm = self.remoteState.field[fieldIndex]
        if not attackerPerm or not attackerPerm.isAttacking then
            self:Log(L("err.clickAttacker"), "ERROR")
            return
        end

        local blockerIdx = self.blockingState.selectedBlocker
        if not blockerIdx then
            self:Log(L("log.pickBlockerFirst"), "SYSTEM")
            return
        end

        local blockerPerm = self.localState.field[blockerIdx]
        local blockerCard = blockerPerm and TTS.Cards[blockerPerm.id]
        local attackerCard = TTS.Cards[attackerPerm.id]

        if self:HasKeyword(attackerPerm, true, "unblockable") and not self:HasKeyword(blockerPerm, false, "truesight") then
            self:Log(L("err.unblockable", TTS:CardName(attackerCard)), "ERROR")
            return
        end

        if self:HasKeyword(attackerPerm, true, "flying") and not (self:HasKeyword(blockerPerm, false, "flying") or self:HasKeyword(blockerPerm, false, "reach")) then
            self:Log(L("err.airborne", TTS:CardName(attackerCard)), "ERROR")
            return
        end

        -- Creatures with Support join a block. Without it, the new blocker takes the place
        -- of the one already there that has no Support either.
        local bs = self.blockingState
        for _, b in ipairs(self:BlockersOf(bs, fieldIndex)) do
            if b == blockerIdx then
                bs.selectedBlocker = nil
                self:RefreshUI()
                return
            end
        end
        local otherBlocker = self:BlockInTheWay(bs, fieldIndex, blockerIdx, false)
        if otherBlocker then
            self:ClearBlock(bs, otherBlocker, fieldIndex)
            local other = self.localState.field[otherBlocker]
            self:Log(L("log.noLongerBlocking",
                other and TTS.Cards[other.id] and TTS:CardName(other.id) or L("side.otherCreature"), TTS:CardName(attackerCard)), "SYSTEM")
        end

        self:AssignBlock(bs, blockerIdx, fieldIndex, blockerPerm, false)
        bs.selectedBlocker = nil
        self:Log(L("log.assignedBlock", TTS:CardName(blockerCard), TTS:CardName(attackerCard)), "COMBAT")
        self:RefreshUI()
        return
    end
end

-- =========================================================================
-- COMBAT RESOLUTION
-- =========================================================================

-- The order an attacker blocked by several creatures (Support) deals its damage in:
-- bs.damageOrder[atkIdx] as the attacker picked it (E:ChooseDamageOrders), then any blocker
-- it doesn't list, lowest field index first
function E:DamageOrder(bs, atkIdx)
    local blockers, order, listed = self:BlockersOf(bs, atkIdx), {}, {}
    local isBlocker = {}
    for _, b in ipairs(blockers) do isBlocker[b] = true end
    for _, b in ipairs((bs.damageOrder and bs.damageOrder[atkIdx]) or {}) do
        if isBlocker[b] and not listed[b] then listed[b] = true; table.insert(order, b) end
    end
    for _, b in ipairs(blockers) do
        if not listed[b] then table.insert(order, b) end
    end
    return order
end

-- Works out the combat damage of the current blocks without dealing it. Strikes-First
-- creatures strike first, and a creature they kill never strikes back. A Bulwark deals its
-- full damage to each attacker it blocks, and takes theirs in the order its player picked
-- (E:BulwarkOrder; what the first ones use up isn't there to soak the next). An attacker blocked by several creatures (Support)
-- splits its damage between them in its damage order (E:DamageOrder): each one takes enough
-- to kill it before the next takes any, and the last takes what is left (Brutish: what is
-- left carries over to the defending player instead). Each blocker deals its full damage
-- to the attacker.
-- Returns { fights = { { atkIdx, blkIdx, atk, blk } } in attack and damage order,
-- info[perm] = the stats it fought with, taken[perm] = damage marked on it, dealt[perm] =
-- damage it dealt (for Drain), trample[atkPerm] = damage that carries over to the defending
-- player, popped[perm] = it loses Shielded }.
function E:PlanCombatDamage(bs)
    local atkRemote = bs.isRemoteAttacking and true or false
    local defRemote = not atkRemote
    local atkField = atkRemote and self.remoteState.field or self.localState.field
    local defField = atkRemote and self.localState.field or self.remoteState.field

    local fights, info, groups = {}, {}, {}
    local function Info(perm, isRemote)
        if info[perm] then return end
        local p, t = self:GetCreatureStats(perm, isRemote)
        info[perm] = { p = p, t = t, isRemote = isRemote,
            first = self:HasKeyword(perm, isRemote, "firstStrike") and true or false,
            fatal = self:HasKeyword(perm, isRemote, "deathtouch") and true or false,
            enrage = self:HasKeyword(perm, isRemote, "enrage") and true or false }
    end
    for _, atkIdx in ipairs(bs.attackers or {}) do
        local atk = atkField[atkIdx]
        local group = { atk = atk, atkIdx = atkIdx, blks = {}, blkIdxs = {} }
        for _, blkIdx in ipairs(atk and self:DamageOrder(bs, atkIdx) or {}) do
            local blk = defField[blkIdx]
            if blk then
                Info(atk, atkRemote)
                Info(blk, defRemote)
                table.insert(fights, { atkIdx = atkIdx, blkIdx = blkIdx, atk = atk, blk = blk })
                table.insert(group.blks, blk)
                table.insert(group.blkIdxs, blkIdx)
            end
        end
        if #group.blks > 0 then table.insert(groups, group) end
    end

    -- Shielded: the first hit a creature takes is negated (popped[perm] = it loses Shielded)
    -- hits = every blow in order, { src, dst, n } (for the damage numbers)
    local taken, dealt, popped, trample, hits = {}, {}, {}, {}, {}
    -- marked[perm] = the real damage it has taken this combat (taken[] holds 999 for a Fatal
    -- hit so it dies; Brutish carry-over from another attacker still has to get through the
    -- toughness the Fatal blow didn't actually use)
    local marked = {}
    local function Down(perm) return (perm.damage or 0) + (taken[perm] or 0) >= info[perm].t end
    -- Its power as it strikes: Enrage adds twice what Strikes-First blows have just taken off it
    -- (damage from before this combat is in info.p already, E:GetCreatureStats)
    local function Power(perm)
        local src = info[perm]
        return src.p + ((src.enrage and taken[perm] and taken[perm] < 999) and taken[perm] * E.ENRAGE_PER_DAMAGE or 0)
    end
    local function Strikes(perm, firstStep)
        local src = info[perm]
        return src.first == firstStep and Power(perm) > 0 and (firstStep or not Down(perm))
    end
    local function Hit(src, dst, n)
        if dst.shielded and not popped[dst] then
            popped[dst] = true
        else
            taken[dst] = (taken[dst] or 0) + (info[src].fatal and 999 or n)
            marked[dst] = (marked[dst] or 0) + n
            dealt[src] = (dealt[src] or 0) + n
            table.insert(hits, { src = src, dst = dst, n = n })
        end
    end
    -- A Bulwark blocking several attackers takes their damage in the order its player picked
    -- (E:BulwarkOrder): an attacker strikes once every attacker ahead of it at each of its
    -- blockers has (if two Bulwarks' orders disagree, attack order breaks the tie)
    local function InBulwarkOrder(list)
        local inList, done, out, pending = {}, {}, {}, {}
        for _, g in ipairs(list) do inList[g.atkIdx] = true; pending[#pending + 1] = g end
        local function Ready(g)
            for _, b in ipairs(g.blkIdxs) do
                for _, a in ipairs(self:BulwarkOrder(bs, b)) do
                    if a == g.atkIdx then break end
                    if inList[a] and not done[a] then return false end
                end
            end
            return true
        end
        while #pending > 0 do
            local pick = 1
            for i, g in ipairs(pending) do
                if Ready(g) then pick = i; break end
            end
            local g = table.remove(pending, pick)
            done[g.atkIdx] = true
            out[#out + 1] = g
        end
        return out
    end

    -- Strikes-First damage lands first, then everyone still standing strikes
    for _, firstStep in ipairs({ true, false }) do
        local attackers, blockers = {}, {}
        for _, g in ipairs(groups) do
            if Strikes(g.atk, firstStep) then table.insert(attackers, g) end
        end
        attackers = InBulwarkOrder(attackers)
        for _, f in ipairs(fights) do
            if Strikes(f.blk, firstStep) then table.insert(blockers, f) end
        end
        for _, g in ipairs(attackers) do
            local src = info[g.atk]
            local tramples = self:HasKeyword(g.atk, atkRemote, "trample")
            local left = Power(g.atk)
            for i, blk in ipairs(g.blks) do
                -- Enough to kill it: what its toughness has left (1 is enough with Fatal). A
                -- Fatal hit from someone else counts as the damage it really dealt, not 999
                local lethal = math.max(0, info[blk].t - (blk.damage or 0) - (marked[blk] or 0))
                if src.fatal and lethal > 0 then lethal = 1 end
                local n = (i == #g.blks and not tramples) and left or math.min(left, lethal)
                if n > 0 then Hit(g.atk, blk, n) end
                left = left - n
            end
            if left > 0 then trample[g.atk] = left end
        end
        for _, f in ipairs(blockers) do Hit(f.blk, f.atk, Power(f.blk)) end
    end

    -- Thorns N (card.fireShield; shown as Thorns, once Fire Shield): whatever blocks it, or is blocked by it, takes N more
    -- damage, whether or not it has struck (never Fatal; a Shielded one not yet hit negates it)
    for _, f in ipairs(fights) do
        for _, pair in ipairs({ { f.atk, f.blk }, { f.blk, f.atk } }) do
            local src, dst = pair[1], pair[2]
            local n = tonumber(self:HasKeyword(src, info[src].isRemote, "fireShield"))
            if n and n > 0 then
                if dst.shielded and not popped[dst] then
                    popped[dst] = true
                else
                    taken[dst] = (taken[dst] or 0) + n
                    marked[dst] = (marked[dst] or 0) + n
                    table.insert(hits, { src = src, dst = dst, n = n, fireShield = true })
                end
            end
        end
    end

    -- Sunder N (card.sunder): each denizen it dealt combat damage to loses 1 toughness at the
    -- start of each of its controller's next N turns (a creature DoT, E:TickOverTime)
    local sunders = {}
    for _, h in ipairs(hits) do
        local n = not h.fireShield and tonumber(self:HasKeyword(h.src, info[h.src].isRemote, "sunder"))
        if n and n > 0 then table.insert(sunders, { perm = h.dst, turns = n, src = h.src, byRemote = info[h.src].isRemote }) end
    end

    return { fights = fights, info = info, taken = taken, dealt = dealt, trample = trample, popped = popped, hits = hits,
        sunders = sunders }
end

-- The combat damage the defending player takes if the current blocks stand: unblocked
-- attackers' power plus Brutish carry-over, less the defender's damage shield (for the
-- blocking preview, UI/Board.lua). The attacker's damage order isn't picked yet while blocks
-- are assigned, so the default one (E:DamageOrder) stands in for it.
function E:IncomingCombatDamage(bs)
    if not bs or self.preventCombatDamage then return 0 end
    local atkRemote = bs.isRemoteAttacking and true or false
    local atkField = atkRemote and self.remoteState.field or self.localState.field
    local plan = self:PlanCombatDamage(bs)
    local blocked = {}
    for _, f in ipairs(plan.fights) do blocked[f.atk] = true end
    local total = 0
    for _, atkIdx in ipairs(bs.attackers or {}) do
        local atk = atkField[atkIdx]
        if atk then
            if blocked[atk] then
                total = total + (plan.trample[atk] or 0)
            else
                total = total + math.max(0, (self:GetCreatureStats(atk, atkRemote)))
            end
        end
    end
    local defState = atkRemote and self.localState or self.remoteState
    return math.max(0, total - (defState.damageShield or 0))
end

-- Our attackers blocked by several creatures: the player picks the order each deals its
-- damage in, one blocker at a time (the last one left goes last). Returns true while a pick
-- is open; onDone runs once an attacker's order is complete (and comes back here for the
-- next). Without the popup (headless tests) the default order (E:DamageOrder) is kept.
function E:ChooseDamageOrders(bs, onDone)
    if not (TTS.Choice and TTS.Choice.frame) then return false end
    bs.damageOrder = bs.damageOrder or {}
    bs.damageOrderPicked = bs.damageOrderPicked or {}
    local atkIdx, atk
    for _, i in ipairs(bs.attackers or {}) do
        local perm = self.localState.field[i]
        if perm and not bs.damageOrderPicked[i] and #self:BlockersOf(bs, i) > 1 then
            atkIdx, atk = i, perm
            break
        end
    end
    if not atkIdx then return false end

    local defField = self.remoteState.field
    local picked = {}
    local function Ask()
        local rest, options = {}, {}
        local isPicked = {}
        for _, b in ipairs(picked) do isPicked[b] = true end
        for _, b in ipairs(self:BlockersOf(bs, atkIdx)) do
            if not isPicked[b] and defField[b] then table.insert(rest, b) end
        end
        if #rest <= 1 then
            for _, b in ipairs(rest) do table.insert(picked, b) end
            bs.damageOrder[atkIdx] = picked
            bs.damageOrderPicked[atkIdx] = true
            onDone()
            return
        end
        for _, b in ipairs(rest) do
            local perm = defField[b]
            local _, t = self:GetCreatureStats(perm, true)
            table.insert(options, { value = b, cardId = perm.id,
                text = L("choice.damageOrderOption", TTS:CardName(perm.id), math.max(0, t - (perm.damage or 0))) })
        end
        local power = self:GetCreatureStats(atk, false)
        TTS.Choice:Show({
            title = L(#picked == 0 and "choice.damageOrder" or "choice.damageOrderNext", TTS:CardName(atk.id), power),
            options = options,
            onChoose = function(b)
                if self.blockingState ~= bs or self.phase ~= "COMBAT_BLOCK" then return end
                table.insert(picked, b)
                -- The skulls show the order picked so far
                bs.damageOrder[atkIdx] = { unpack(picked) }
                self:RefreshUI()
                Ask()
            end,
            onCancel = function()
                if self.blockingState ~= bs then return end
                bs.damageOrder[atkIdx] = nil
                self:RefreshUI()
            end,
        })
    end
    Ask()
    self:RefreshUI()   -- the step and End Turn buttons grey out while the pick is open
    return true
end

-- What the combat about to resolve comes to, for the board's What Just Happened button
-- (UI/Board.lua): card ids and numbers, so it outlasts the creatures. Taken before any damage
-- is marked; E:KeepLastCombat notes who died. Returns nil for a combat with no attackers.
function E:ReadLastCombat(bs, plan)
    local atkRemote = bs.isRemoteAttacking and true or false
    local defRemote = not atkRemote
    local atkField = atkRemote and self.remoteState.field or self.localState.field
    local prevented = self.preventCombatDamage and true or false

    local dealt = {}   -- dealt[src][dst] = the damage src did to dst
    for _, h in ipairs(prevented and {} or plan.hits) do
        dealt[h.src] = dealt[h.src] or {}
        dealt[h.src][h.dst] = (dealt[h.src][h.dst] or 0) + h.n
    end

    local entries = {}
    local function Entry(perm, isRemote)
        local p, t = self:GetCreatureStats(perm, isRemote)
        local e = { id = perm.id, perm = perm, p = p, t = t, foil = self:IsPermFoil(perm, isRemote),
            shielded = (not prevented and plan.popped[perm]) and true or false }
        table.insert(entries, e)
        return e
    end

    local attackers, raw = {}, 0
    for _, atkIdx in ipairs(bs.attackers or {}) do
        local atk = atkField[atkIdx]
        if atk then
            local a = Entry(atk, atkRemote)
            a.blocks = {}
            for _, f in ipairs(plan.fights) do
                if f.atk == atk then
                    local b = Entry(f.blk, defRemote)
                    b.dealt = dealt[atk] and dealt[atk][f.blk] or 0   -- by the attacker, to this blocker
                    b.taken = dealt[f.blk] and dealt[f.blk][atk] or 0   -- by this blocker, to the attacker
                    table.insert(a.blocks, b)
                end
            end
            if not prevented then
                a.toPlayer = #a.blocks > 0 and (plan.trample[atk] or 0) or math.max(0, a.p)
                raw = raw + a.toPlayer
            end
            table.insert(attackers, a)
        end
    end
    if #attackers == 0 then return nil end

    -- The defender's damage shield (the PvP opponent's: our copy of it, see E:DamagePlayer)
    local defState = atkRemote and self.localState or self.remoteState
    local shield = defState.damageShield or 0
    if defRemote and not self.isSolo then
        shield = shield + (defState.mirror and defState.mirror.shield or 0)
    end
    local absorbed = math.min(raw, shield)
    return { isRemoteAttacking = atkRemote, prevented = prevented, attackers = attackers,
        total = raw - absorbed, absorbed = absorbed, entries = entries }
end

-- After the deaths are settled: marks who died and makes this the last combat
function E:KeepLastCombat(combat)
    if not combat then return end
    for _, e in ipairs(combat.entries) do
        local _, idx = self:FindPerm(e.perm)
        e.died = not idx
        e.perm = nil   -- only ids and numbers stay
    end
    combat.entries = nil
    self.lastCombat = combat
end

function E:ResolveCombatDamage()
    if not self.blockingState then return end
    local bs = self.blockingState
    local isRemoteAttacking = bs.isRemoteAttacking

    local atkField = isRemoteAttacking and self.remoteState.field or self.localState.field

    -- In a 2-player match both clients resolve combat. Damage to the defending player is
    -- applied once: the attacker's client sends it (through the defender's damage shield).
    local function DamageDefender(amount, reason)
        if isRemoteAttacking and not self.isSolo then return end
        self:DamagePlayer(not isRemoteAttacking, amount, reason)
    end

    -- Blocked creatures all deal their damage at once (see E:PlanCombatDamage)
    local plan = self:PlanCombatDamage(bs)
    local info = plan.info
    local lastCombat = self:ReadLastCombat(bs, plan)
    if not self.preventCombatDamage then
        for perm in pairs(plan.popped) do
            perm.shielded = nil
            self:Log(L("log.shieldedAbsorbed", CreatureName(perm)), "COMBAT")
        end
        for perm, n in pairs(plan.taken) do perm.damage = (perm.damage or 0) + n end
        for _, h in ipairs(plan.hits) do self:NoteSoundHit(h.src.id, h.dst) end
        for _, h in ipairs(plan.hits) do
            if h.fireShield then
                self:Log(L("log.fireShield", TTS:CardName(h.src.id), CreatureName(h.dst), h.n), "COMBAT")
            end
        end
        -- Sunder: the armour it broke keeps crumbling (both clients add it, as both resolve combat)
        for _, s in ipairs(plan.sunders or {}) do
            s.perm.dots = s.perm.dots or {}
            table.insert(s.perm.dots, { n = 1, turns = s.turns, src = s.src.id, srcId = s.src.id, byRemote = s.byRemote })
            self:Log(L("log.sundered", TTS:CardName(s.src.id), CreatureName(s.perm), s.turns), "COMBAT")
        end
    end

    -- Drain: combat damage the attacker deals to the opponent (unblocked, or Brutish damage
    -- carried over its blockers) restores that much of its controller's life. Damage dealt
    -- to denizens restores none. Both clients apply it, so PvP life totals stay in step.
    local function Drain(perm, amount)
        if amount > 0 and self:HasKeyword(perm, isRemoteAttacking, "lifelink") then
            local state = isRemoteAttacking and self.remoteState or self.localState
            state.life = state.life + amount
        end
    end

    local function Stats(p, t)
        return TTS.FormatStats and TTS.FormatStats(p, t, 0, "|cFFFFFFFF", 12) or string.format("%d/%d", p, t)
    end

    -- Blink: attackers that go back to their owner's hand once combat is over (survivors only)
    local blinkers = {}

    for _, atkIdx in ipairs(bs.attackers) do
        local atkPerm = atkField[atkIdx]
        if atkPerm then
            local atkCard = TTS.Cards[atkPerm.id]
            local atkPower = self:GetCreatureStats(atkPerm, isRemoteAttacking)
            if self:HasKeyword(atkPerm, isRemoteAttacking, "blink") then table.insert(blinkers, atkPerm) end

            local blocked = false
            for _, f in ipairs(plan.fights) do
                if f.atk == atkPerm then
                    blocked = true
                    local a, d = info[f.atk], info[f.blk]
                    self:Log(L("log.clash", TTS:CardName(atkCard), Stats(a.p, a.t),
                        TTS:CardName(f.blk.id), Stats(d.p, d.t)), "COMBAT")
                    if not self.preventCombatDamage then
                        if atkPerm.id == "BOSS17" and a.p > 0 then
                            f.blk.tapped = true
                            f.blk.freezeUntap = true
                        end
                        if f.blk.id == "BOSS17" and d.p > 0 then
                            atkPerm.tapped = true
                            atkPerm.freezeUntap = true
                        end
                    end
                end
            end

            if blocked then
                if not self.preventCombatDamage and plan.trample[atkPerm] then
                    DamageDefender(plan.trample[atkPerm], atkCard.id .. "/trample")
                    Drain(atkPerm, plan.trample[atkPerm])
                end
            else
                if not self.preventCombatDamage then
                    DamageDefender(atkPower, atkCard.id .. "/attack")

                    if atkPerm.id == "BOSS16" and atkPower > 0 then
                        local pLands = isRemoteAttacking and self.localState.field or self.remoteState.field
                        for lIdx = #pLands, 1, -1 do
                            if TTS.Cards[pLands[lIdx].id].type == "Land" then
                                table.remove(pLands, lIdx)
                                self:Log(L("log.boss.theradras", TTS:CardName(atkPerm.id)), "ACTION")
                                break
                            end
                        end
                    end

                    Drain(atkPerm, atkPower)
                else
                    self:Log(L("log.combatPrevented", TTS:CardName(atkCard)), "COMBAT")
                end
            end

            atkPerm.isAttacking = nil
        end
    end

    self.blockingState = nil
    self:CheckStateBasedActions()
    self:KeepLastCombat(lastCombat)
    -- After the record of this combat, which counts any denizen gone from the field as dead;
    -- one that did die is gone already, and ReturnToHand passes it by
    for _, perm in ipairs(blinkers) do self:ReturnToHand(perm, "blink") end

    if isRemoteAttacking then
        if self.isSolo then
            -- The AI's combat is over: it carries on with its second main phase
            self:SetPhase(self.AI_TURN_PHASE)
            self:AIAfterCombat()
        end
    else
        self:SetPhase("MAIN2")
        self:Log(L("log.main2"), "SYSTEM")
    end
    self:RefreshUI()
    -- "End Turn After Combat" was pressed while this combat waited (CoreEngine.lua)
    if not isRemoteAttacking then self:TryEndAfterCombat() end
end