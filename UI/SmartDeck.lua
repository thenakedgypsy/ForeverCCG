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
local TT = TTS.Tooltip
local DB = TTS.DeckBuilderFrame

-- =========================================================================
-- SMART BUILD
-- Picks a 40-card deck from the cards you own. Two wizards use it, both over the card pool:
-- the simple one (UI\DeckWizard.lua, the Deckbuilder's "Deck Wizard"), and behind its
-- "More options" the one in this file. Its steps pick what to lean into: colours, denizen types
-- and factions, zones, keywords and effects, then pace, mix and class spells. Any of them can be
-- left empty.
-- A deck is built card by card: each pick is the card worth the most next to the ones already
-- in (its stats and effects for its cost, the mana curve, factions and creature types that
-- help each other), and cards matching your picks are worth more (LEAN). With no colours
-- picked, every set of one to three is tried. Nothing here saves a deck: the simple wizard
-- previews it, and saves it once the player says so.
--   TTS.SmartWizard:Show()   opens this wizard
--   TTS.SmartDeck            what the simple one uses
-- =========================================================================
local DECK_SIZE = 40
local COLORS = { "W", "U", "B", "R", "G" }
local PRAYER_IDS = { W = "W01", U = "U01", B = "B01", R = "R01", G = "G01" }

-- Pace: Prayers in the deck, and the denizens wanted at each cost (1 or less ... 6 or more)
local PACE = {
    fast     = { prayers = 16, curve = { 4, 6, 4, 1, 0, 0 } },
    balanced = { prayers = 17, curve = { 2, 4, 4, 3, 2, 1 } },
    slow     = { prayers = 18, curve = { 1, 3, 3, 3, 3, 2 } },
}
-- Mix: denizens, spells, Gear and Settlements, for a deck with MIX_TOTAL cards beside its
-- Prayers (a pace with more or fewer changes the denizens)
local MIX_TOTAL = 23
local MIX = {
    denizens = { 18, 3, 1, 1 },
    balanced = { 15, 5, 2, 1 },
    spells   = { 11, 9, 2, 1 },
}
local PER_COST = 15                    -- the best cards of a group looked at, at each cost
local WORST = -4                       -- a card scoring less than this is worse than a Prayer
local MISSING = 4                      -- what a deck loses for each card it couldn't fill
local COLOR_PENALTY = { 0, 4, 18 }     -- by number of colours: more are harder to cast
local MIN_SOURCES = { 1, 5, 4 }        -- Prayers making each colour, at least, by number of colours
local MAX_HEARTHS, MAX_DARK_HEARTHS = 6, 2
local MAX_DECKS = 12                   -- how many different decks building again goes through
local ROUNDS = 8                       -- with the colours picked: decks built, each avoiding the last ones' cards
local REPEAT_PENALTY = 0.4             -- ... by this much for each copy they had
local MAX_COLORS = 3

-- What a card matching your picks is worth on top: first = for the first pick it matches,
-- more = for each one after that. PAYOFF = for an aura or rally of a tribe or zone you picked.
local LEAN = {
    { "types", "factions", "zones", first = 4, more = 1.5 },
    { "keywords", first = 2.5, more = 1 },
    { "effects", first = 2.5, more = 1 },
    { "classes", first = 3.5, more = 0 },
}
local PAYOFF = 2

local GEAR_PER_DENIZENS = 5            -- a Gear Card for every this many denizens, at most

-- =========================================================================
-- WHAT A CARD IS WORTH
-- =========================================================================
local KEYWORD_VALUE = {
    flying = 1.5, unblockable = 1.5, deathtouch = 1.5, firstStrike = 1, lifelink = 1, hexproof = 1,
    trample = 0.5, vigilance = 0.5, haste = 0.5, reach = 0.5, bulwark = 1, support = 0.5, shielded = 1,
    fireShield = 1, sunder = 1, enrage = 0.5, blink = -1, truesight = 0.5,
}

-- An effect op's worth for each point of its n, by who it hits
local DAMAGE = { attackers = 2, target = 1.2, strongest_enemy = 1.3, enemy_creatures = 2.5, all_creatures = 0.8,
    enemy_player = 0.6, self_player = -0.5 }
-- Ops worth the same whatever their n (group = when they hit every enemy denizen)
local FLAT = {
    destroy = { 6, group = 10 }, steal = { 7 }, tuck = { 4 }, bounce = { 2.5 },
    freeze = { 1.5, group = 4 }, tap = { 1, group = 3 }, raise = { 3.5 }, shielded = { 1.5 },
    regen = { 1 }, raze = { 0.5 }, dispel = { 1 }, mana = { 0.5 },
    stopAttack = { 1.5 }, loseKw = { 0.5 }, destroyTraps = { 1 },
}
-- Traps: one that counters a spell (or only one aimed at you), one that hits the strongest
-- attacker rather than whatever comes, and each copy after the first (two can't be set at once)
local TRAP_COUNTER, TRAP_COUNTER_YOU, TRAP_STRONGEST, TRAP_COPY = 5.5, 4, 1, 1.5

local function Num(v, default) return tonumber(v) or default or 0 end

-- A bonus's worth: stats and keywords (an aura, a rally, a buff)
local function BonusValue(b)
    local v = math.abs(Num(b.p)) + math.abs(Num(b.t))
    if type(b.kw) == "table" then v = v + #b.kw * 0.8 end
    if type(b.kwN) == "table" then
        for _ in pairs(b.kwN) do v = v + 0.8 end
    end
    return v
end

local function OpValue(op, target)
    local kind, to = op.op, op.to
    local n = Num(op.n, 1)
    local v
    if kind == "damage" then
        v = n * (DAMAGE[to] or 1)
    elseif kind == "dot" then
        v = n * Num(op.turns, 1) * 0.6
    elseif kind == "hot" then
        v = n * Num(op.turns, 1) * 0.4
    elseif kind == "heal" or kind == "shield" then
        v = n * 0.4
    elseif kind == "draw" then
        v = n * 2
    elseif kind == "token" then
        v = n * 2.5
    elseif kind == "buff" then
        v = BonusValue(op) * (to == "friendly_creatures" and 2 or 1) * (op.untilEnd and 0.5 or 1)
    elseif FLAT[kind] then
        v = ((to == "enemy_creatures" or to == "attackers") and FLAT[kind].group) or FLAT[kind][1]
        if to == "all_creatures" then v = v * 0.6 end
        -- Destroying your own denizen is a price, not a prize
        if kind == "destroy" and to == "target" and target == "friendly_creature" then v = -2 end
    else
        v = 1
    end
    if op.only or op.filter then v = v * 0.7 end   -- hits only some denizens
    return v
end

local function EffectValue(effect)
    local v = 0
    for _, op in ipairs(effect and effect.ops or {}) do v = v + OpValue(op, effect.target) end
    return v
end

-- A card's worth on its own, less what its cost should buy
local function BaseScore(card, group)
    local cmc = Num(card.cmc)
    if group == "Settlement" then
        local v = EffectValue(card.ability) * 0.8 + EffectValue(card.onTurnStart)
        if card.enemyAnthem then v = v + 2 end
        if card.gearDiscount then v = v + 0.5 end
        return v
    elseif card.trap then
        local v = EffectValue(card.effect) + (card.trap.strongest and TRAP_STRONGEST or 0)
        if card.trap.counter then v = card.trap.atYou and TRAP_COUNTER_YOU or TRAP_COUNTER end
        return v - cmc * 1.3
    elseif group ~= "Creature" then
        return EffectValue(card.effect) - cmc * 1.3
    end

    local p, t = Num(card.power), Num(card.toughness)
    local v = p + t * 0.8
    for kw, worth in pairs(KEYWORD_VALUE) do
        if card[kw] then v = v + worth end
    end
    if card.defender then v = v - p * 0.5 - 1 end
    v = v + math.min(5, EffectValue(card.etb)) * 0.8
        + math.min(5, EffectValue(card.onDeath)) * 0.5
        + math.min(5, EffectValue(card.onAttack)) * 0.7
        + math.min(4, EffectValue(card.ability)) * 0.8
        + math.min(4, EffectValue(card.onTurnStart)) * 0.8
    if card.id:match("^BOSS") then v = v + 2 end   -- many bosses' powers are scripted by card id
    return v - cmc * 2
end

-- =========================================================================
-- WHAT YOU PICKED (kept until the game is reloaded)
-- =========================================================================
local prefs

local function ResetPrefs()
    prefs = {
        colors = {}, types = {}, factions = {}, zones = {}, keywords = {}, effects = {}, classes = {},
        pace = "balanced", mix = "balanced",
    }
end
ResetPrefs()

-- The effects on the wizard's keyword step, and the ops that count as each
local EFFECT_ORDER = { "damage", "removal", "heal", "draw", "freeze", "raise", "empower" }
local EFFECT_OPS = {
    damage  = { damage = true, dot = true },
    removal = { destroy = true, steal = true, tuck = true, bounce = true },
    heal    = { heal = true, hot = true, shield = true, regen = true },
    draw    = { draw = true },
    freeze  = { freeze = true, tap = true },
    raise   = { raise = true },
    empower = { buff = true },
}
local EFFECT_FIELDS = { "effect", "etb", "onDeath", "onAttack", "ability", "onTurnStart" }

local function HasEffect(card, id)
    if id == "removal" and card.trap and card.trap.counter then return true end
    local counted = EFFECT_OPS[id]
    for _, field in ipairs(EFFECT_FIELDS) do
        local effect = card[field]
        if type(effect) == "table" then
            local onFriend = effect.target == "friendly_creature" or effect.target == "friendly_any"
            for _, op in ipairs(effect.ops or {}) do
                local counts = counted[op.op]
                -- Damage to yourself and losing your own denizens are prices; a negative buff weakens
                if id == "damage" and op.to == "self_player" then counts = false end
                if id == "removal" and onFriend and op.to == "target" then counts = false end
                if id == "empower" and Num(op.p) + Num(op.t) < 0 then counts = false end
                if counts then return true end
            end
        end
    end
    return false
end

-- Whether a card matches a value of each kind of pick
local MATCH = {
    types    = function(card, v, group) return group == "Creature" and card.creatureType == v end,
    factions = function(card, v, group) return group == "Creature" and TTS:CardHasFaction(card, v) end,
    zones    = function(card, v) return card.zone == v end,
    keywords = function(card, v) return DB.Keyword.Has(card, v) end,
    effects  = function(card, v) return HasEffect(card, v) end,
    classes  = function(card, v, group) return group == "Spell" and card.class == v end,
}
-- The picks an aura's or rally's tag goes with
local TAG_PICKS = { type = "types", faction = "factions", zone = "zones" }

-- What your picks add to a card's worth (0 = it matches none of them)
local function Lean(card, group)
    local v = 0
    for _, lean in ipairs(LEAN) do
        local hits = 0
        for _, cat in ipairs(lean) do
            for value in pairs(prefs[cat]) do
                if MATCH[cat](card, value, group) then hits = hits + 1 end
            end
        end
        if hits > 0 then v = v + lean.first + (hits - 1) * lean.more end
    end
    for _, field in ipairs({ "anthem", "rally" }) do
        local bonus = card[field]
        local cat = bonus and TAG_PICKS[bonus.tag]
        if cat and bonus.value and prefs[cat][bonus.value] then v = v + PAYOFF end
    end
    return v
end

local function PickedColors()
    local list = {}
    for _, col in ipairs(COLORS) do
        if prefs.colors[col] then list[#list + 1] = col end
    end
    return list
end

-- The colours in a card's cost: { B = 2, ... }
local function Pips(card)
    local pips = {}
    for col in string.gmatch(card.cost or "", "{(%a)}") do
        if PRAYER_IDS[col] then pips[col] = (pips[col] or 0) + 1 end
    end
    return pips
end

local function CostSlot(card) return math.max(1, math.min(6, Num(card.cmc))) end

-- =========================================================================
-- THE CARDS YOU OWN
-- =========================================================================
-- Returns the cards to pick from, best first, and the Prayers of two colours
local function OwnedCards()
    local pool, hearths = {}, {}
    for id, card in pairs(TTS.Cards or {}) do
        if not card.isToken and not card.notCollectible and DB.IsCardUnlocked(id, card) then
            local group = DB.GetTypeGroup(card)
            if group == "Trap" then group = "Spell" end   -- (they share the spells' place in a deck)
            if group ~= "Prayer" then
                local lean = Lean(card, group)
                pool[#pool + 1] = { id = id, card = card, group = group, pips = Pips(card),
                    base = BaseScore(card, group) + lean, matches = lean > 0 }
            elseif card.colors and #card.colors == 2 and not card.deplete and (card.bouncesPrayer or not card.makesBoth) then
                hearths[#hearths + 1] = { id = id, card = card }
            end
        end
    end
    table.sort(pool, function(a, b)
        if a.base ~= b.base then return a.base > b.base end
        return a.id < b.id
    end)
    -- Dark Hearthstones (they arrive Exhausted) after the others
    table.sort(hearths, function(a, b)
        local da, db = a.card.bouncesPrayer and 1 or 0, b.card.bouncesPrayer and 1 or 0
        if da ~= db then return da < db end
        return a.id < b.id
    end)
    return pool, hearths
end

-- =========================================================================
-- BUILDING ONE DECK
-- =========================================================================
local function HasTag(card, bonus)
    return TTS.Engine:CardHasTag(card, bonus.tag, bonus.value)
end

-- What a card adds next to the denizens already picked
local function Synergy(card, group, picked)
    local v = 0
    local pulls = 0
    for _, other in ipairs(picked) do
        if card.anthem and HasTag(other, card.anthem) then v = v + BonusValue(card.anthem) * 0.2 end
        if group == "Creature" then
            if card.rally and HasTag(other, card.rally) then v = v + BonusValue(card.rally) * 0.2 end
            if other.anthem and HasTag(card, other.anthem) then v = v + BonusValue(other.anthem) * 0.3 end
            if other.rally and HasTag(card, other.rally) then v = v + BonusValue(other.rally) * 0.3 end
            -- Chain Pull fetches another denizen of its faction
            if card.chainPull and TTS:ShareFaction(card, other) and other.id ~= card.id then
                pulls = pulls + 1
            end
        end
    end
    return math.min(v, 5) + math.min(pulls * 0.5, 2)
end

-- Adds the Prayers: Hearthstones of the deck's colours, then basic ones, shared out by how
-- much of each colour the cards cost
local function AddPrayers(deck, hearths, count, pips, colors)
    local used = {}
    for _, col in ipairs(colors) do
        if pips[col] then used[#used + 1] = col end
    end
    if #used == 0 then used[1] = colors[1] end   -- nothing but colourless cards

    local sources, added, dark = {}, 0, 0
    for _, col in ipairs(used) do sources[col] = 0 end
    for _, h in ipairs(hearths) do
        local a, b = h.card.colors[1], h.card.colors[2]
        if a ~= b and sources[a] and sources[b] then
            while added < MAX_HEARTHS and not (h.card.bouncesPrayer and dark >= MAX_DARK_HEARTHS)
                and not DB.CheckAdd(h.id, h.card, deck) do
                deck.cards[h.id] = (deck.cards[h.id] or 0) + 1
                sources[a], sources[b] = sources[a] + 1, sources[b] + 1
                added = added + 1
                if h.card.bouncesPrayer then dark = dark + 1 end
            end
        end
    end

    local least = MIN_SOURCES[#used]
    for _ = added + 1, count do
        local best, bestNeed
        for _, col in ipairs(used) do
            local need = (pips[col] or 1) / (sources[col] + 1)
            if sources[col] < least then need = need + 1000 end
            if not best or need > bestNeed then best, bestNeed = col, need end
        end
        sources[best] = sources[best] + 1
        local id = PRAYER_IDS[best]
        deck.cards[id] = (deck.cards[id] or 0) + 1
    end
end

-- The pace and mix you picked: { others = cards that aren't Prayers, curve, stages }
local function MakePlan()
    local pace, mix = PACE[prefs.pace], MIX[prefs.mix]
    local others = DECK_SIZE - pace.prayers
    return {
        others = others, curve = pace.curve,
        -- Filled in this order, each up to its count. The later ones only matter to a
        -- collection too small to fill the first four.
        stages = {
            { "Creature", mix[1] + others - MIX_TOTAL }, { "Spell", mix[2] }, { "Gear", mix[3] }, { "Settlement", mix[4] },
            { "Creature", others }, { "Spell", TTS.MAX_DECK_SPELLS }, { "Gear", 5 },
        },
    }
end

-- usage: copies of each card in the decks built before this one, to avoid. useAll: you picked
-- these colours, so cards of the one used least so far are worth a little more.
-- Returns { cards, score, colors (the ones used), filled (cards that aren't Prayers),
-- matched (cards that match your picks) }
local function BuildDeck(colors, pool, hearths, plan, usage, useAll)
    local allowed = {}
    for _, col in ipairs(colors) do allowed[col] = true end

    -- The cards these colours can cast: the best few of each group at each cost
    local groups, seen = { Creature = {}, Spell = {}, Gear = {}, Settlement = {} }, {}
    for _, c in ipairs(pool) do
        local castable = true
        for col in pairs(c.pips) do
            if not allowed[col] then castable = false end
        end
        local key = c.group .. CostSlot(c.card)
        if castable and (seen[key] or 0) < PER_COST then
            seen[key] = (seen[key] or 0) + 1
            table.insert(groups[c.group], c)
        end
    end

    local deck = { cards = {} }
    local picked, counts, curve, uniques, spent = {}, {}, {}, {}, {}
    local pips, filled, score, matched = {}, 0, 0, 0
    local leastPips = 0   -- of the colour used least

    local function Score(c)
        local v = c.base - (deck.cards[c.id] or 0) * (c.card.trap and TRAP_COPY or 0.5)   -- a little variety
        if c.group == "Creature" then
            local slot = CostSlot(c.card)
            v = v + (plan.curve[slot] - (curve[slot] or 0)) * 0.8
            -- Only one can be on the battlefield
            if c.card.unique and uniques[c.card.uniqueGroup or c.id] then v = v - 6 end
        end
        if c.group == "Creature" or c.card.anthem then v = v + Synergy(c.card, c.group, picked) end
        if useAll then
            for col in pairs(c.pips) do
                if (pips[col] or 0) <= leastPips then v = v + 1; break end
            end
        end
        return v
    end

    for _, stage in ipairs(plan.stages) do
        local group, upTo = stage[1], stage[2]
        if group == "Gear" then upTo = math.min(upTo, math.floor(#picked / GEAR_PER_DENIZENS)) end
        while filled < plan.others and (counts[group] or 0) < upTo do
            local best, bestScore
            for _, c in ipairs(groups[group]) do
                if not spent[c.id] then
                    local v = Score(c)
                    local fits = v >= WORST
                    v = v - (usage[c.id] or 0) * REPEAT_PENALTY
                    if fits and (not best or v > bestScore) then best, bestScore = c, v end
                end
            end
            if not best then break end
            if DB.CheckAdd(best.id, best.card, deck) then
                spent[best.id] = true   -- no more copies of it
            else
                deck.cards[best.id] = (deck.cards[best.id] or 0) + 1
                counts[group] = (counts[group] or 0) + 1
                filled, score = filled + 1, score + bestScore
                if best.matches then matched = matched + 1 end
                for col, n in pairs(best.pips) do pips[col] = (pips[col] or 0) + n end
                leastPips = math.huge
                for _, col in ipairs(colors) do leastPips = math.min(leastPips, pips[col] or 0) end
                if group == "Creature" then
                    picked[#picked + 1] = best.card
                    local slot = CostSlot(best.card)
                    curve[slot] = (curve[slot] or 0) + 1
                    if best.card.unique then uniques[best.card.uniqueGroup or best.id] = true end
                end
            end
        end
    end

    AddPrayers(deck, hearths, DECK_SIZE - filled, pips, colors)
    local used = {}
    for _, col in ipairs(colors) do
        if pips[col] then used[#used + 1] = col end
    end
    score = score - (plan.others - filled) * MISSING - (COLOR_PENALTY[#used] or 0)
    return { cards = deck.cards, score = score, colors = used, filled = filled, matched = matched }
end

-- =========================================================================
-- CHOOSING A DECK
-- =========================================================================
-- A deck's cards as text, to tell whether two are the same
local function Signature(cards)
    local list = {}
    for id, n in pairs(cards or {}) do list[#list + 1] = id .. ":" .. n end
    table.sort(list)
    return table.concat(list, ",")
end

-- Every set of one to three colours
local function ColorSets()
    local sets = {}
    for i = 1, #COLORS do
        sets[#sets + 1] = { COLORS[i] }
        for j = i + 1, #COLORS do
            sets[#sets + 1] = { COLORS[i], COLORS[j] }
            for k = j + 1, #COLORS do sets[#sets + 1] = { COLORS[i], COLORS[j], COLORS[k] } end
        end
    end
    return sets
end

-- Building a deck a step at a time, so trying every set of colours doesn't freeze the game.
-- picks = the kinds of pick, as prefs. job:Step() builds one deck and returns true once all
-- are done; job.decks is then the different ones, best first (none if no card fits), and
-- job.others how many cards besides Prayers each should have.
local function NewJob(picks)
    local job = { decks = {} }
    local own = prefs
    prefs = picks   -- (Lean, MakePlan and PickedColors read them)
    local plan, colors = MakePlan(), PickedColors()
    local pool, hearths = OwnedCards()
    prefs = own
    job.others = plan.others

    local decks, seen, usage = job.decks, {}, {}
    local sets, rounds = ColorSets(), 1
    if #colors > 0 then sets, rounds = { colors }, ROUNDS end
    if #pool == 0 then rounds = 0 end
    local round, order = 1, 0

    function job:Step()
        order = order + 1
        if order > #sets then round, order = round + 1, 1 end
        if round > rounds then
            table.sort(decks, function(a, b)
                if a.round ~= b.round then return a.round < b.round end
                if a.score ~= b.score then return a.score > b.score end
                return a.order < b.order
            end)
            for i = #decks, MAX_DECKS + 1, -1 do decks[i] = nil end
            return true
        end
        local deck = BuildDeck(sets[order], pool, hearths, plan, usage, #colors > 1)
        deck.signature, deck.order, deck.round = Signature(deck.cards), order, round
        if deck.filled > 0 and not seen[deck.signature] then
            seen[deck.signature] = true
            decks[#decks + 1] = deck
        end
        if rounds > 1 then
            for id, n in pairs(deck.cards) do usage[id] = (usage[id] or 0) + n end
        end
        return false
    end
    return job
end

-- -------------------------------------------------------------------------
-- Themes for the simple wizard (UI\DeckWizard.lua): what your cards have enough of
-- -------------------------------------------------------------------------
local THEME_CARDS = 8          -- a theme needs this many different cards, castable together
local THEMES_SHOWN = 6
local THEMES_PER_KIND = 2      -- of each kind first; what's left over then fills the list
local THEME_PAYOFF = 3         -- a card that rewards the theme (an aura, a rally) counts as this many more
-- (keywords no deck wants more of for their own sake)
local NO_THEME = { unique = true, deplete = true, workshop = true, defender = true, blink = true }

-- Returns { { cat, value, count }, ... }, best first. colors = { W = true, ... }, empty for any
-- (then a theme's cards must fit in one or two colours).
local function SuggestThemes(colors)
    local pool = OwnedCards()
    local sets = {}
    if next(colors) then
        sets[1] = colors
    else
        for _, set in ipairs(ColorSets()) do
            if #set <= 2 then
                local allowed = {}
                for _, col in ipairs(set) do allowed[col] = true end
                sets[#sets + 1] = allowed
            end
        end
    end

    local themes, byKey = {}, {}
    local function Count(kind, cat, value, c)
        local key = cat .. "=" .. value
        local theme = byKey[key]
        if not theme then
            theme = { kind = kind, cat = cat, value = value, counts = {}, payoffs = 0 }
            byKey[key] = theme
            themes[#themes + 1] = theme
        end
        for i, allowed in ipairs(sets) do
            local fits = true
            for col in pairs(c.pips) do
                if not allowed[col] then fits = false; break end
            end
            if fits then theme.counts[i] = (theme.counts[i] or 0) + 1 end
        end
        for _, field in ipairs({ "anthem", "rally" }) do
            local bonus = c.card[field]
            if bonus and TAG_PICKS[bonus.tag] == cat and bonus.value == value then
                theme.payoffs = theme.payoffs + 1
            end
        end
    end
    for _, c in ipairs(pool) do
        if c.group == "Creature" then
            if c.card.creatureType then Count("types", "types", c.card.creatureType, c) end
            for _, f in ipairs(TTS:CardFactions(c.card)) do Count("factions", "factions", f, c) end
        end
        for _, kw in ipairs(DB.Keyword.List()) do
            if not NO_THEME[kw] and MATCH.keywords(c.card, kw) then Count("effects", "keywords", kw, c) end
        end
        for _, id in ipairs(EFFECT_ORDER) do
            if HasEffect(c.card, id) then Count("effects", "effects", id, c) end
        end
    end

    local good = {}
    for _, theme in ipairs(themes) do
        theme.count = 0
        for _, n in pairs(theme.counts) do theme.count = math.max(theme.count, n) end
        theme.worth = theme.count + theme.payoffs * THEME_PAYOFF
        if theme.count >= THEME_CARDS then good[#good + 1] = theme end
    end
    local function Better(a, b)
        if a.worth ~= b.worth then return a.worth > b.worth end
        if a.cat ~= b.cat then return a.cat < b.cat end
        return a.value < b.value
    end
    table.sort(good, Better)
    local list, rest, kinds = {}, {}, {}
    for _, theme in ipairs(good) do
        kinds[theme.kind] = (kinds[theme.kind] or 0) + 1
        table.insert(kinds[theme.kind] <= THEMES_PER_KIND and list or rest, theme)
    end
    for _, theme in ipairs(rest) do
        if #list < THEMES_SHOWN then list[#list + 1] = theme end
    end
    table.sort(list, Better)
    return list
end

-- How many different cards you own with each colour in their cost, and in all
local function ColorCounts()
    local pool, counts = OwnedCards(), { W = 0, U = 0, B = 0, R = 0, G = 0 }
    for _, c in ipairs(pool) do
        for col in pairs(c.pips) do counts[col] = counts[col] + 1 end
    end
    return counts, #pool
end

local notice   -- the wizard's line about the last click

-- =========================================================================
-- THE WIZARD
-- The steps can be taken in any order, and Build Deck works from all.
-- =========================================================================
local UI = DB.UI
local STYLE, Keyword = UI.STYLE, DB.Keyword
local GOLD, GREY = "|cFFFFD200", "|cFF8A8A8A"

-- Each step's kinds of pick
local STEPS = {
    { key = "colors",   "colors" },
    { key = "denizens", "types", "factions" },
    { key = "zones",    "zones" },
    { key = "keywords", "keywords", "effects" },
    { key = "style",    "pace", "mix", "classes" },
}
-- Kinds with exactly one picked, always
local SINGLE = { pace = { "fast", "balanced", "slow" }, mix = { "denizens", "balanced", "spells" } }
local NOT_THEMES = { unique = true, deplete = true, workshop = true }   -- keywords not worth building around
local SPHERE_RGB = {
    W = { 1.00, 0.82, 0.00 }, U = { 0.40, 0.73, 1.00 }, B = { 0.60, 0.40, 1.00 },
    R = { 1.00, 0.27, 0.27 }, G = { 0.27, 1.00, 0.27 },
}
-- Effects explained by the tooltips' own entry (TT.EFFECTS); the others by smart.effect.<id>
local EFFECT_DEF = { damage = "damage", heal = "heal", draw = "draw", freeze = "freeze", raise = "raise", empower = "buff_temp" }

local PAD, W_WIDTH = 22, UI.LAYOUT.POOL_W
local INNER = W_WIDTH - 2 * PAD
local PER_ROW, GAP, ROW_H, MAX_ROWS = 4, 6, 30, 12
local CHIP_W = math.floor((INNER - (PER_ROW - 1) * GAP) / PER_ROW)

-- The shown name of a pick
local function ValueName(cat, v)
    if cat == "colors" then
        local symbol = TTS.FormatSymbols and (TTS:FormatSymbols("{" .. v .. "}", 14) .. " ") or ""
        return symbol .. TT:Def("symbol", v, "name")
    end
    if cat == "types" then return Loc:Term("creatureType", v) end
    if cat == "factions" then return Loc:Term("faction", v) end
    if cat == "zones" then return Loc:Term("zone", v) end
    if cat == "keywords" then return Keyword.Name(v) end
    if cat == "effects" then
        return EFFECT_DEF[v] and TT:Def("effect", EFFECT_DEF[v], "name") or L("smart.effect." .. v)
    end
    if cat == "classes" then return TTS:ClassName(v) end
    return L("smart." .. cat .. "." .. v)
end

-- Its explanation, if it has one
local function ValueText(cat, v)
    if cat == "colors" then return TT:Def("symbol", v, "text") end
    if cat == "keywords" then
        local effect = Keyword.ABILITIES[v]
        if effect then return TT:Def("effect", effect, "text") end
        return TT:Def("keyword", v, "text")
    end
    if cat == "effects" then
        return EFFECT_DEF[v] and TT:Def("effect", EFFECT_DEF[v], "text") or L("smart.effect." .. v .. ".desc")
    end
    if SINGLE[cat] then return L("smart." .. cat .. "." .. v .. ".desc") end
    return nil
end

local W = CreateFrame("Frame", "TTS_SmartWizard", DB)
TTS.SmartWizard = W
W:Hide()
W:SetSize(W_WIDTH, UI.LAYOUT.PANEL_H)
W:SetPoint("TOPLEFT", DB, "TOPLEFT", UI.LAYOUT.PAD, UI.LAYOUT.PANEL_TOP)
TTS.SetLayer(W, "HIGH")   -- over the cards of the pool
UI.Skin(W, STYLE.windowBg, STYLE.windowBorder, "dialog")
W:EnableMouse(true)
W.step, W.page = 1, 1

do
    -- Nothing of the pool shows through
    local bg = W:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", 11, -11)
    bg:SetPoint("BOTTOMRIGHT", -11, 11)
    bg:SetColorTexture(0.07, 0.06, 0.05, 1)

    local close = CreateFrame("Button", nil, W, "UIPanelCloseButton")
    close:SetScript("OnClick", TTS.CloseParent)
    close:SetPoint("TOPRIGHT", -4, -4)

    local title = W:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", PAD, -20)
    Loc:Bind(title, "smart.title")
end

-- -------------------------------------------------------------------------
-- What you own for each pick
-- -------------------------------------------------------------------------
local owned       -- your cards (OwnedCards), looked up each time the wizard opens
local ownedBy     -- [cat] = { values = the ones to show, in order; cards = { [value] = its cards } }

local function Castable(c)
    if not next(prefs.colors) then return true end
    for col in pairs(c.pips) do
        if not prefs.colors[col] then return false end
    end
    return true
end

-- Every value of a kind of pick your cards have (all five colours, always)
local VALUE_FIELD = { types = "creatureType", factions = "faction", zones = "zone", classes = "class" }
local function OwnedValues(cat)
    if ownedBy[cat] then return ownedBy[cat] end
    local cards, values = {}, {}
    local function Add(v, c)
        if not cards[v] then
            cards[v] = {}
            values[#values + 1] = v
        end
        if c then table.insert(cards[v], c) end
    end

    if cat == "colors" then
        for _, col in ipairs(COLORS) do Add(col) end
        for _, c in ipairs(owned) do
            for col in pairs(c.pips) do Add(col, c) end
        end
    elseif cat == "keywords" or cat == "effects" then
        for _, v in ipairs(cat == "effects" and EFFECT_ORDER or Keyword.List()) do
            if not NOT_THEMES[v] then
                for _, c in ipairs(owned) do
                    if MATCH[cat](c.card, v, c.group) then Add(v, c) end
                end
            end
        end
    else
        for _, c in ipairs(owned) do
            local values = cat == "factions" and TTS:CardFactions(c.card) or { c.card[VALUE_FIELD[cat]] }
            for _, v in ipairs(values) do
                if MATCH[cat](c.card, v, c.group) then Add(v, c) end
            end
        end
        -- In the order the player reads them
        local names = {}
        for _, v in ipairs(values) do names[v] = ValueName(cat, v) end
        table.sort(values, function(a, b)
            if names[a] ~= names[b] then return names[a] < names[b] end
            return a < b
        end)
    end
    ownedBy[cat] = { values = values, cards = cards }
    return ownedBy[cat]
end

-- How many of your cards a pick covers, in the colours you picked
local function CountFor(cat, v)
    local n = 0
    for _, c in ipairs(OwnedValues(cat).cards[v] or {}) do
        if cat == "colors" or Castable(c) then n = n + 1 end
    end
    return n
end

-- -------------------------------------------------------------------------
-- Steps along the top
-- -------------------------------------------------------------------------
local stepBtns = {}

local function GoTo(step)
    W.step, W.page = math.max(1, math.min(#STEPS, step)), 1
    W:Refresh()
end

do
    local w = math.floor((INNER - (#STEPS - 1) * GAP) / #STEPS)
    for i = 1, #STEPS do
        local b = UI.CreateFlatButton(W, w, 26, "")
        Loc:Unbind(b.label)   -- W:Refresh sets it
        b.label:SetJustifyH("CENTER")
        b:SetPoint("TOPLEFT", PAD + (i - 1) * (w + GAP), -46)
        b:SetScript("OnClick", function() GoTo(i) end)
        stepBtns[i] = b
    end
end

local descText = W:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
descText:SetPoint("TOPLEFT", PAD, -80)
descText:SetWidth(INNER)
descText:SetJustifyH("LEFT")

-- -------------------------------------------------------------------------
-- Picks: buttons in rows, under a header for each kind
-- -------------------------------------------------------------------------
local area = CreateFrame("Frame", nil, W)
area:SetPoint("TOPLEFT", PAD, -110)
area:SetSize(INNER, MAX_ROWS * ROW_H)

local emptyText = area:CreateFontString(nil, "OVERLAY", "GameFontDisable")
emptyText:SetPoint("TOPLEFT", 2, -10)
Loc:Bind(emptyText, "smart.emptyStep")

local picks, headers = {}, {}

local function Pick_OnClick(self)
    local cat, v = self.cat, self.value
    notice = nil
    if SINGLE[cat] then
        prefs[cat] = v
    elseif prefs[cat][v] then
        prefs[cat][v] = nil
    elseif cat == "colors" and #PickedColors() >= MAX_COLORS then
        notice = L("smart.maxColors", MAX_COLORS)
    else
        prefs[cat][v] = true
    end
    W:Refresh()
end

local function SetPick(i, cat, v, row, col)
    local b = picks[i]
    if not b then
        b = UI.CreateFlatButton(area, CHIP_W, 25, "")
        Loc:Unbind(b.label)
        b.count = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        b.count:SetPoint("RIGHT", -8, 0)
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", 8, 0)
        b.label:SetPoint("RIGHT", b.count, "LEFT", -4, 0)
        b.label:SetJustifyH("LEFT")
        b:SetScript("OnClick", Pick_OnClick)
        picks[i] = b
    end
    b.cat, b.value = cat, v
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", (col - 1) * (CHIP_W + GAP), -(row - 1) * ROW_H)

    local on, n
    if SINGLE[cat] then
        on = prefs[cat] == v
    else
        on, n = prefs[cat][v], CountFor(cat, v)
    end
    local name = ValueName(cat, v)
    b.label:SetText(name)
    b.count:SetText(n or "")
    local text = ValueText(cat, v)
    if text and TTS.FormatSymbols then text = TTS:FormatSymbols(text, 14) end
    b.tooltipTitle, b.tooltipText = name, text

    if on then
        local rgb = cat == "colors" and SPHERE_RGB[v] or STYLE.accent
        UI.SetBg(b, rgb[1] * 0.28, rgb[2] * 0.28, rgb[3] * 0.28, 1)
        UI.SetBorder(b, rgb[1], rgb[2], rgb[3], 1)
    else
        local bg, border = STYLE.controlBg, STYLE.controlBorder
        UI.SetBg(b, bg[1], bg[2], bg[3], 1)
        UI.SetBorder(b, border[1], border[2], border[3], 1)
    end
    b:SetAlpha((n == 0 and not on) and 0.45 or 1)   -- none of your cards in these colours
    b:Show()
end

local function SetHeader(i, cat, row)
    local h = headers[i]
    if not h then
        h = area:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        headers[i] = h
    end
    h:ClearAllPoints()
    h:SetPoint("BOTTOMLEFT", area, "TOPLEFT", 2, -row * ROW_H + 8)
    h:SetText(L("smart.cat." .. cat))
    h:Show()
end

-- The step's rows: { header = cat }, { cat, values } or {} (an empty one)
local function StepRows(step)
    local rows = {}
    for _, cat in ipairs(step) do
        local values = SINGLE[cat] or OwnedValues(cat).values
        if #values > 0 then
            -- No header alone at the foot of a page
            if #rows % MAX_ROWS == MAX_ROWS - 1 then rows[#rows + 1] = {} end
            rows[#rows + 1] = { header = cat }
            for first = 1, #values, PER_ROW do
                local row = { cat = cat, values = {} }
                for i = first, math.min(first + PER_ROW - 1, #values) do table.insert(row.values, values[i]) end
                rows[#rows + 1] = row
            end
        end
    end
    return rows
end

-- -------------------------------------------------------------------------
-- Pages (only when a step needs more than one)
-- -------------------------------------------------------------------------
local function TurnPage(by)
    local page = math.max(1, math.min(W.pages or 1, W.page + by))
    if page ~= W.page then
        W.page = page
        W:Refresh()
    end
end

local nextPage = UI.CreateFlatButton(W, 26, 22, ">")
nextPage:SetPoint("TOPRIGHT", area, "BOTTOMRIGHT", 0, -2)
nextPage:SetScript("OnClick", function() TurnPage(1) end)
local pageText = W:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
pageText:SetPoint("RIGHT", nextPage, "LEFT", -6, 0)
local prevPage = UI.CreateFlatButton(W, 26, 22, "<")
prevPage:SetPoint("RIGHT", pageText, "LEFT", -6, 0)
prevPage:SetScript("OnClick", function() TurnPage(-1) end)
nextPage.label:SetJustifyH("CENTER")
prevPage.label:SetJustifyH("CENTER")

W:EnableMouseWheel(true)
W:SetScript("OnMouseWheel", function(_, delta) TurnPage(delta > 0 and -1 or 1) end)

-- -------------------------------------------------------------------------
-- Summary and buttons along the bottom
-- -------------------------------------------------------------------------
local summary = W:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
summary:SetPoint("TOPLEFT", area, "BOTTOMLEFT", 0, -4)
summary:SetSize(INNER - 130, 40)   -- clear of the page buttons
summary:SetJustifyH("LEFT")
summary:SetJustifyV("TOP")

local status = W:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
status:SetPoint("BOTTOMLEFT", PAD, 50)
status:SetWidth(INNER)
status:SetJustifyH("LEFT")
status:SetWordWrap(false)

local resetBtn = UI.CreatePanelButton(W, 100, 24, "smart.reset")
resetBtn:SetPoint("BOTTOMLEFT", PAD, 18)
resetBtn.tooltipTitle, resetBtn.tooltipText = "smart.reset", "smart.reset.desc"
resetBtn:SetScript("OnClick", function()
    ResetPrefs()
    notice = nil
    GoTo(1)
end)

local simpleBtn = UI.CreatePanelButton(W, 110, 24, "wiz.simple")
simpleBtn:SetPoint("LEFT", resetBtn, "RIGHT", 6, 0)
simpleBtn:SetScript("OnClick", function() TTS.DeckWizard:Show() end)   -- (which closes this one)

local buildBtn = UI.CreatePanelButton(W, 140, 24, "smart.build")
buildBtn:SetPoint("BOTTOMRIGHT", -PAD, 18)
buildBtn.tooltipTitle, buildBtn.tooltipText = "smart.build", "smart.build.desc"
buildBtn:SetScript("OnClick", function() TTS.DeckWizard:Preview(prefs, true) end)

local nextBtn = UI.CreatePanelButton(W, 90, 24, "smart.next")
nextBtn:SetPoint("RIGHT", buildBtn, "LEFT", -16, 0)
nextBtn:SetScript("OnClick", function() GoTo(W.step + 1) end)
local backBtn = UI.CreatePanelButton(W, 90, 24, "smart.back")
backBtn:SetPoint("RIGHT", nextBtn, "LEFT", -4, 0)
backBtn:SetScript("OnClick", function() GoTo(W.step - 1) end)

-- The names of everything picked in a step (a balanced pace or mix isn't a lean)
local function PickedNames(step, list)
    for _, cat in ipairs(step) do
        if SINGLE[cat] then
            if prefs[cat] ~= "balanced" then list[#list + 1] = ValueName(cat, prefs[cat]) end
        else
            for _, v in ipairs(OwnedValues(cat).values) do
                if prefs[cat][v] then list[#list + 1] = ValueName(cat, v) end
            end
        end
    end
    return list
end

-- -------------------------------------------------------------------------
-- Showing it
-- -------------------------------------------------------------------------
function W:Refresh()
    if not (self:IsShown() and owned) then return end
    local all = {}
    for i, b in ipairs(stepBtns) do
        local before = #all
        PickedNames(STEPS[i], all)
        local name = i .. ". " .. L("smart.step." .. STEPS[i].key)
        if #all > before then name = name .. " (" .. (#all - before) .. ")" end
        local current = i == self.step
        b.label:SetText((current and GOLD or GREY) .. name .. "|r")
        local border = current and STYLE.accent or STYLE.controlBorder
        UI.SetBorder(b, border[1], border[2], border[3], 1)
    end
    if #all == 0 then
        summary:SetText(GREY .. L("smart.leanNone") .. "|r")
    else
        summary:SetText(GOLD .. L("smart.lean") .. "|r " .. table.concat(all, ", "))
    end

    local step = STEPS[self.step]
    descText:SetText(L("smart.step." .. step.key .. ".desc"))

    local rows = StepRows(step)
    emptyText:SetShown(#rows == 0)
    self.pages = math.max(1, math.ceil(#rows / MAX_ROWS))
    self.page = math.min(self.page, self.pages)
    local nPicks, nHeaders = 0, 0
    for r = 1, MAX_ROWS do
        local row = rows[(self.page - 1) * MAX_ROWS + r]
        if row and row.header then
            nHeaders = nHeaders + 1
            SetHeader(nHeaders, row.header, r)
        elseif row and row.values then
            for col, v in ipairs(row.values) do
                nPicks = nPicks + 1
                SetPick(nPicks, row.cat, v, r, col)
            end
        end
    end
    for i = nPicks + 1, #picks do picks[i]:Hide() end
    for i = nHeaders + 1, #headers do headers[i]:Hide() end

    local paged = self.pages > 1
    prevPage:SetShown(paged)
    nextPage:SetShown(paged)
    pageText:SetShown(paged)
    pageText:SetText(self.page .. " / " .. self.pages)

    status:SetText(notice or "")
    backBtn:SetEnabled(self.step > 1)
    nextBtn:SetEnabled(self.step < #STEPS)
end

W:SetScript("OnShow", function(self)
    TTS:EnsureDeckSlots()
    owned, ownedBy = OwnedCards(), {}
    notice = nil
    self:Refresh()
end)
DB:HookScript("OnHide", function() W:Hide() end)

-- For the simple wizard (UI\DeckWizard.lua)
TTS.SmartDeck = {
    COLORS = COLORS, SPHERE_RGB = SPHERE_RGB,
    NewJob = NewJob, SuggestThemes = SuggestThemes, ColorCounts = ColorCounts,
    ValueName = ValueName, ValueText = ValueText,
}
