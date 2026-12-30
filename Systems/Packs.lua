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
-- BOOSTER PACKS
-- Packs drop from final dungeon bosses (the Dungeons pack) and raid bosses (that raid's
-- pack). A pack holds PACK_SIZE denizens: the first RANDOM_SLOTS a zone denizen
-- (RANDOM_ZONE_CHANCE) or else a dungeon denizen (a raid pack: a dungeon or raid
-- denizen), the last GUARANTEED_SLOTS
-- always dungeon denizens (a raid pack: that raid's denizens). No card twice in a pack.
-- A raid with fewer denizens than its guaranteed slots fills the rest with dungeon ones.
-- Onyxia's Lair has one boss, so its guaranteed slots hold Dragonkin from anywhere, and its
-- last card has a small, growing chance of being Onyxia herself (CHASE CARDS, below).
-- Owned packs: TTS_Packs.owned[packKey] = count (account-wide, like the collection).
-- The opening itself is UI\PackOpener.lua, reached from the main window's Open Packs button.
-- Packs come from kills of boss cards flagged packDrop (AwardFromKill, below; plus the daily
-- dungeon pack, GiveDailyPack), from playing in
-- a prize tournament (AdminGrants.lua TTS:AwardTournamentPack), or from the developer's admin
-- addon (AdminGrants.lua PACK).
-- GRANTS_CARDS: opening a pack adds its cards to the collection (false: only shows them).
-- =========================================================================
local P = {}
TTS.Packs = P

P.PACK_SIZE = 5
P.GUARANTEED_SLOTS = 2
P.RANDOM_SLOTS = P.PACK_SIZE - P.GUARANTEED_SLOTS
P.GRANTS_CARDS = true
-- Chance of each random card being a zone denizen; otherwise it's a dungeon (or raid) one
P.RANDOM_ZONE_CHANCE = 0.75
-- Foil chance of each guaranteed card, in order (the pack's 4th card, then its 5th)
P.FOIL_CHANCE = { 0.05, 0.20 }
-- Foil chance of each random card (the pack's first three)
P.RANDOM_FOIL_CHANCE = 0.02
-- A rare spawn (card.rareSpawn) is this likely to be drawn as any other card of its pool
P.RARE_SPAWN_WEIGHT = 0.25
-- Chance of a raid pack having one of its raid's Gear Cards (Cards\Raids\RaidGear.lua) in
-- place of one of its random cards (RAID GEAR, in P:Roll)
P.RAID_GEAR_CHANCE = 0.25

local TEX = "Interface\\AddOns\\ForeverCCG\\Textures\\Packs\\pack_%s_%s.png"

-- In the order the opener lists them. raid = the card.zone of that raid's denizens.
-- guaranteedType: the guaranteed slots hold denizens of this creature type, from any zone,
-- dungeon or raid, instead of that raid's.
-- chase = { cards, base, step }: packOnly cards, one of which can take the last slot (CHASE CARDS).
-- egg = { card, chance, per }: any card of the pack can be an egg instead (`chance` each; never
-- the chase card); every `per` eggs give another pack of the kind (EGGS, below).
-- chase.msg / chase.foilMsg: the pack window's line about them (packs.chase / packs.chaseFoil).
-- kills = true: every creature of the raid can drop the pack, not only a packDrop boss
-- (RAID KILLS, below).
-- disabled = true: listed as "Coming soon": not dropped (P:RollRaidBonus) or opened (the raid
-- packs, until their raids have cards). Remove it to switch a pack on.
P.TYPES = {
    { key = "dungeon" },
    -- 0.5% + 0.1% for each pack without an Onyxia: 36 packs on average for each one, half of
    -- players by the 33rd, nine in ten by the 63rd. Five colours of her (Cards\Bosses.lua).
    { key = "onyxia", raid = "Onyxia's Lair", guaranteedType = "Dragonkin",
        chase = { cards = { "BOSS36", "BOSS37", "BOSS38", "BOSS39", "BOSS40" }, base = 0.5, step = 0.1 },
        -- 10% a card: half an egg a pack, so a free pack about every 20
        egg = { card = "TOK20", chance = 0.10, per = 10 } },
    -- Sonya Darkhallow at Onyxia's odds (Cards\Bosses.lua BOSS42); the guaranteed slots hold
    -- the raid's own pack-only cards (Cards\Raids\BarrowDeeps.lua)
    { key = "barrow", raid = "The Barrow Deeps", kills = true,
        chase = { cards = { "BOSS42" }, base = 0.5, step = 0.1,
            msg = "packs.chaseSonya", foilMsg = "packs.chaseFoilSonya" } },
    -- The Wild King's four forms at Onyxia's odds (BOSS43-BOSS46); all four give Valdrus
    -- Blackthorne himself (BOSS47, collectSet)
    { key = "hyjal", raid = "Hyjal Summit", kills = true,
        chase = { cards = { "BOSS43", "BOSS44", "BOSS45", "BOSS46" }, base = 0.5, step = 0.1,
            msg = "packs.chaseWildKing", foilMsg = "packs.chaseFoilWildKing" } },
}
P.BY_KEY = {}
local RAID_ZONES = {}
for _, t in ipairs(P.TYPES) do
    t.closed = TEX:format(t.key, "closed")
    t.ripped = TEX:format(t.key, "ripped")
    P.BY_KEY[t.key] = t
    if t.raid then RAID_ZONES[t.raid:lower()] = t.raid end
end

function P:Name(key)
    return L("packs.name." .. key)
end

-- A pack kind that can't be opened yet (P.TYPES disabled); it still drops and is collected
function P:IsDisabled(key)
    local t = self.BY_KEY[key]
    return t ~= nil and t.disabled == true
end

-- =========================================================================
-- CARD POOLS
-- A denizen that can come from a pack: the creatures that drop from kills
-- (BossTracker:BuildMobCardCache's rule) and the Collection Guide lists.
-- =========================================================================
local function IsRaidZone(zone)
    return zone ~= nil and RAID_ZONES[zone:lower()] ~= nil
end

local function IsDungeonZone(zone)
    return TTS.BossTracker and TTS.BossTracker.IsDungeonZone and TTS.BossTracker:IsDungeonZone(zone) or false
end

-- A chase card of any pack kind (CHASE CARDS)
local CHASE_IDS = {}
for _, t in ipairs(P.TYPES) do
    for _, id in ipairs(t.chase and t.chase.cards or {}) do CHASE_IDS[id] = true end
end

-- A raid's own pack-only card (the Barrow Deeps' and Hyjal Summit's): it never drops from a
-- kill, and comes only from its own raid's pack, in the guaranteed slots. Not a chase card,
-- and not a set's reward (the rainbow Onyxia, Valdrus Blackthorne)
local function RaidPackOnly(card)
    return card.packOnly == true and IsRaidZone(card.zone) and not CHASE_IDS[card.id] and not card.collectSet
end

-- Never the cards earned some other way: solo encounter rewards (isReward), NPC gifts,
-- professions, prizes, the beta card, heroes, Settlements, tokens, death unlocks
local function Packable(card)
    if not (card.isMob and card.zone) then return false end
    if card.packOnly and not RaidPackOnly(card) then return false end
    if card.isReward or card.isGift or card.isProfession or card.isPrize or card.isBeta or card.campaignPrize
        or card.isHero or card.isToken or card.unlockOnDeath or card.type == "Settlement" then
        return false
    end
    return TTS:GetOwnedCopies(card) ~= nil
end

-- "zone", "dungeon" or "raid" for a packable card
function P:KindOf(card)
    if IsRaidZone(card.zone) then return "raid" end
    if IsDungeonZone(card.zone) then return "dungeon" end
    return "zone"
end

-- The pools, built on first use (every card file has loaded by then):
-- zone, dungeon, instance (dungeon + every raid), raid[raid zone lowercase],
-- type[creature type] (from anywhere)
local pools
local function Pools()
    if pools then return pools end
    pools = { zone = {}, dungeon = {}, instance = {}, raid = {}, type = {}, gear = {} }
    local ids = {}
    for id in pairs(TTS.Cards or {}) do ids[#ids + 1] = id end
    table.sort(ids)   -- a fixed order, so the same random numbers give the same pack
    for _, id in ipairs(ids) do
        local card = TTS.Cards[id]
        -- A raid's Gear (card.raidGear): only ever the raid pack's gear slot (RAID GEAR)
        if card.raidGear and IsRaidZone(card.zone) then
            local key = card.zone:lower()
            pools.gear[key] = pools.gear[key] or {}
            table.insert(pools.gear[key], card)
        elseif Packable(card) then
            local kind = P:KindOf(card)
            if kind == "raid" then
                local key = card.zone:lower()
                pools.raid[key] = pools.raid[key] or {}
                table.insert(pools.raid[key], card)
            else
                table.insert(pools[kind], card)
            end
            -- (a raid's pack-only cards stay in their own raid's pool: no random slots, and
            -- not Onyxia's Dragonkin slots)
            local own = RaidPackOnly(card)
            if kind ~= "zone" and not own then table.insert(pools.instance, card) end
            if card.creatureType and not own then
                pools.type[card.creatureType] = pools.type[card.creatureType] or {}
                table.insert(pools.type[card.creatureType], card)
            end
        end
    end
    return pools
end

-- A copy of one pool's cards ("zone" or "dungeon"), in a fixed order (the Endless draft,
-- Systems\Endless.lua)
function P:PoolCards(kind)
    local out = {}
    for _, card in ipairs(Pools()[kind] or {}) do out[#out + 1] = card end
    return out
end

-- Whether a card belongs to a raid (its zone is one of P.TYPES' raids)
function P:IsRaidCard(card)
    return card ~= nil and IsRaidZone(card.zone)
end

-- How likely a card is to be drawn against an ordinary one of its pool (rare spawns:
-- card.rareSpawn, in zones and dungeons alike, come up less often; so do a raid's bosses,
-- card.raidBoss)
P.RAID_BOSS_WEIGHT = 0.25
local function DrawWeight(card)
    if card.raidBoss then return P.RAID_BOSS_WEIGHT end
    return card.rareSpawn and P.RARE_SPAWN_WEIGHT or 1
end

-- A random card of `pool` not already in `taken` (nil when the pool has none left)
local function Draw(pool, taken)
    local left, total = {}, 0
    for _, card in ipairs(pool or {}) do
        if not taken[card.id] then
            left[#left + 1] = card
            total = total + DrawWeight(card)
        end
    end
    if #left == 0 then return nil end
    local roll = math.random() * total
    local card = left[#left]
    for _, c in ipairs(left) do
        roll = roll - DrawWeight(c)
        if roll < 0 then card = c; break end
    end
    taken[card.id] = true
    return card
end

-- =========================================================================
-- CHASE CARDS
-- A pack kind's chase cards (P.TYPES chase) come only from that pack's last slot: `base`%,
-- plus `step`% for every pack of the kind opened without one since one last turned up
-- (TTS_Packs.misses[packKey]). The card is one of those not yet owned in full, at random;
-- once every copy of every one is owned, one without its foil comes as its foil. With all
-- the foils owned too it stops, and the slot is an ordinary guaranteed one.
-- =========================================================================
local function ChaseMisses(key)
    local misses = type(TTS_Packs) == "table" and TTS_Packs.misses
    return math.max(0, tonumber(type(misses) == "table" and misses[key]) or 0)
end

-- The chase cards still to find for `key`, and whether they'd come as foils
local function ChaseNeeded(chase)
    local missing, noFoil = {}, {}
    for _, id in ipairs(chase.cards) do
        local card = TTS.Cards[id]
        if card then
            if (TTS:GetOwnedCopies(card) or 0) < TTS:CardMaxCopies(card) then
                missing[#missing + 1] = card
            elseif not TTS:HasFoil(id) then
                noFoil[#noFoil + 1] = card
            end
        end
    end
    if #missing > 0 then return missing, false end
    return noFoil, true
end

-- The chance (in %) of a chase card in the next pack of `key`, the cards it could be, and
-- whether it would come as its foil; nil when the pack has none, or there's nothing left
-- to chase
function P:ChaseChance(key)
    local t = self.BY_KEY[key]
    local chase = t and t.chase
    if not chase then return nil end
    local cards, asFoil = ChaseNeeded(chase)
    if #cards == 0 then return nil end
    return math.min(100, chase.base + chase.step * ChaseMisses(key)), cards, asFoil
end

-- The pack kind of a raid card's raid (its zone), or nil
function P:PackOfCard(card)
    local zone = card and card.zone and card.zone:lower()
    for _, t in ipairs(self.TYPES) do
        if t.raid and t.raid:lower() == zone then return t.key end
    end
    return nil
end

-- Whether `card` is one of the chase cards of `key`
function P:IsChaseCard(key, card)
    local t = self.BY_KEY[key]
    for _, id in ipairs(t and t.chase and t.chase.cards or {}) do
        if card and card.id == id then return true end
    end
    return false
end

-- The card that owning all of `key`'s chase cards gives (a collectSet card: the rainbow
-- Onyxia), or nil; the pack window shows it as a preview (UI\PackOpener.lua)
function P:SetCard(key)
    local t = self.BY_KEY[key]
    if not (t and t.chase) then return nil end
    for _, card in pairs(TTS.Cards or {}) do
        if type(card) == "table" and type(card.collectSet) == "table"
            and self:IsChaseCard(key, TTS.Cards[card.collectSet[1]]) then
            return card
        end
    end
    return nil
end

-- The cards in a pack of `key`, in the order they come out:
-- { { card = card, kind = "zone"|"dungeon"|"raid", guaranteed = bool }, ... }
function P:Roll(key)
    local t = self.BY_KEY[key]
    if not t then return nil end
    local pp = Pools()
    local taken, out = {}, {}
    local rarePool = t.raid and pp.instance or pp.dungeon
    for _ = 1, self.RANDOM_SLOTS do
        -- Zone or rarer, then a card of that kind (the other kind if that ran out)
        local first, second = pp.zone, rarePool
        if math.random() >= self.RANDOM_ZONE_CHANCE then first, second = rarePool, pp.zone end
        local card = Draw(first, taken) or Draw(second, taken)
        if card then
            local foil = math.random() < self.RANDOM_FOIL_CHANCE
            out[#out + 1] = { card = card, kind = self:KindOf(card), foil = foil }
        end
    end
    local sure = t.guaranteedType and pp.type[t.guaranteedType] or (t.raid and pp.raid[t.raid:lower()])
    for g = 1, self.GUARANTEED_SLOTS do
        local card, sureFoil
        if g == self.GUARANTEED_SLOTS then
            local chance, chaseCards, asFoil = self:ChaseChance(key)
            if chance and math.random() * 100 < chance then
                card, sureFoil = chaseCards[math.random(#chaseCards)], asFoil
            end
        end
        card = card or (sure and Draw(sure, taken)) or Draw(pp.dungeon, taken)
        if card then
            local foil = sureFoil or math.random() < (self.FOIL_CHANCE[g] or 0)
            out[#out + 1] = { card = card, kind = self:KindOf(card), guaranteed = true, foil = foil }
        end
    end
    -- RAID GEAR: now and then one of the random cards is one of the raid's Gear Cards instead
    local gear = t.raid and pp.gear[t.raid:lower()]
    if gear and #gear > 0 and math.random() < self.RAID_GEAR_CHANCE then
        local slots = {}
        for i, entry in ipairs(out) do if not entry.guaranteed then slots[#slots + 1] = i end end
        local card = #slots > 0 and Draw(gear, taken)
        if card then
            out[slots[math.random(#slots)]] = { card = card, kind = "raid", foil = math.random() < self.RANDOM_FOIL_CHANCE }
        end
    end
    -- Eggs: any card but the chase card can be one instead
    local egg = t.egg and TTS.Cards[t.egg.card]
    if egg then
        for i, entry in ipairs(out) do
            if not self:IsChaseCard(key, entry.card) and math.random() < t.egg.chance then
                out[i] = { card = egg, kind = "egg", egg = true, guaranteed = entry.guaranteed }
            end
        end
    end
    return out
end

-- =========================================================================
-- EGGS (P.TYPES egg)
-- TTS_Packs.eggs[packKey] = eggs found towards the next pack (account-wide, like the packs)
-- =========================================================================
function P:EggCount(key)
    local eggs = type(TTS_Packs) == "table" and TTS_Packs.eggs
    return math.max(0, tonumber(type(eggs) == "table" and eggs[key]) or 0)
end

-- Puts a pack's eggs towards the next pack: entry.eggCount is the count after that egg
-- (0 when it completed a set), entry.eggPack true when it gave a pack
function P:AddEggs(key, contents)
    local t = self.BY_KEY[key]
    if not (t and t.egg) then return end
    local n = self:EggCount(key)
    local packs = 0
    for _, entry in ipairs(contents or {}) do
        if entry.egg then
            n = n + 1
            if n >= t.egg.per then
                n, packs = 0, packs + 1
                entry.eggPack = true
            end
            entry.eggCount = n
        end
    end
    if type(TTS_Packs) ~= "table" then TTS_Packs = {} end
    if type(TTS_Packs.eggs) ~= "table" then TTS_Packs.eggs = {} end
    TTS_Packs.eggs[key] = n
    if packs > 0 then self:Add(key, packs) end
end

-- =========================================================================
-- OWNED PACKS
-- =========================================================================
local function Store()
    if type(TTS_Packs) ~= "table" then TTS_Packs = {} end
    if type(TTS_Packs.owned) ~= "table" then TTS_Packs.owned = {} end
    return TTS_Packs
end

-- The pack count changed: the opener (its onChange) and the main window's button follow
local function Changed()
    if P.onChange then P.onChange() end
    if TTS.MainFrame and TTS.MainFrame.RefreshPacksButton then
        TTS.MainFrame:RefreshPacksButton()
    end
end

function P:Count(key)
    return math.max(0, tonumber(Store().owned[key]) or 0)
end

-- (disabled kinds left out: they can't be opened)
function P:Total()
    local n = 0
    for _, t in ipairs(self.TYPES) do if not t.disabled then n = n + self:Count(t.key) end end
    return n
end

function P:Add(key, n)
    if not self.BY_KEY[key] then return false end
    local owned = Store().owned
    owned[key] = math.max(0, self:Count(key) + (n or 1))
    Changed()
    return true
end

-- Takes one pack of `key` and returns its rolled contents, or nil when there's none to open
function P:Open(key)
    if not self.BY_KEY[key] or self:IsDisabled(key) then return nil end
    if self:Count(key) < 1 then return nil end
    local chasing = self:ChaseChance(key)
    local contents = self:Roll(key)
    if chasing then
        local misses = ChaseMisses(key) + 1
        for _, entry in ipairs(contents) do
            if self:IsChaseCard(key, entry.card) then misses = 0 end
        end
        local store = Store()
        if type(store.misses) ~= "table" then store.misses = {} end
        store.misses[key] = misses
    end
    self:Add(key, -1)
    self:AddEggs(key, contents)
    -- What the player had before (the opener's "New!"), then the cards go in at once, so
    -- closing the window before turning them all over loses nothing
    for _, entry in ipairs(contents) do
        if not entry.egg then entry.ownedBefore = TTS:GetOwnedCopies(entry.card) or 0 end
    end
    if self.GRANTS_CARDS then self:Grant(contents) end
    return contents
end

-- Adds a pack's cards to the collection: each is a sure copy, up to the card's most
-- (TTS:CardMaxCopies), kept where kills keep theirs (TTS_KilledBosses); one more than that
-- gives nothing. A foil pull gives the card's foil too (TTS_FoilCards, as
-- BossTracker:RollFoil keeps it). entry.gained / entry.foilGained say what was new.
function P:Grant(contents)
    TTS_KilledBosses = TTS_KilledBosses or {}
    for _, entry in ipairs(contents or {}) do
        if not entry.egg then   -- (an egg counts towards a pack instead: P:AddEggs)
            local card = entry.card
            local id = card.id
            local max = TTS.CardMaxCopies and TTS:CardMaxCopies(card) or 4
            local have = tonumber(TTS_KilledBosses[id]) or 0
            if have < max then
                TTS_KilledBosses[id] = have + 1
                entry.gained = true
                TTS:MarkCardNew(id)
            end
            if entry.foil then
                TTS_FoilCards = TTS_FoilCards or {}
                entry.foilGained = not TTS_FoilCards[id]
                TTS_FoilCards[id] = true
            end
        end
    end
    -- (the pack window holds it back until the pack's cards are all turned over, so the set's
    -- pop-up doesn't give away the card that completed it: P.holdSets, UI\PackOpener.lua)
    if not P.holdSets then P:CheckSets() end
    local DB = TTS.DeckBuilderFrame
    if DB and DB:IsShown() and DB.RefreshAll then DB:RefreshAll() end
end

local function Say(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cFFFFD200[TTSE]|r " .. msg)
end

-- =========================================================================
-- COMPLETED SETS
-- A card with collectSet = { ids } (the rainbow Onyxia, Cards\Bosses.lua) is given, every
-- copy of it at once, as soon as the collection owns a copy of each card in its set: with
-- its pop-up (UI\CardToast.lua) and a line in chat. Checked after a pack's cards go in
-- (P:Grant) and at login (a set completed some other way, or before the card existed).
-- =========================================================================
function P:CheckSets()
    TTS_KilledBosses = TTS_KilledBosses or {}
    for _, card in pairs(TTS.Cards or {}) do
        if type(card) == "table" and type(card.collectSet) == "table" then
            local max = TTS.CardMaxCopies and TTS:CardMaxCopies(card) or 1
            local complete = (tonumber(TTS_KilledBosses[card.id]) or 0) < max
            for _, id in ipairs(card.collectSet) do
                local c = TTS.Cards[id]
                if not (c and (TTS:GetOwnedCopies(c) or 0) > 0) then complete = false; break end
            end
            if complete then
                TTS_KilledBosses[card.id] = max
                if TTS.MarkCardNew then TTS:MarkCardNew(card.id) end
                local link = TTS.CardLink and TTS:CardLink(card.id, card.alwaysFoil) or TTS:CardName(card)
                Say(L(card.setCompleteMsg or "packs.setComplete", link))
                if TTS.CardToast then TTS.CardToast:OnCopy(card, max) end
            end
        end
    end
end

-- =========================================================================
-- PACKS FROM KILLS
-- A boss card flagged packDrop = "<pack key>" (Cards\Bosses.lua) gives one pack of that
-- kind each time the collection credits its kill (BossTracker:RecordMobKill), as long as
-- the boss would give XP: not grey to you. Its level is read from the dead unit (target,
-- mouseover, a nameplate or a boss frame), or remembered from the last time one of those
-- showed it (levelByNpc). Instances often hide it from add-ons, so failing both, the boss's
-- known level (BOSS_LEVEL) is used. Only a boss missing from all three gives the pack.
-- =========================================================================
local levelByNpc = {}      -- npc id -> level, for the packDrop bosses seen this session
local dropNpcs             -- npc ids of the packDrop bosses (built on first use)

-- npc id -> level of each packDrop boss, for when the game won't show it. Wowhead Forever's
-- levels (2026-11-23); Wowhead gives none for Balnazzar (classic's 62) or the Forever-only
-- bosses, which get the top of their instance's level range (OpenMap's Places.lua).
-- A new packDrop boss needs adding here, or its kills always give a pack.
local BOSS_LEVEL = {
    [11519] = 16,  -- Bazzalan (Ragefire Chasm)
    [639]   = 21,  -- Edwin VanCleef
    [3654]  = 22,  -- Mutanus the Devourer
    [4275]  = 26,  -- Archmage Arugal
    [4829]  = 28,  -- Aku'mai
    [1716]  = 29,  -- Bazil Thredd
    [7800]  = 34,  -- Mekgineer Thermaplugg
    [4421]  = 33,  -- Charlga Razorflank
    [4543]  = 34,  -- Bloodmage Thalnos
    [6487]  = 37,  -- Arcanist Doan
    [3975]  = 40,  -- Herod
    [3977]  = 42,  -- High Inquisitor Whitemane
    [7358]  = 41,  -- Amnennar the Coldbringer
    [2748]  = 47,  -- Archaedas
    [7267]  = 48,  -- Chief Ukorz Sandscalp
    [12201] = 51,  -- Princess Theradras
    [5709]  = 55,  -- Shade of Eranikus
    [9019]  = 59,  -- Emperor Dagran Thaurissan
    [9568]  = 60,  -- Overlord Wyrmthalak
    [10363] = 63,  -- General Drakkisath ("??")
    [11492] = 58,  -- Alzzin the Wildshaper
    [11486] = 61,  -- Prince Tortheldrin
    [11501] = 62,  -- King Gordok
    [1853]  = 61,  -- Darkmaster Gandling
    [10440] = 62,  -- Baron Rivendare
    [10813] = 62,  -- Balnazzar
    [261319] = 20, -- Durgen Dirgehammer (The Hall of Thanes 13-20)
    [250657] = 22, -- Rath'mael (Ruins of Lordaeron 15-22)
    [260326] = 33, -- Relic Guardian (Excavation Site 26-33)
    [246020] = 35, -- Shade of the Archmage (City of Dalaran 28-35)
    [260243] = 42, -- Min'loth the Serpent (The Drowned City 35-42)
    [258968] = 47, -- Overlord Mugg (Krol'dok Stronghold 40-47)
    [255702] = 55, -- Blazeroar (Alcaz Prison 48-55)
    [247234] = 60, -- Varrox Bleakhoof (Blackmaw Hold 55-60)
    [261809] = 60, -- Nanaya (Shaper's Terrace 58-60)
    [10184] = 63,  -- Onyxia ("??")
}

local function Secret(v) return issecretvalue and issecretvalue(v) or false end

local function NpcIdOf(guid)
    if type(guid) ~= "string" or Secret(guid) then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(id)
end

local function DropNpcs()
    if dropNpcs then return dropNpcs end
    dropNpcs = {}
    for _, card in pairs(TTS.Cards or {}) do
        if card.packDrop then
            local id = card.dropsFrom and card.dropsFrom.npcId or card.npcId
            if id then dropNpcs[id] = true end
        end
    end
    return dropNpcs
end

-- The level a unit shows (-1 = "??", a boss far above you), remembered for packDrop bosses
local function NoteUnit(unit)
    local okG, guid = pcall(UnitGUID, unit)
    if not okG or not guid or Secret(guid) then return nil, nil end
    local okL, level = pcall(UnitLevel, unit)
    if not okL or Secret(level) or type(level) ~= "number" or level == 0 then return guid, nil end
    local id = NpcIdOf(guid)
    if id and DropNpcs()[id] then levelByNpc[id] = level end
    return guid, level
end

local LOOK_UNITS = { "target", "focus", "mouseover", "boss1", "boss2", "boss3", "boss4", "boss5" }

-- The killed boss's level: as shown, as last seen, or as known (BOSS_LEVEL); nil if none
local function BossLevel(card, guid)
    if guid and not Secret(guid) then
        local units = {}
        if UnitTokenFromGUID then
            local ok, unit = pcall(UnitTokenFromGUID, guid)
            if ok and unit then units[1] = unit end
        end
        for _, u in ipairs(LOOK_UNITS) do units[#units + 1] = u end
        for _, unit in ipairs(units) do
            local seen, level = NoteUnit(unit)
            if seen == guid and level then return level end
        end
    end
    local id = NpcIdOf(guid) or (card.dropsFrom and card.dropsFrom.npcId) or card.npcId
    if not id then return nil end
    return levelByNpc[id] or BOSS_LEVEL[id]
end

-- The highest level that's grey to a player of `pl` (the classic XP rule)
local function GreyLevel(pl)
    if pl <= 5 then return 0 end
    if pl <= 39 then return pl - math.floor(pl / 10) - 5 end
    if pl <= 59 then return pl - math.floor(pl / 5) - 1 end
    return pl - 9
end

local function PlayerLevel()
    local ok, pl = pcall(UnitLevel, "player")
    return (ok and type(pl) == "number" and not Secret(pl)) and pl or nil
end

local function IsGrey(level)
    if level < 0 then return false end   -- "??": far above you
    local pl = PlayerLevel()
    return pl ~= nil and level <= GreyLevel(pl)
end

-- `n` packs (default 1) of `key`, told in chat as coming from `from` (a boss's name, a
-- tournament's name). Every Dungeons pack given this way, whatever gives it (a final boss,
-- the Daily Challenge, the Eternity Draft, a tournament), rolls for a bonus raid pack too
-- (P:RollRaidBonus); the daily kill bonus always brings one (GiveDailyPack).
-- (Admin grants and the one-off gifts use P:Add.)
function P:Give(key, from, n)
    n = n or 1
    if not self:Add(key, n) then return false end
    local name = "|cFFFFD200" .. self:Name(key) .. "|r"
    Say(n > 1 and L("packs.gainedN", n, name, from or "") or L("packs.gained", name, from or ""))
    if TTS.Sound and TTS.Sound.PlayUI then TTS.Sound:PlayUI("packOpen") end
    self:RollRaidBonus(key, from, n)
    return true
end

-- Each Dungeons pack gained has RAID_PACK_CHANCE to bring a raid pack along, from a random
-- raid whose pack can be opened. One raid pack at most each time Dungeons packs are given,
-- however many. Any other kind of pack comes alone.
P.RAID_PACK_CHANCE = 0.25

-- One pack of a random raid (of those that can be opened)
function P:GiveRaidPack(from)
    local raids = {}
    for _, t in ipairs(self.TYPES) do
        if t.raid and not t.disabled then raids[#raids + 1] = t.key end
    end
    if #raids > 0 then self:Give(raids[math.random(#raids)], from, 1) end
end

function P:RollRaidBonus(key, from, n)
    if key ~= "dungeon" then return end
    for _ = 1, n or 1 do
        if math.random() < self.RAID_PACK_CHANCE then
            self:GiveRaidPack(from)
            return
        end
    end
end

-- (card.packCount: packs a kill gives, default 1; Onyxia gives 8)
local function GivePack(key, card)
    P:Give(key, TTS:CardName(card) or card.name or "", tonumber(card.packCount) or 1)
end

-- =========================================================================
-- WELCOME PACK (1.3): a free Dungeons pack for every account that had collected at least
-- one card before booster packs came in. Decided once, on the first load with packs
-- (TTS_Packs.welcomePack: true = given, false = not due); DataStamp.lua's ADDON_LOADED
-- runs first, so a cleared collection doesn't count. The What's New pages say so
-- (QuickStart.lua, wn13.1.textGift) when this account got one.
-- =========================================================================
local WELCOME_PACK = "dungeon"

local function HadCollection()
    for _, v in pairs(TTS_KilledBosses or {}) do
        if v == true or (tonumber(v) or 0) > 0 then return true end
    end
    return false
end

function P:GotWelcomePack()
    return type(TTS_Packs) == "table" and TTS_Packs.welcomePack == true
end

-- =========================================================================
-- ONYXIA GIFT (1.5): a free Onyxia's Lair pack for every account that had the add-on before
-- 1.5. Decided once, on the first load of 1.5 (TTS_Packs.onyxiaGift: true = given, false =
-- not due). Had it before: saved data signed at a logout (DataStamp.lua's TTS_DataStamp.sig),
-- a welcome pack decided (1.3 on), or a collection. Read before the welcome pack is decided
-- below, which would otherwise make a new 1.5 player look like an old one.
-- =========================================================================
local ONYXIA_GIFT = "onyxia"

-- =========================================================================
-- RAID GIFT (1.6): a free Barrow Deeps pack and a free Hyjal Summit pack for every account
-- that had the add-on before 1.6. Decided once, on the first load of 1.6, before the Onyxia
-- gift and the welcome pack (TTS_Packs.raidGift16: true = given, false = not due), so a new
-- player's gifts being decided this load don't count; a decided Onyxia gift does (1.5 on).
-- =========================================================================
local RAID_GIFTS = { "barrow", "hyjal" }

local function HadAddonBefore(store)
    return store.welcomePack ~= nil or store.onyxiaGift ~= nil or HadCollection()
        or (type(TTS_DataStamp) == "table" and TTS_DataStamp.sig ~= nil)
end

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", function(self, event, name)
        if name ~= "ForeverCCG" then return end
        self:UnregisterEvent("ADDON_LOADED")
        local store = Store()
        -- (first: the gifts below would make a new player look like an old one)
        if store.newYearDue == nil then store.newYearDue = HadAddonBefore(store) end
        local gifts = {}   -- the pack keys given now, told in chat
        if store.raidGift16 == nil then
            store.raidGift16 = HadAddonBefore(store)
            if store.raidGift16 then
                for _, key in ipairs(RAID_GIFTS) do
                    store.owned[key] = P:Count(key) + 1
                    gifts[#gifts + 1] = { key = key, msg = "packs.raidGift" }
                end
            end
        end
        if store.onyxiaGift == nil then
            store.onyxiaGift = HadAddonBefore(store)
            if store.onyxiaGift then
                store.owned[ONYXIA_GIFT] = P:Count(ONYXIA_GIFT) + 1
                gifts[#gifts + 1] = { key = ONYXIA_GIFT, msg = "packs.onyxiaGift" }
            end
        end
        if store.welcomePack == nil then
            store.welcomePack = HadCollection()
            if store.welcomePack then
                store.owned[WELCOME_PACK] = P:Count(WELCOME_PACK) + 1
                gifts[#gifts + 1] = { key = WELCOME_PACK, msg = "packs.welcome" }
            end
        end
        if #gifts == 0 then return end
        -- (told in chat once the world is up: lines printed at load can be lost)
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:SetScript("OnEvent", function(s)
            s:UnregisterEvent("PLAYER_ENTERING_WORLD")
            TTS:SafeAfter(5, function()
                for _, g in ipairs(gifts) do
                    Say(L(g.msg, "|cFFFFD200" .. P:Name(g.key) .. "|r"))
                end
                Changed()
            end)
        end)
    end)
end

-- =========================================================================
-- NEW YEAR GIFT (1.7): one pack of every kind that can be opened, with a Happy New Year popup.
-- Never before NEW_YEAR.from (the player's local date). An account that had the add-on before
-- 1.7 gets it on its first login from then on, however late (TTS_Packs.newYearDue, decided once with the gifts above: true = due,
-- false = a new player). A new player gets it by logging in between NEW_YEAR.from and
-- NEW_YEAR.to, both included. Once per account: TTS_Packs.newYear = the year given.
-- =========================================================================
local NEW_YEAR = { year = 2027, from = "2027-01-01", to = "2027-01-31" }

TTS.Dialog:Register("TTS_NEW_YEAR", {
    text = "%s",
    OnAccept = function()
        if TTS.PackOpener then TTS.PackOpener:Open() end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
})

-- The popup alone (gives nothing)
function P:ShowNewYear()
    local names = {}
    for _, t in ipairs(self.TYPES) do
        if not t.disabled then names[#names + 1] = "|cFFFFD200" .. self:Name(t.key) .. "|r" end
    end
    local def = TTS.Dialog:Get("TTS_NEW_YEAR")
    def.button1, def.button2 = L("packs.button"), CLOSE or "Close"
    TTS.Dialog:Popup("TTS_NEW_YEAR", L("packs.newYear", NEW_YEAR.year, table.concat(names, "\n")))
end

function P:GiveNewYearGift()
    local store = Store()
    local today = date("%Y-%m-%d", (GetServerTime and GetServerTime()) or time())
    if store.newYear == NEW_YEAR.year or today < NEW_YEAR.from then return end
    if not store.newYearDue and today > NEW_YEAR.to then return end
    store.newYear = NEW_YEAR.year
    for _, t in ipairs(self.TYPES) do
        if not t.disabled then self:Add(t.key, 1) end
    end
    Say(L("packs.newYearChat"))
    self:ShowNewYear()
end

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(self)
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")
        TTS:SafeAfter(5, function() P:GiveNewYearGift() end)
    end)
end

-- Sets completed while away (COMPLETED SETS), once the world is up so the chat line shows
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(self)
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")
        TTS:SafeAfter(6, function() P:CheckSets() end)
    end)
end

local function NoPack(card)
    Say("|cFF8A8A8A" .. L("packs.tooLow", TTS:CardName(card) or card.name or "") .. "|r")
end

-- =========================================================================
-- DAILY DUNGEON PACK: the first final dungeon boss (packDrop = DAILY_PACK) killed each day
-- gives two more packs, grey or not, on top of its usual one: a Dungeons pack and a random
-- raid's pack (always, so this Dungeons pack doesn't roll for one). Once a day per account
-- (TTS_Packs.dailyDay), resetting at local midnight as the campfire does (Campfire.lua).
-- =========================================================================
local DAILY_PACK = "dungeon"

local function Today()
    return date("%Y-%m-%d", (GetServerTime and GetServerTime()) or time())
end

-- Seconds until the daily pack can be had again (local midnight) once today's is had; nil
-- while it's still to be had (the minimap tooltip, MinimapButton.lua)
function P:DailyCooldownLeft()
    if Store().dailyDay ~= Today() then return nil end
    local now = (GetServerTime and GetServerTime()) or time()
    local t = date("*t", now)
    t.day, t.hour, t.min, t.sec = t.day + 1, 0, 0, 0
    return math.max(0, time(t) - now)
end

local function GiveDailyPack(key, card)
    if key ~= DAILY_PACK then return end
    local store, today = Store(), Today()
    if store.dailyDay == today then return end
    if not P:Add(key, 1) then return end
    store.dailyDay = today
    local from = TTS:CardName(card) or card.name or ""
    Say(L("packs.daily", "|cFFFFD200" .. P:Name(key) .. "|r", from))
    if TTS.Sound and TTS.Sound.PlayUI then TTS.Sound:PlayUI("packOpen") end
    P:GiveRaidPack(from)
end

function P:AwardFromKill(card, guid)
    local key = card and card.packDrop
    if not (key and self.BY_KEY[key]) then return end
    -- A grey level refuses the pack. Inside instances the client often hides unit levels from
    -- add-ons, so BossLevel falls back to the boss's known level
    local level = BossLevel(card, guid)
    if level and IsGrey(level) then NoPack(card) else GivePack(key, card) end
    GiveDailyPack(key, card)
end

-- =========================================================================
-- DRAGONKIN PACKS: any Dragonkin killed (a card's creature or not) has DRAGONKIN_PACK_CHANCE
-- to give an Onyxia's Lair pack. A kill only gives its GUID (or, in instances, sometimes just a
-- name), so a creature's type is known from its card (creatureType) or from having seen it as
-- a unit (target, focus, mouseover, nameplate, boss frame) this session: by npc id, as every
-- creature of an npc id is the same type. BossTracker calls RollDragonkin once per credited kill.
-- =========================================================================
P.DRAGONKIN_PACK_CHANCE = 0.001   -- 0.1%
local DRAGONKIN_PACK = "onyxia"
local DRAGONKIN_TYPE_ID = 2       -- CreatureType.db2: Dragonkin

local dragonkinNpcs = {}          -- npc id -> its name, for Dragonkin seen this session
local dragonkinName
local function DragonkinTypeName()
    if dragonkinName then return dragonkinName end
    local ok, info = pcall(function()
        return C_CreatureInfo and C_CreatureInfo.GetCreatureTypeInfo and C_CreatureInfo.GetCreatureTypeInfo(DRAGONKIN_TYPE_ID)
    end)
    dragonkinName = (ok and type(info) == "table" and type(info.name) == "string" and info.name) or "Dragonkin"
    return dragonkinName
end

local function NoteDragonkin(unit, guid)
    if not UnitCreatureType then return end
    local okT, kind = pcall(UnitCreatureType, unit)
    if not okT or Secret(kind) or type(kind) ~= "string" then return end
    if kind ~= DragonkinTypeName() and kind ~= "Dragonkin" then return end
    local id = NpcIdOf(guid)
    if not id then return end
    local okN, name = pcall(UnitName, unit)
    dragonkinNpcs[id] = (okN and type(name) == "string" and not Secret(name)) and name or true
end

-- card: the card credited for the kill, if any; guid: the creature killed, when readable
function P:RollDragonkin(card, guid)
    local id = NpcIdOf(guid)
    local seen = id and dragonkinNpcs[id]
    local isCard = card and card.creatureType == "Dragonkin"
    if not (seen or isCard) then return end
    if not self.BY_KEY[DRAGONKIN_PACK] or self:IsDisabled(DRAGONKIN_PACK) then return end
    if math.random() >= self.DRAGONKIN_PACK_CHANCE then return end
    local from = (isCard and (TTS:CardName(card) or card.name)) or (type(seen) == "string" and seen) or DragonkinTypeName()
    self:Give(DRAGONKIN_PACK, from)
end

-- =========================================================================
-- RAID KILLS: in a raid whose pack has kills = true (P.TYPES), every creature can drop that
-- pack: the final boss always (once per RAID_FINAL_GAP, as the Wild King changes forms), any
-- other boss at RAID_KILL_CHANCE.boss, anything else at RAID_KILL_CHANCE.mob. Its role comes
-- from its card (raidFinal, raidBoss, or neither), or for creatures with no card of their own
-- (names shared with other cards, Cards\Raids\*.lua) from RAID_NPCS_EXTRA. Adds that bosses
-- keep summoning aren't listed, so they can't be farmed. No grey rule: the raids are level 60.
-- BossTracker calls RollRaidKill once per credited kill, card or not.
-- =========================================================================
P.RAID_KILL_CHANCE = { final = 1, boss = 0.25, mob = 0.01 }
P.RAID_FINAL_GAP = 600   -- seconds

-- npc id -> { pack, role, name }: raid creatures without a card of their own (Wowhead
-- Forever and Claude Desktop's roster, 2026-12-14)
local RAID_NPCS_EXTRA = {
    -- The Barrow Deeps
    [266749] = { "barrow", "mob", "Ice Elemental" },
    [260451] = { "barrow", "mob", "Forlorn Sentinel" },
    [260455] = { "barrow", "mob", "Doomed Naturalist" },
    [266590] = { "barrow", "mob", "Deepscar Yeti" },
    [266598] = { "barrow", "mob", "Deepscar Brute" },
    [267527] = { "barrow", "mob", "Blackmaw Totemic" },
    [267532] = { "barrow", "mob", "Blackmaw Shaman" },
    [267533] = { "barrow", "mob", "Blackmaw Warrior" },
    [267535] = { "barrow", "mob", "Blackmaw Ursa" },
    [271412] = { "barrow", "mob", "Legashi Slayer" },
    [271418] = { "barrow", "mob", "Fel Imp" },
    [260574] = { "barrow", "mob", "Deathvenom Spiderling" },
    [266607] = { "barrow", "mob", "Deepfrost Spiderling" },
    -- Hyjal Summit
    [249823] = { "hyjal", "mob", "Treant" },
    [256461] = { "hyjal", "mob", "Hydra" },
    [256469] = { "hyjal", "mob", "Ancient of War" },
    [256470] = { "hyjal", "mob", "Ancient Protector" },
    [260779] = { "hyjal", "mob", "Ancient Protector" },
    [256477] = { "hyjal", "mob", "Druid of the Talon" },
    [270764] = { "hyjal", "mob", "Druid of the Talon" },
    [256478] = { "hyjal", "mob", "Druid of the Claw" },
    [264135] = { "hyjal", "mob", "Druid of the Claw" },
    [270765] = { "hyjal", "mob", "Druid of the Claw" },
    [256480] = { "hyjal", "mob", "Mountain Giant" },
    [260786] = { "hyjal", "mob", "Stone Giant" },   -- (the card is the Barrow Deeps' one)
    [256500] = { "hyjal", "mob", "Elder Shardtooth" },
    [256502] = { "hyjal", "mob", "Frostsaber" },
    [256503] = { "hyjal", "mob", "Elder Nightsaber" },
    [262445] = { "hyjal", "mob", "Ancient Crocolisk" },
    [263294] = { "hyjal", "mob", "Priestess of the Moon" },
    [263298] = { "hyjal", "mob", "Dryad" },
    [264134] = { "hyjal", "mob", "Dryad" },
    [264133] = { "hyjal", "mob", "Huntress" },
    [264137] = { "hyjal", "mob", "Archer" },
    [264138] = { "hyjal", "mob", "Treant Sapling" },
    [264192] = { "hyjal", "mob", "Ghoul" },
    [264193] = { "hyjal", "mob", "Banshee" },
    [276773] = { "hyjal", "mob", "Crypt Fiend" },
    [276781] = { "hyjal", "mob", "Abomination" },
    [276806] = { "hyjal", "mob", "Giant Infernal" },
    [278025] = { "hyjal", "mob", "Jereman" },
}

local raidNpcs   -- npc id -> { pack, role, name, card }, built on first use
local function RaidNpcs()
    if raidNpcs then return raidNpcs end
    raidNpcs = {}
    local packOf = {}   -- raid zone (lowercase) -> pack key, for the kills = true raids
    for _, t in ipairs(P.TYPES) do
        if t.raid and t.kills then packOf[t.raid:lower()] = t.key end
    end
    for _, card in pairs(TTS.Cards or {}) do
        local key = type(card) == "table" and card.zone and packOf[card.zone:lower()]
        if key and card.isMob and not card.isToken then
            local entry = { pack = key, role = card.raidFinal and "final" or (card.raidBoss and "boss") or "mob", card = card }
            if card.npcId then raidNpcs[card.npcId] = entry end
            for _, id in ipairs(card.npcIds or {}) do raidNpcs[id] = entry end
        end
    end
    for id, e in pairs(RAID_NPCS_EXTRA) do
        if not raidNpcs[id] then raidNpcs[id] = { pack = e[1], role = e[2], name = e[3] } end
    end
    return raidNpcs
end

local lastFinal = {}   -- pack key -> GetTime() of its last final-boss pack

-- card: the card credited for the kill, if any; guid: the creature killed, when readable
function P:RollRaidKill(card, guid)
    local id = NpcIdOf(guid) or (card and card.npcId)
    local entry = id and RaidNpcs()[id]
    if not entry or self:IsDisabled(entry.pack) then return end
    local chance = self.RAID_KILL_CHANCE[entry.role] or 0
    if entry.role == "final" then
        local now = GetTime()
        if lastFinal[entry.pack] and now - lastFinal[entry.pack] < self.RAID_FINAL_GAP then return end
        lastFinal[entry.pack] = now
    end
    if math.random() >= chance then return end
    local named = entry.card or card
    local from = (named and (TTS:CardName(named) or named.name)) or entry.name or ""
    self:Give(entry.pack, from)
end

-- Bosses' levels as they show up (and Dragonkin, for RollDragonkin)
local watcher = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UPDATE_MOUSEOVER_UNIT",
    "NAME_PLATE_UNIT_ADDED", "INSTANCE_ENCOUNTER_ENGAGE_UNIT" }) do
    pcall(watcher.RegisterEvent, watcher, event)
end
local function Note(unit)
    local guid = NoteUnit(unit)
    if guid then NoteDragonkin(unit, guid) end
end
watcher:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_TARGET_CHANGED" then
        Note("target")
    elseif event == "PLAYER_FOCUS_CHANGED" then
        Note("focus")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        Note("mouseover")
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        if type(arg1) == "string" and not Secret(arg1) then Note(arg1) end
    elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
        for i = 1, 5 do Note("boss" .. i) end
    end
end)

-- =========================================================================
-- /tragic pack: the window; list (packs owned); roll <type> (a pack's contents printed to
-- chat, nothing given). Packs are only given by kills and by the developer's admin addon
-- (ForeverCCG_Admin, AdminGrants.lua PACK).
-- =========================================================================

local function KeyFrom(word)
    if not word then return nil end
    word = word:lower()
    if P.BY_KEY[word] then return word end
    for _, t in ipairs(P.TYPES) do
        if t.key:sub(1, #word) == word then return t.key end
    end
    return nil
end

function P:SlashCommand(args)
    local sub, a = (args or ""):lower():match("^(%S*)%s*(%S*)")
    if sub == "" then
        if TTS.PackOpener then TTS.PackOpener:Toggle() end
        return
    end
    if sub == "list" then
        local parts = {}
        for _, t in ipairs(self.TYPES) do parts[#parts + 1] = t.key .. " x" .. self:Count(t.key) end
        Say(L("packs.cmd.owned") .. " " .. table.concat(parts, ", "))
        return
    end
    if sub == "roll" then
        -- Prints a pack's contents to chat, no window
        local key = KeyFrom(a) or "dungeon"
        Say(self:Name(key) .. ":")
        for i, entry in ipairs(self:Roll(key) or {}) do
            Say(("  %d. %s (%s%s)"):format(i, TTS:CardName(entry.card) or entry.card.name,
                L("packs.kind." .. entry.kind), entry.guaranteed and ", " .. L("packs.guaranteed") or "")
                .. (entry.foil and " |cFFFF80FF" .. L("packs.foil") .. "|r" or ""))
        end
    else
        Say(L("packs.cmd.help"))
    end
end
