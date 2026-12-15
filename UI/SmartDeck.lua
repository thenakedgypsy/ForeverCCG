--[[
    ForeverCCG - Tragic: The Saddening Engine  |  © 2026 the_naked_gypsy
    Copyright (c) 2026 the_naked_gypsy. All Rights Reserved.

    This file is part of ForeverCCG. See LICENSE.txt for terms.
    World of Warcraft names, creatures, icons and models are the property of
    Blizzard Entertainment, Inc. and are not claimed by this notice.
]]
TTS = TTS or {}
local L = TTS.L
local DB = TTS.DeckBuilderFrame

-- =========================================================================
-- SMART BUILD
-- The Deckbuilder's Smart Build button (made in UI\DeckViewer.lua, beside Share Deck): fills
-- the open deck slot with a 40-card deck made from the cards you own.
-- A deck is built for every set of one to three colours, card by card: each pick is the card
-- worth the most next to the ones already in (its stats and effects for its cost, the mana
-- curve, factions and creature types that help each other). The best deck is used, and
-- clicking again while it's unchanged gives the next best.
--   TTS:SmartBuild(slot)
-- =========================================================================
local DECK_SIZE = 40
local PRAYERS = 17
local OTHERS = DECK_SIZE - PRAYERS
local COLORS = { "W", "U", "B", "R", "G" }
local PRAYER_IDS = { W = "W01", U = "U01", B = "B01", R = "R01", G = "G01" }

-- Filled in this order, each up to its count. The later ones only matter to a collection too
-- small to fill the first four.
local STAGES = {
    { "Creature", 15 }, { "Spell", 5 }, { "Gear", 2 }, { "Settlement", 1 },
    { "Creature", OTHERS }, { "Spell", 12 }, { "Gear", 5 },
}
local CURVE = { 2, 4, 4, 3, 2, 1 }     -- denizens wanted at each cost (1 or less ... 6 or more)
local PER_COST = 15                    -- the best cards of a group looked at, at each cost
local WORST = -4                       -- a card scoring less than this is worse than a Prayer
local MISSING = 4                      -- what a deck loses for each card it couldn't fill
local COLOR_PENALTY = { 0, 4, 18 }     -- by number of colours: more are harder to cast
local MIN_SOURCES = { 1, 5, 4 }        -- Prayers making each colour, at least, by number of colours
local MAX_HEARTHS, MAX_DARK_HEARTHS = 6, 2
local MAX_DECKS = 12                   -- how many different decks clicking again goes through

local GEAR_PER_DENIZENS = 5            -- a Gear Card for every this many denizens, at most

-- =========================================================================
-- WHAT A CARD IS WORTH
-- =========================================================================
local KEYWORD_VALUE = {
    flying = 1.5, unblockable = 1.5, deathtouch = 1.5, firstStrike = 1, lifelink = 1, hexproof = 1,
    trample = 0.5, vigilance = 0.5, haste = 0.5, reach = 0.5, bulwark = 1, support = 0.5, shielded = 1,
    fireShield = 1, sunder = 1, enrage = 0.5, blink = -1,
}

-- An effect op's worth for each point of its n, by who it hits
local DAMAGE = { target = 1.2, strongest_enemy = 1.3, enemy_creatures = 2.5, all_creatures = 0.8,
    enemy_player = 0.6, self_player = -0.5 }
-- Ops worth the same whatever their n (group = when they hit every enemy denizen)
local FLAT = {
    destroy = { 6, group = 10 }, steal = { 7 }, tuck = { 4 }, bounce = { 2.5 },
    freeze = { 1.5, group = 4 }, tap = { 1, group = 3 }, raise = { 3.5 }, shielded = { 1.5 },
    regen = { 1 }, raze = { 0.5 }, dispel = { 1 }, mana = { 0.5 },
}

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
        v = (to == "enemy_creatures" and FLAT[kind].group) or FLAT[kind][1]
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
            if group ~= "Prayer" then
                pool[#pool + 1] = { id = id, card = card, group = group, pips = Pips(card), base = BaseScore(card, group) }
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
            if card.chainPull and card.faction and other.faction == card.faction and other.id ~= card.id then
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

-- Returns { cards, score, colors (the ones used), filled (cards that aren't Prayers) }
local function BuildDeck(colors, pool, hearths)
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
    local pips, filled, score = {}, 0, 0

    local function Score(c)
        local v = c.base - (deck.cards[c.id] or 0) * 0.5   -- a little variety
        if c.group == "Creature" then
            local slot = CostSlot(c.card)
            v = v + (CURVE[slot] - (curve[slot] or 0)) * 0.8
            -- Only one can be on the battlefield
            if c.card.unique and uniques[c.card.uniqueGroup or c.id] then v = v - 6 end
        end
        if c.group == "Creature" or c.card.anthem then v = v + Synergy(c.card, c.group, picked) end
        return v
    end

    for _, stage in ipairs(STAGES) do
        local group, upTo = stage[1], stage[2]
        if group == "Gear" then upTo = math.min(upTo, math.floor(#picked / GEAR_PER_DENIZENS)) end
        while filled < OTHERS and (counts[group] or 0) < upTo do
            local best, bestScore
            for _, c in ipairs(groups[group]) do
                if not spent[c.id] then
                    local v = Score(c)
                    if v >= WORST and (not best or v > bestScore) then best, bestScore = c, v end
                end
            end
            if not best then break end
            if DB.CheckAdd(best.id, best.card, deck) then
                spent[best.id] = true   -- no more copies of it
            else
                deck.cards[best.id] = (deck.cards[best.id] or 0) + 1
                counts[group] = (counts[group] or 0) + 1
                filled, score = filled + 1, score + bestScore
                for col, n in pairs(best.pips) do pips[col] = (pips[col] or 0) + n end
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
    score = score - (OTHERS - filled) * MISSING - (COLOR_PENALTY[#used] or 0)
    return { cards = deck.cards, score = score, colors = used, filled = filled }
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

-- Different decks from your cards, best first (none if you own nothing but Prayers)
local function RankedDecks()
    local pool, hearths = OwnedCards()
    local decks, seen = {}, {}
    if #pool == 0 then return decks end
    for order, colors in ipairs(ColorSets()) do
        local deck = BuildDeck(colors, pool, hearths)
        deck.signature, deck.order = Signature(deck.cards), order
        if deck.filled > 0 and not seen[deck.signature] then
            seen[deck.signature] = true
            decks[#decks + 1] = deck
        end
    end
    table.sort(decks, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.order < b.order
    end)
    for i = #decks, MAX_DECKS + 1, -1 do decks[i] = nil end
    return decks
end

local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage(msg) end

-- What was last built in each slot: { signature, shown = { [signature] = true } }
local lastBuilt = {}

local function IsUntouched(slot)
    local last = lastBuilt[slot]
    return last ~= nil and last.signature == Signature(TTS_SavedDecks[slot].cards)
end

local function Build(slot)
    local saved = TTS_SavedDecks[slot]
    local decks = RankedDecks()
    if #decks == 0 then
        Print(L("smart.noCards"))
        return
    end

    -- The best deck not shown yet; from the top again once they all have been
    local current = Signature(saved.cards)
    local shown = IsUntouched(slot) and lastBuilt[slot].shown or {}
    local pick
    for _, deck in ipairs(decks) do
        if not shown[deck.signature] and deck.signature ~= current then pick = deck; break end
    end
    if not pick then
        shown = {}
        for _, deck in ipairs(decks) do
            if deck.signature ~= current then pick = deck; break end
        end
    end
    if not pick then
        Print(L("smart.onlyDeck"))
        return
    end

    shown[pick.signature] = true
    lastBuilt[slot] = { signature = pick.signature, shown = shown }
    saved.cards = pick.cards

    local symbols = ""
    for _, col in ipairs(pick.colors) do symbols = symbols .. "{" .. col .. "}" end
    if symbols ~= "" and TTS.FormatSymbols then symbols = " " .. TTS:FormatSymbols(symbols, 14) end
    Print(L("smart.built", saved.name, symbols))
    if pick.filled < OTHERS then Print(L("smart.fewCards", pick.filled)) end

    if TTS.Sound then TTS.Sound:PlayUI("deckCard") end
    DB:RefreshDeck()
end

-- (The addon's own dialog: UI\Dialog.lua)
TTS.Dialog:Register("TTS_SMART_BUILD", {
    text = "%s",
    button1 = YES or "Yes",
    button2 = NO or "No",
    -- Only while that deck is still the open one (the player may have switched tabs, or
    -- started a game, meanwhile)
    OnAccept = function(_, slot)
        if slot and slot == TTS_ActiveDeckIndex and DB:IsShown() then Build(slot) end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
})

-- Asks first if the slot holds a deck of your own (not an empty one, or one made here that
-- hasn't been changed since)
function TTS:SmartBuild(slot)
    self:EnsureDeckSlots()
    local saved = TTS_SavedDecks[slot]
    if not saved then return end
    local count = self:DeckCardCount(saved)
    if count == 0 or IsUntouched(slot) then
        Build(slot)
    else
        TTS.Dialog:Popup("TTS_SMART_BUILD", L("smart.replace", saved.name, count), nil, slot)
    end
end
